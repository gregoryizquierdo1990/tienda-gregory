-- ==============================================================================
-- MIGRACIÓN 69: TABLA DE BUFFER Y RPC DE AUTO-CONCILIACIÓN PARA BINANCE PAY
-- ==============================================================================

BEGIN;

CREATE TABLE IF NOT EXISTS public.binance_pagos_recibidos (
  id uuid PRIMARY KEY DEFAULT gen_random_uuid(),
  binance_order_id text UNIQUE,
  transaction_id text,
  monto_usdt numeric NOT NULL,
  currency text DEFAULT 'USDT',
  payer_name text,
  payer_binance_id text,
  note text,
  raw_data jsonb,
  conciliado boolean DEFAULT false,
  conciliado_at timestamptz,
  order_id uuid REFERENCES public.orders(id) ON DELETE SET NULL,
  created_at timestamptz DEFAULT now()
);

CREATE INDEX IF NOT EXISTS idx_binance_pagos_recibidos_order_id ON public.binance_pagos_recibidos(binance_order_id);
CREATE INDEX IF NOT EXISTS idx_binance_pagos_recibidos_conciliado ON public.binance_pagos_recibidos(conciliado);

ALTER TABLE public.binance_pagos_recibidos ENABLE ROW LEVEL SECURITY;

DO $$
BEGIN
  IF NOT EXISTS (
    SELECT 1 FROM pg_policies WHERE tablename = 'binance_pagos_recibidos' AND policyname = 'Admins full access binance_pagos_recibidos'
  ) THEN
    CREATE POLICY "Admins full access binance_pagos_recibidos" ON public.binance_pagos_recibidos
      FOR ALL TO authenticated USING (public.is_admin());
  END IF;
END $$;

-- ------------------------------------------------------------------------------
-- RPC: conciliar_pedido_binance
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.conciliar_pedido_binance(
  p_binance_order_id text,
  p_transaction_id text,
  p_monto_usdt numeric,
  p_payer_name text DEFAULT NULL,
  p_payer_id text DEFAULT NULL,
  p_note text DEFAULT NULL,
  p_raw jsonb DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
DECLARE
  v_order public.orders;
  v_cust_nombre text := '';
  v_cust_tel text := '';
  v_cust_tg bigint := null;
  v_cust_es_rev boolean := false;
  v_prod_nombre text := '';
  v_mother_correo text := '';
  v_mother_clave text := '';
  v_prof_nombre text := '';
  v_prof_pin text := '';
  v_clean_tx text;
  v_clean_ord text;
BEGIN
  IF p_binance_order_id IS NULL OR trim(p_binance_order_id) = '' THEN
    RETURN jsonb_build_object('ok', false, 'error', 'binance_order_id requerido');
  END IF;

  v_clean_ord := trim(p_binance_order_id);
  v_clean_tx := coalesce(trim(p_transaction_id), '');

  -- 1. Verificar si este pago ya fue previamente conciliado
  IF EXISTS (
    SELECT 1 FROM public.binance_pagos_recibidos
    WHERE binance_order_id = v_clean_ord AND conciliado = true
  ) THEN
    RETURN jsonb_build_object('ok', true, 'matched', false, 'already_conciliated', true);
  END IF;

  -- 2. Buscar si existe una orden pendiente que coincida
  FOR v_order IN
    SELECT * FROM public.orders
    WHERE estado = 'pendiente'
      AND created_at >= (now() - interval '48 hours')
    ORDER BY created_at DESC
  LOOP
    DECLARE
      v_ord_ref text := coalesce(v_order.referencia, '');
      v_diff numeric := abs(coalesce(v_order.total_usd, 0) - p_monto_usdt);
      v_is_match boolean := false;
    BEGIN
      -- Coincidencia directa por ID de orden o transacción en la referencia
      IF (length(v_clean_ord) >= 6 AND v_ord_ref ILIKE '%' || v_clean_ord || '%')
         OR (length(v_clean_tx) >= 6 AND v_ord_ref ILIKE '%' || v_clean_tx || '%') THEN
        v_is_match := true;
      -- Coincidencia por monto exacto y mención de Binance o nota con ID corto de orden
      ELSIF v_diff <= 0.05 THEN
        IF (v_ord_ref ILIKE '%binance%' OR v_ord_ref ILIKE '%usdt%' OR v_ord_ref ILIKE '%pay%')
           OR (p_note IS NOT NULL AND p_note ILIKE '%' || substring(v_order.id::text from 1 for 8) || '%')
           OR (p_payer_id IS NOT NULL AND v_ord_ref ILIKE '%' || p_payer_id || '%') THEN
          v_is_match := true;
        END IF;
      END IF;

      IF v_is_match THEN
        -- MATCH ENCONTRADO: Auto-entregar pedido en inventario
        PERFORM public._deliver(v_order.id);

        UPDATE public.orders
        SET conciliado_por = 'BINANCE_AUTOMATIZADO',
            referencia = coalesce(v_ord_ref || ' [Binance: ' || v_clean_ord || ']', v_clean_ord)
        WHERE id = v_order.id;

        -- Registrar en binance_pagos_recibidos como conciliado
        INSERT INTO public.binance_pagos_recibidos (
          binance_order_id, transaction_id, monto_usdt, currency, payer_name, payer_binance_id, note, raw_data, conciliado, conciliado_at, order_id
        ) VALUES (
          v_clean_ord, v_clean_tx, p_monto_usdt, 'USDT', p_payer_name, p_payer_id, p_note, p_raw, true, now(), v_order.id
        )
        ON CONFLICT (binance_order_id) DO UPDATE SET
          conciliado = true,
          conciliado_at = now(),
          order_id = v_order.id,
          raw_data = p_raw;

        -- Obtener datos completos de cliente y producto
        SELECT c.nombre, c.telefono, c.telegram_chat_id, coalesce(c.es_revendedor, false)
        INTO v_cust_nombre, v_cust_tel, v_cust_tg, v_cust_es_rev
        FROM public.customers c WHERE c.id = v_order.customer_id;

        SELECT pr.nombre INTO v_prod_nombre FROM public.products pr WHERE pr.id = v_order.product_id;

        -- Obtener credenciales entregadas
        SELECT 
          coalesce(m.correo, ''),
          coalesce(public.dec_text(m.clave), ''),
          coalesce(prof.nombre_perfil, ''),
          coalesce(prof.pin, '')
        INTO v_mother_correo, v_mother_clave, v_prof_nombre, v_prof_pin
        FROM public.orders o
        JOIN public.profiles_inventory prof ON prof.id = o.profile_id
        LEFT JOIN public.mother_accounts m ON m.id = prof.mother_id
        WHERE o.id = v_order.id;

        RETURN jsonb_build_object(
          'ok', true,
          'matched', true,
          'order_id', v_order.id,
          'banco', 'Binance Pay (USDT)',
          'cliente', coalesce(v_cust_nombre, 'Cliente'),
          'telefono', coalesce(v_cust_tel, ''),
          'telegram_chat_id', v_cust_tg,
          'es_revendedor', v_cust_es_rev,
          'cliente_rol', CASE WHEN v_cust_es_rev THEN 'Revendedor Oficial' ELSE 'Cliente Final' END,
          'producto', coalesce(v_prod_nombre, 'Servicio Digital'),
          'total_usd', v_order.total_usd,
          'monto_usdt', p_monto_usdt,
          'binance_order_id', v_clean_ord,
          'transaction_id', v_clean_tx,
          'payer_name', coalesce(p_payer_name, ''),
          'payer_binance_id', coalesce(p_payer_id, ''),
          'correo_cuenta', v_mother_correo,
          'clave_cuenta', v_mother_clave,
          'nombre_perfil', v_prof_nombre,
          'pin_perfil', v_prof_pin
        );
      END IF;
    END;
  END LOOP;

  -- 3. Si no hay orden pendiente aún: Guardar en buffer
  INSERT INTO public.binance_pagos_recibidos (
    binance_order_id, transaction_id, monto_usdt, currency, payer_name, payer_binance_id, note, raw_data, conciliado
  ) VALUES (
    v_clean_ord, v_clean_tx, p_monto_usdt, 'USDT', p_payer_name, p_payer_id, p_note, p_raw, false
  )
  ON CONFLICT (binance_order_id) DO NOTHING;

  RETURN jsonb_build_object(
    'ok', true,
    'matched', false,
    'buffered', true,
    'banco', 'Binance Pay (USDT)',
    'binance_order_id', v_clean_ord,
    'transaction_id', v_clean_tx,
    'monto_usdt', p_monto_usdt
  );
END;
$function$;

-- ------------------------------------------------------------------------------
-- RPC: verificar_orden_binance_buffer
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.verificar_orden_binance_buffer(p_order_id uuid)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
AS $function$
DECLARE
  v_order public.orders;
  v_pago public.binance_pagos_recibidos;
  v_cust_nombre text := '';
  v_cust_tel text := '';
  v_cust_tg bigint := null;
  v_cust_es_rev boolean := false;
  v_prod_nombre text := '';
  v_mother_correo text := '';
  v_mother_clave text := '';
  v_prof_nombre text := '';
  v_prof_pin text := '';
  v_clean_ref text;
BEGIN
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id;
  IF NOT FOUND OR v_order.estado <> 'pendiente' THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'Orden no pendiente o no encontrada');
  END IF;

  v_clean_ref := coalesce(v_order.referencia, '');

  FOR v_pago IN
    SELECT * FROM public.binance_pagos_recibidos
    WHERE conciliado = false AND created_at >= (now() - interval '48 hours')
    ORDER BY created_at DESC
  LOOP
    DECLARE
      v_diff numeric := abs(coalesce(v_order.total_usd, 0) - v_pago.monto_usdt);
      v_is_match boolean := false;
    BEGIN
      IF (length(v_pago.binance_order_id) >= 6 AND v_clean_ref ILIKE '%' || v_pago.binance_order_id || '%')
         OR (v_pago.transaction_id IS NOT NULL AND length(v_pago.transaction_id) >= 6 AND v_clean_ref ILIKE '%' || v_pago.transaction_id || '%') THEN
        v_is_match := true;
      ELSIF v_diff <= 0.05 THEN
        IF (v_clean_ref ILIKE '%binance%' OR v_clean_ref ILIKE '%usdt%' OR v_clean_ref ILIKE '%pay%')
           OR (v_pago.note IS NOT NULL AND v_pago.note ILIKE '%' || substring(v_order.id::text from 1 for 8) || '%')
           OR (v_pago.payer_binance_id IS NOT NULL AND v_clean_ref ILIKE '%' || v_pago.payer_binance_id || '%') THEN
          v_is_match := true;
        END IF;
      END IF;

      IF v_is_match THEN
        PERFORM public._deliver(v_order.id);

        UPDATE public.orders
        SET conciliado_por = 'BINANCE_AUTOMATIZADO',
            referencia = coalesce(v_order.referencia || ' [Binance: ' || v_pago.binance_order_id || ']', v_pago.binance_order_id)
        WHERE id = v_order.id;

        UPDATE public.binance_pagos_recibidos
        SET conciliado = true,
            conciliado_at = now(),
            order_id = v_order.id
        WHERE id = v_pago.id;

        SELECT c.nombre, c.telefono, c.telegram_chat_id, coalesce(c.es_revendedor, false)
        INTO v_cust_nombre, v_cust_tel, v_cust_tg, v_cust_es_rev
        FROM public.customers c WHERE c.id = v_order.customer_id;

        SELECT pr.nombre INTO v_prod_nombre FROM public.products pr WHERE pr.id = v_order.product_id;

        SELECT 
          coalesce(m.correo, ''),
          coalesce(public.dec_text(m.clave), ''),
          coalesce(prof.nombre_perfil, ''),
          coalesce(prof.pin, '')
        INTO v_mother_correo, v_mother_clave, v_prof_nombre, v_prof_pin
        FROM public.orders o
        JOIN public.profiles_inventory prof ON prof.id = o.profile_id
        LEFT JOIN public.mother_accounts m ON m.id = prof.mother_id
        WHERE o.id = v_order.id;

        RETURN jsonb_build_object(
          'ok', true,
          'matched', true,
          'order_id', v_order.id,
          'banco', 'Binance Pay (USDT)',
          'cliente', coalesce(v_cust_nombre, 'Cliente'),
          'telefono', coalesce(v_cust_tel, ''),
          'telegram_chat_id', v_cust_tg,
          'es_revendedor', v_cust_es_rev,
          'cliente_rol', CASE WHEN v_cust_es_rev THEN 'Revendedor Oficial' ELSE 'Cliente Final' END,
          'producto', coalesce(v_prod_nombre, 'Servicio Digital'),
          'total_usd', v_order.total_usd,
          'monto_usdt', v_pago.monto_usdt,
          'binance_order_id', v_pago.binance_order_id,
          'transaction_id', v_pago.transaction_id,
          'payer_name', coalesce(v_pago.payer_name, ''),
          'payer_binance_id', coalesce(v_pago.payer_binance_id, ''),
          'correo_cuenta', v_mother_correo,
          'clave_cuenta', v_mother_clave,
          'nombre_perfil', v_prof_nombre,
          'pin_perfil', v_prof_pin
        );
      END IF;
    END;
  END LOOP;

  RETURN jsonb_build_object('ok', false, 'reason', 'Aún no reportado en buffer de Binance Pay');
END;
$function$;

COMMIT;
