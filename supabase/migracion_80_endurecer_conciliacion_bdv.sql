-- migracion_80: endurece la conciliación automática de Pago Móvil (BDV/BNC) en el servidor.
--
-- Problemas encontrados en producción (verificado con pg_get_functiondef):
--  * Casaba por los últimos 4 dígitos de la referencia y por LIKE '%...%'.
--  * Aceptaba CUALQUIER monto >= esperado - 3 Bs (un sobrepago o un pago de otro pedido mayor entregaba).
--  * Si dos pedidos pendientes coincidían, entregaba el primero que encontraba.
--  * Los overloads de 3 y 4 argumentos ni siquiera tenían ventana de tiempo y comparaban contra la
--    tasa BCV de hoy en lugar del total_bs guardado en el pedido.
--  * bdv_pagos_recibidos no tenía índice único: una referencia repetida podía registrarse dos veces.
--
-- Nuevas reglas (mismas que la conciliación de Milos):
--  * Referencia de ≥ 6 dígitos; coincide completa o por sufijo (nunca por 4 dígitos ni LIKE).
--  * Monto igual al total_bs del pedido, tolerancia 0,05 Bs. Sobrepago/subpago -> revisión, no entrega.
--  * Debe haber EXACTAMENTE un pedido candidato. Si hay varios o el monto difiere: se guarda el pago
--    en el buffer con review=true y NO se entrega.
--  * Antiduplicados real: índice único (banco, referencia).
-- El formato de respuesta (jsonb) se conserva; se añaden review/motivo/duplicate sin quitar campos.

CREATE UNIQUE INDEX IF NOT EXISTS uq_bdv_pagos_banco_ref
  ON public.bdv_pagos_recibidos (upper(coalesce(banco_origen, 'BDV')), referencia);

CREATE OR REPLACE FUNCTION public.conciliar_pedido_bdv(p_ref text, p_monto numeric, p_raw text DEFAULT NULL::text, p_telefono text DEFAULT NULL::text, p_banco text DEFAULT 'BDV'::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  c_tol constant numeric := 0.05;
  v_ref_clean text;
  v_ord_ref text;
  v_order public.orders;
  v_rate numeric := 0;
  v_expected_bs numeric := 0;
  v_ids uuid[] := '{}';
  v_near uuid := NULL;
  v_near_exp numeric := NULL;
  v_n integer := 0;
  v_motivo text := NULL;
  v_cust_nombre text := '';
  v_cust_tel text := '';
  v_cust_tg bigint := null;
  v_cust_es_rev boolean := false;
  v_prod_nombre text := '';
  v_mother_correo text := '';
  v_mother_clave text := '';
  v_prof_nombre text := '';
  v_prof_pin text := '';
  v_banco_tag text := upper(coalesce(p_banco, 'BDV'));
BEGIN
  -- 1. Referencia: solo dígitos, mínimo 6
  v_ref_clean := regexp_replace(coalesce(p_ref, ''), '[^0-9]', '', 'g');
  IF length(v_ref_clean) < 6 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Referencia bancaria demasiado corta o inválida (mínimo 6 dígitos)');
  END IF;
  IF p_monto IS NULL OR p_monto <= 0 THEN
    RETURN jsonb_build_object('ok', false, 'error', 'Monto inválido');
  END IF;

  -- 2. Antiduplicados: una referencia por banco se procesa una sola vez
  IF EXISTS (SELECT 1 FROM public.bdv_pagos_recibidos
             WHERE referencia = v_ref_clean AND upper(coalesce(banco_origen, 'BDV')) = v_banco_tag) THEN
    RETURN jsonb_build_object('ok', true, 'matched', false, 'duplicate', true, 'banco', v_banco_tag,
                              'referencia', v_ref_clean, 'monto_bs', p_monto,
                              'motivo', 'Referencia ya procesada anteriormente');
  END IF;

  SELECT bs_por_usd INTO v_rate FROM public.exchange_rates ORDER BY fecha DESC LIMIT 1;
  IF v_rate IS NULL OR v_rate < 0 THEN v_rate := 0; END IF;

  -- 3. Candidatos: pedidos pendientes (última semana) con la misma referencia Y monto exacto
  FOR v_order IN
    SELECT * FROM public.orders
    WHERE estado = 'pendiente' AND created_at >= now() - interval '7 days'
    ORDER BY created_at DESC
  LOOP
    v_ord_ref := regexp_replace(regexp_replace(coalesce(v_order.referencia, ''), '\[.*?\]', '', 'g'), '[^0-9]', '', 'g');
    IF length(v_ord_ref) >= 6 AND (
         v_ord_ref = v_ref_clean
         OR (length(v_ord_ref) < length(v_ref_clean) AND right(v_ref_clean, length(v_ord_ref)) = v_ord_ref)
         OR (length(v_ref_clean) < length(v_ord_ref) AND right(v_ord_ref, length(v_ref_clean)) = v_ref_clean)
       ) THEN
      v_expected_bs := coalesce(v_order.total_bs, CASE WHEN v_rate > 0 THEN round(coalesce(v_order.total_usd, 0) * v_rate, 2) END);
      IF v_expected_bs IS NOT NULL AND abs(v_expected_bs - p_monto) <= c_tol THEN
        v_ids := v_ids || v_order.id;
      ELSIF v_near IS NULL THEN
        v_near := v_order.id;
        v_near_exp := v_expected_bs;
      END IF;
    END IF;
  END LOOP;

  -- 4. Entrega SOLO con exactamente un candidato
  IF cardinality(v_ids) = 1 THEN
    SELECT * INTO v_order FROM public.orders WHERE id = v_ids[1] AND estado = 'pendiente' FOR UPDATE;
    IF FOUND THEN
      PERFORM public._deliver(v_order.id);

      UPDATE public.orders
      SET conciliado_por = v_banco_tag || '_AUTOMATIZADO',
          referencia = v_ref_clean
      WHERE id = v_order.id;

      INSERT INTO public.bdv_pagos_recibidos (referencia, monto_bs, telefono_origen, banco_origen, raw_texto, conciliado, conciliado_at, order_id)
      VALUES (v_ref_clean, p_monto, p_telefono, v_banco_tag, p_raw, true, now(), v_order.id)
      ON CONFLICT (upper(coalesce(banco_origen, 'BDV')), referencia)
      DO UPDATE SET conciliado = true, conciliado_at = now(), order_id = EXCLUDED.order_id;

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
        'banco', v_banco_tag,
        'cliente', coalesce(v_cust_nombre, 'Cliente'),
        'telefono', coalesce(v_cust_tel, ''),
        'telegram_chat_id', v_cust_tg,
        'es_revendedor', v_cust_es_rev,
        'cliente_rol', CASE WHEN v_cust_es_rev THEN 'Revendedor Oficial' ELSE 'Cliente Final' END,
        'producto', coalesce(v_prod_nombre, 'Servicio Digital'),
        'total_usd', v_order.total_usd,
        'monto_bs', p_monto,
        'referencia', v_ref_clean,
        'telefono_origen', coalesce(p_telefono, ''),
        'correo_cuenta', v_mother_correo,
        'clave_cuenta', v_mother_clave,
        'nombre_perfil', v_prof_nombre,
        'pin_perfil', v_prof_pin
      );
    END IF;
    -- otro proceso ya entregó ese pedido: el pago se guarda abajo para revisión
    v_motivo := 'El pedido coincidente ya no estaba pendiente.';
  ELSIF cardinality(v_ids) > 1 THEN
    v_motivo := 'Hay ' || cardinality(v_ids) || ' pedidos pendientes que coinciden en referencia y monto. No se elige uno solo.';
  ELSIF v_near IS NOT NULL THEN
    v_motivo := 'La referencia coincide con el pedido ' || left(v_near::text, 8) || ' pero el monto difiere: pagó Bs. ' || p_monto || ' y se esperaban Bs. ' || coalesce(v_near_exp::text, '?') || '.';
  END IF;

  -- 5. Sin entrega: guardar el pago en el buffer (con aviso de revisión si había candidatos dudosos)
  INSERT INTO public.bdv_pagos_recibidos (referencia, monto_bs, telefono_origen, banco_origen, raw_texto, conciliado)
  VALUES (v_ref_clean, p_monto, p_telefono, v_banco_tag, p_raw, false)
  ON CONFLICT (upper(coalesce(banco_origen, 'BDV')), referencia) DO NOTHING;
  GET DIAGNOSTICS v_n = ROW_COUNT;
  IF v_n = 0 THEN
    RETURN jsonb_build_object('ok', true, 'matched', false, 'duplicate', true, 'banco', v_banco_tag,
                              'referencia', v_ref_clean, 'monto_bs', p_monto,
                              'motivo', 'Referencia ya procesada anteriormente');
  END IF;

  RETURN jsonb_build_object(
    'ok', true,
    'matched', false,
    'buffered', true,
    'review', v_motivo IS NOT NULL,
    'motivo', v_motivo,
    'order_ids', to_jsonb(v_ids),
    'banco', v_banco_tag,
    'referencia', v_ref_clean,
    'telefono_origen', coalesce(p_telefono, ''),
    'monto_bs', p_monto
  );
END;
$function$;

-- Los overloads antiguos delegan en la versión endurecida (misma firma, mismo resultado).
CREATE OR REPLACE FUNCTION public.conciliar_pedido_bdv(p_ref text, p_monto numeric, p_raw text DEFAULT NULL::text, p_telefono text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
  SELECT public.conciliar_pedido_bdv(p_ref, p_monto, p_raw, p_telefono, 'BDV'::text);
$function$;

CREATE OR REPLACE FUNCTION public.conciliar_pedido_bdv(p_ref text, p_monto numeric, p_raw text DEFAULT NULL::text)
 RETURNS jsonb
 LANGUAGE sql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
  SELECT public.conciliar_pedido_bdv(p_ref, p_monto, p_raw, NULL::text, 'BDV'::text);
$function$;

-- Cuando el cliente reporta su referencia: mismas reglas sobre el buffer de pagos.
CREATE OR REPLACE FUNCTION public.verificar_orden_bdv_buffer(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
AS $function$
DECLARE
  c_tol constant numeric := 0.05;
  v_order public.orders;
  v_ref_clean text;
  v_pref text;
  v_rate numeric := 0;
  v_expected_bs numeric := 0;
  v_pago public.bdv_pagos_recibidos;
  v_first public.bdv_pagos_recibidos;
  v_cnt integer := 0;
  v_near boolean := false;
  v_otros integer := 0;
  v_cust_nombre text := '';
  v_cust_tel text := '';
  v_cust_tg bigint := null;
  v_cust_es_rev boolean := false;
  v_prod_nombre text := '';
  v_mother_correo text := '';
  v_mother_clave text := '';
  v_prof_nombre text := '';
  v_prof_pin text := '';
  v_banco text := 'BDV';
BEGIN
  SELECT * INTO v_order FROM public.orders WHERE id = p_order_id FOR UPDATE;
  IF NOT FOUND OR v_order.estado <> 'pendiente' THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'Orden no pendiente o no encontrada');
  END IF;

  v_ref_clean := regexp_replace(regexp_replace(coalesce(v_order.referencia, ''), '\[.*?\]', '', 'g'), '[^0-9]', '', 'g');
  IF length(v_ref_clean) < 6 THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'Referencia corta (mínimo 6 dígitos)');
  END IF;

  SELECT bs_por_usd INTO v_rate FROM public.exchange_rates ORDER BY fecha DESC LIMIT 1;
  IF v_rate IS NULL OR v_rate < 0 THEN v_rate := 0; END IF;
  v_expected_bs := coalesce(v_order.total_bs, CASE WHEN v_rate > 0 THEN round(coalesce(v_order.total_usd, 0) * v_rate, 2) END);
  IF v_expected_bs IS NULL THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'No se puede calcular el monto esperado en Bs');
  END IF;

  FOR v_pago IN
    SELECT * FROM public.bdv_pagos_recibidos
    WHERE conciliado = false AND created_at >= (now() - interval '24 hours')
    ORDER BY created_at DESC
  LOOP
    v_pref := v_pago.referencia;
    IF length(v_pref) >= 6 AND (
         v_pref = v_ref_clean
         OR (length(v_pref) < length(v_ref_clean) AND right(v_ref_clean, length(v_pref)) = v_pref)
         OR (length(v_ref_clean) < length(v_pref) AND right(v_pref, length(v_ref_clean)) = v_ref_clean)
       ) THEN
      IF abs(v_expected_bs - v_pago.monto_bs) <= c_tol THEN
        v_cnt := v_cnt + 1;
        IF v_cnt = 1 THEN v_first := v_pago; END IF;
      ELSE
        v_near := true;
      END IF;
    END IF;
  END LOOP;

  IF v_cnt = 0 THEN
    IF v_near THEN
      RETURN jsonb_build_object('ok', false, 'reason', 'La referencia llegó pero el monto no coincide: requiere revisión manual');
    END IF;
    RETURN jsonb_build_object('ok', false, 'reason', 'Aún no reportado por el banco');
  END IF;
  IF v_cnt > 1 THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'Varios pagos coinciden con esta referencia: requiere revisión manual');
  END IF;

  -- Otro pedido pendiente con la misma referencia reclamaría el mismo pago
  SELECT count(*) INTO v_otros FROM public.orders o2
  WHERE o2.estado = 'pendiente' AND o2.id <> p_order_id
    AND regexp_replace(regexp_replace(coalesce(o2.referencia, ''), '\[.*?\]', '', 'g'), '[^0-9]', '', 'g') = v_ref_clean;
  IF v_otros > 0 THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'Otro pedido pendiente usa la misma referencia: requiere revisión manual');
  END IF;

  SELECT * INTO v_pago FROM public.bdv_pagos_recibidos WHERE id = v_first.id AND conciliado = false FOR UPDATE;
  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'reason', 'El pago ya fue conciliado por otro proceso');
  END IF;

  v_banco := coalesce(v_pago.banco_origen, 'BDV');

  PERFORM public._deliver(v_order.id);

  UPDATE public.orders
  SET conciliado_por = v_banco || '_AUTOMATIZADO',
      referencia = v_pago.referencia
  WHERE id = v_order.id;

  UPDATE public.bdv_pagos_recibidos
  SET conciliado = true, conciliado_at = now(), order_id = v_order.id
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
    'banco', v_banco,
    'cliente', coalesce(v_cust_nombre, 'Cliente'),
    'telefono', coalesce(v_cust_tel, ''),
    'telegram_chat_id', v_cust_tg,
    'es_revendedor', v_cust_es_rev,
    'cliente_rol', CASE WHEN v_cust_es_rev THEN 'Revendedor Oficial' ELSE 'Cliente Final' END,
    'producto', coalesce(v_prod_nombre, 'Servicio Digital'),
    'total_usd', v_order.total_usd,
    'monto_bs', v_pago.monto_bs,
    'referencia', v_pago.referencia,
    'correo_cuenta', v_mother_correo,
    'clave_cuenta', v_mother_clave,
    'nombre_perfil', v_prof_nombre,
    'pin_perfil', v_prof_pin
  );
END;
$function$;
