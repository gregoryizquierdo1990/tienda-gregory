-- Migracion 83: cierre de RPCs privilegiadas y protección de reportes sensibles.
-- Preparada para revisión/aplicación controlada; NO ejecutada en producción.
BEGIN;

-- Estas dos funciones de Binance solo deben invocarse desde el backend con service_role.
REVOKE EXECUTE ON FUNCTION public.conciliar_pedido_binance(text,text,numeric,text,text,text,jsonb) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.conciliar_pedido_binance(text,text,numeric,text,text,text,jsonb) TO service_role;

REVOKE EXECUTE ON FUNCTION public.verificar_orden_binance_buffer(uuid) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.verificar_orden_binance_buffer(uuid) TO service_role;
ALTER FUNCTION public.conciliar_pedido_binance(text,text,numeric,text,text,text,jsonb) SET search_path = public, extensions;
ALTER FUNCTION public.verificar_orden_binance_buffer(uuid) SET search_path = public, extensions;

-- La resolución de correo por teléfono queda disponible solo al backend.
-- El endpoint de login devuelve tokens de sesión, nunca el correo resuelto.
REVOKE EXECUTE ON FUNCTION public.obtener_email_login(text) FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.obtener_email_login(text) TO service_role;
ALTER FUNCTION public.obtener_email_login(text) SET search_path = public, extensions;

-- Evitar que los endpoints administrativos tengan permisos heredados de PUBLIC/anon.
REVOKE EXECUTE ON FUNCTION public.admin_set_order_apk_pin(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.admin_set_order_apk_pin(uuid,text) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.aprobar_demo(uuid,uuid,jsonb,integer,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.aprobar_demo(uuid,uuid,jsonb,integer,text) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.finalizar_demo(uuid,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.finalizar_demo(uuid,text) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.completar_primer_cambio_clave(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.completar_primer_cambio_clave(text) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.resetear_clave_cliente(uuid) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.resetear_clave_cliente(uuid) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.save_my_push_subscription(text,text,text,text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.save_my_push_subscription(text,text,text,text) TO authenticated, service_role;
REVOKE EXECUTE ON FUNCTION public.delete_my_push_subscription(text) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.delete_my_push_subscription(text) TO authenticated, service_role;

-- El reporte contiene correos, claves maestras y PINs: permitirlo solo a administradores.
CREATE OR REPLACE FUNCTION public.get_mother_accounts_expiry_report(p_date date DEFAULT CURRENT_DATE)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_res jsonb := '[]'::jsonb;
  m record;
  p record;
  v_profiles jsonb;
BEGIN
  IF coalesce(auth.jwt() ->> 'role', '') <> 'service_role' AND NOT public.is_admin() THEN
    RAISE EXCEPTION 'No autorizado';
  END IF;

  FOR m IN
    SELECT id, plataforma, correo, coalesce(dec_text(clave), clave) as clave_dec, proveedor, max_perfiles, vence
    FROM public.mother_accounts
    WHERE activa = true AND (vence = p_date OR vence <= p_date)
    ORDER BY plataforma, correo
  LOOP
    v_profiles := '[]'::jsonb;
    FOR p IN
      SELECT nombre_perfil, pin, cliente_final, vendedor, estado
      FROM public.profiles_inventory
      WHERE mother_id = m.id AND estado = 'vendido'
      ORDER BY id
    LOOP
      v_profiles := v_profiles || jsonb_build_object(
        'perfil', p.nombre_perfil,
        'pin', p.pin,
        'cliente', p.cliente_final,
        'revendedor', coalesce(p.vendedor, 'Central')
      );
    END LOOP;

    v_res := v_res || jsonb_build_object(
      'id', m.id,
      'plataforma', m.plataforma,
      'correo', m.correo,
      'clave', m.clave_dec,
      'proveedor', coalesce(m.proveedor, 'Sin proveedor'),
      'vence', m.vence,
      'perfiles', v_profiles
    );
  END LOOP;

  RETURN v_res;
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.get_mother_accounts_expiry_report(date) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.get_mother_accounts_expiry_report(date) TO authenticated, service_role;


-- La RPC de catálogo es pública: no debe mutar pedidos/inventario al consultarse.
-- create_order() mantiene su propia llamada a release_expired() en el flujo transaccional.
DO $migration$
DECLARE
  v_def text;
  v_old text := '  PERFORM release_expired();';
BEGIN
  SELECT pg_get_functiondef('public.stock()'::regprocedure) INTO v_def;
  IF position(v_old in v_def) = 0 THEN
    RAISE EXCEPTION 'No se pudo retirar el efecto lateral de stock(); definición inesperada';
  END IF;
  v_def := replace(v_def, v_old, '');
  EXECUTE v_def;
  ALTER FUNCTION public.stock() SET search_path = public;
END;
$migration$;


-- La RPC pública de stock solo revela disponibilidad y precio minorista.
-- Conteos de vendidos/total y precio mayorista quedan para administradores/revendedores.
CREATE OR REPLACE FUNCTION public.get_available_stock()
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_result jsonb;
  v_is_admin boolean := public.is_admin();
  v_is_reseller boolean := false;
BEGIN
  IF auth.uid() IS NOT NULL THEN
    SELECT coalesce(c.es_revendedor, false) INTO v_is_reseller
    FROM public.customers c WHERE c.id = auth.uid();
  END IF;

  SELECT jsonb_agg(jsonb_build_object(
    'plataforma', sub.plataforma,
    'tipo', sub.tipo,
    'precio_usd', sub.precio_usd,
    'precio_revendedor_usd', CASE WHEN v_is_admin OR v_is_reseller THEN sub.precio_revendedor_usd ELSE NULL END,
    'disponibles', sub.disponibles,
    'vendidos', CASE WHEN v_is_admin THEN sub.vendidos ELSE NULL END,
    'total', CASE WHEN v_is_admin THEN sub.total ELSE NULL END
  )) INTO v_result
  FROM (
    SELECT
      coalesce(pr.nombre, m.plataforma, 'Servicio Digital') AS plataforma,
      coalesce(pr.tipo, 'pantalla') AS tipo,
      coalesce(pr.precio_usd, 0) AS precio_usd,
      coalesce(pr.precio_revendedor_usd, 0) AS precio_revendedor_usd,
      count(pi.id) FILTER (WHERE pi.estado = 'disponible') AS disponibles,
      count(pi.id) FILTER (WHERE pi.estado = 'vendido') AS vendidos,
      count(pi.id) AS total
    FROM public.profiles_inventory pi
    LEFT JOIN public.products pr ON pr.id = pi.product_id
    LEFT JOIN public.mother_accounts m ON m.id = pi.mother_id
    GROUP BY coalesce(pr.nombre, m.plataforma, 'Servicio Digital'), pr.tipo, pr.precio_usd, pr.precio_revendedor_usd
    ORDER BY count(pi.id) FILTER (WHERE pi.estado = 'disponible') DESC, plataforma ASC
  ) sub;

  RETURN coalesce(v_result, '[]'::jsonb);
END;
$function$;

-- La verificación BDV solo puede entregar datos de la orden al usuario propietario.
-- Se modifica la definición existente conservando íntegra la lógica de conciliación.
DO $migration$
DECLARE
  v_def text;
  v_old text := '  IF NOT FOUND OR v_order.estado <> ''pendiente'' THEN';
  v_new text := '  IF auth.uid() IS NULL OR v_order.customer_id IS DISTINCT FROM auth.uid() THEN
    RETURN jsonb_build_object(''ok'', false, ''reason'', ''Orden no autorizada'');
  END IF;

  IF NOT FOUND OR v_order.estado <> ''pendiente'' THEN';
BEGIN
  SELECT pg_get_functiondef('public.verificar_orden_bdv_buffer(uuid)'::regprocedure) INTO v_def;
  IF position(v_old in v_def) = 0 THEN
    RAISE EXCEPTION 'No se pudo aplicar la comprobación de propietario a verificar_orden_bdv_buffer; definición inesperada';
  END IF;
  v_def := replace(v_def, v_old, v_new);
  EXECUTE v_def;
  ALTER FUNCTION public.verificar_orden_bdv_buffer(uuid) SET search_path = public, extensions;
END;
$migration$;



-- Serializar conciliaciones globales del mismo ID de pago para evitar doble entrega.
DO $migration$
DECLARE
  v_def text;
  v_old_decl text := '  v_clean_ord text;';
  v_old_assign text := '  v_clean_tx := coalesce(trim(p_transaction_id), '''');';
  v_old_loop text := '  -- 2. Buscar si existe una orden pendiente que coincida';
BEGIN
  SELECT pg_get_functiondef('public.conciliar_pedido_binance(text,text,numeric,text,text,text,jsonb)'::regprocedure) INTO v_def;
  IF position(v_old_decl in v_def) = 0 OR position(v_old_assign in v_def) = 0 OR position(v_old_loop in v_def) = 0 THEN
    RAISE EXCEPTION 'No se pudo proteger la conciliación Binance global; definición inesperada';
  END IF;

  v_def := replace(v_def, v_old_decl, v_old_decl || E'\n  v_candidate_count integer := 0;');
  v_def := replace(v_def, v_old_assign, v_old_assign || E'\n  PERFORM pg_advisory_xact_lock(hashtext(v_clean_ord));\n  SELECT count(*) INTO v_candidate_count\n  FROM public.orders o\n  WHERE o.estado = ''pendiente''\n    AND o.created_at >= (now() - interval ''48 hours'')\n    AND (\n      (length(v_clean_ord) >= 6 AND coalesce(o.referencia, '''') ILIKE ''%'' || v_clean_ord || ''%'')\n      OR (length(v_clean_tx) >= 6 AND coalesce(o.referencia, '''') ILIKE ''%'' || v_clean_tx || ''%'')\n      OR (abs(coalesce(o.total_usd, 0) - p_monto_usdt) <= 0.05 AND (\n        coalesce(o.referencia, '''') ILIKE ''%binance%'' OR coalesce(o.referencia, '''') ILIKE ''%usdt%'' OR coalesce(o.referencia, '''') ILIKE ''%pay%''\n        OR (p_note IS NOT NULL AND p_note ILIKE ''%'' || substring(o.id::text from 1 for 8) || ''%'')\n        OR (p_payer_id IS NOT NULL AND p_payer_id <> '''' AND coalesce(o.referencia, '''') ILIKE ''%'' || p_payer_id || ''%'')\n      ))\n    );');
  v_def := replace(v_def, v_old_loop, E'  IF v_candidate_count > 1 THEN\n    INSERT INTO public.binance_pagos_recibidos (binance_order_id, transaction_id, monto_usdt, currency, payer_name, payer_binance_id, note, raw_data, conciliado)\n    VALUES (v_clean_ord, v_clean_tx, p_monto_usdt, ''USDT'', p_payer_name, p_payer_id, p_note, p_raw, false)\n    ON CONFLICT (binance_order_id) DO NOTHING;\n    RETURN jsonb_build_object(''ok'', true, ''matched'', false, ''buffered'', true, ''ambiguous'', true);\n  END IF;\n\n' || v_old_loop);
  EXECUTE v_def;
  ALTER FUNCTION public.conciliar_pedido_binance(text,text,numeric,text,text,text,jsonb) SET search_path = public, extensions;
END;
$migration$;


-- Conciliación Binance para checkout: limita el match a la orden del usuario autenticado.
-- La conciliación global permanece reservada a service_role.
CREATE OR REPLACE FUNCTION public.conciliar_pedido_binance_checkout(
  p_order_id uuid,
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
SET search_path = public, extensions
AS $function$
DECLARE
  v_order public.orders;
  v_pago public.binance_pagos_recibidos;
  v_cust_nombre text := '';
  v_cust_tel text := '';
  v_cust_tg bigint := NULL;
  v_cust_es_rev boolean := false;
  v_prod_nombre text := '';
  v_mother_correo text := '';
  v_mother_clave text := '';
  v_prof_nombre text := '';
  v_prof_pin text := '';
  v_clean_tx text := coalesce(trim(p_transaction_id), '');
  v_clean_ord text := coalesce(trim(p_binance_order_id), '');
  v_ref text;
  v_candidate_count integer := 0;
  v_match boolean := false;
BEGIN
  IF auth.uid() IS NULL THEN
    RAISE EXCEPTION 'Usuario no autenticado';
  END IF;
  PERFORM pg_advisory_xact_lock(hashtext(v_clean_ord));
  IF p_order_id IS NULL OR v_clean_ord = '' OR p_monto_usdt IS NULL OR p_monto_usdt <= 0 THEN
    RAISE EXCEPTION 'Datos de pago inválidos';
  END IF;

  SELECT * INTO v_order
  FROM public.orders
  WHERE id = p_order_id AND customer_id = auth.uid() AND estado = 'pendiente'
    AND created_at >= (now() - interval '48 hours')
  FOR UPDATE;

  IF NOT FOUND THEN
    RETURN jsonb_build_object('ok', false, 'matched', false, 'reason', 'Orden no autorizada o no pendiente');
  END IF;

  IF EXISTS (
    SELECT 1 FROM public.binance_pagos_recibidos
    WHERE binance_order_id = v_clean_ord AND conciliado = true
  ) THEN
    RETURN jsonb_build_object('ok', true, 'matched', false, 'already_conciliated', true);
  END IF;

  v_ref := coalesce(v_order.referencia, '');
  SELECT count(*) INTO v_candidate_count
  FROM public.orders o
  WHERE o.estado = 'pendiente'
    AND o.created_at >= (now() - interval '48 hours')
    AND (
      (length(v_clean_ord) >= 6 AND coalesce(o.referencia, '') ILIKE '%' || v_clean_ord || '%')
      OR (length(v_clean_tx) >= 6 AND coalesce(o.referencia, '') ILIKE '%' || v_clean_tx || '%')
      OR (abs(coalesce(o.total_usd, 0) - p_monto_usdt) <= 0.05 AND (
        coalesce(o.referencia, '') ILIKE '%binance%' OR coalesce(o.referencia, '') ILIKE '%usdt%' OR coalesce(o.referencia, '') ILIKE '%pay%'
        OR (p_note IS NOT NULL AND p_note ILIKE '%' || substring(o.id::text from 1 for 8) || '%')
        OR (p_payer_id IS NOT NULL AND p_payer_id <> '' AND coalesce(o.referencia, '') ILIKE '%' || p_payer_id || '%')
      ))
    );

  IF v_candidate_count > 1 THEN
    v_match := false;
  ELSIF (length(v_clean_ord) >= 6 AND v_ref ILIKE '%' || v_clean_ord || '%')
     OR (length(v_clean_tx) >= 6 AND v_ref ILIKE '%' || v_clean_tx || '%') THEN
    v_match := true;
  ELSIF abs(coalesce(v_order.total_usd, 0) - p_monto_usdt) <= 0.05 THEN
    IF v_ref ILIKE '%binance%' OR v_ref ILIKE '%usdt%' OR v_ref ILIKE '%pay%'
       OR (p_note IS NOT NULL AND p_note ILIKE '%' || substring(v_order.id::text from 1 for 8) || '%')
       OR (p_payer_id IS NOT NULL AND p_payer_id <> '' AND v_ref ILIKE '%' || p_payer_id || '%') THEN
      v_match := true;
    END IF;
  END IF;

  IF NOT v_match THEN
    INSERT INTO public.binance_pagos_recibidos (
      binance_order_id, transaction_id, monto_usdt, currency, payer_name,
      payer_binance_id, note, raw_data, conciliado
    ) VALUES (
      v_clean_ord, v_clean_tx, p_monto_usdt, 'USDT', p_payer_name,
      p_payer_id, p_note, p_raw, false
    )
    ON CONFLICT (binance_order_id) DO NOTHING;

    RETURN jsonb_build_object('ok', true, 'matched', false, 'buffered', true);
  END IF;

  PERFORM public._deliver(v_order.id);

  UPDATE public.orders
  SET conciliado_por = 'BINANCE_AUTOMATIZADO',
      referencia = coalesce(v_ref || ' [Binance: ' || v_clean_ord || ']', v_clean_ord)
  WHERE id = v_order.id;

  INSERT INTO public.binance_pagos_recibidos (
    binance_order_id, transaction_id, monto_usdt, currency, payer_name,
    payer_binance_id, note, raw_data, conciliado, conciliado_at, order_id
  ) VALUES (
    v_clean_ord, v_clean_tx, p_monto_usdt, 'USDT', p_payer_name,
    p_payer_id, p_note, p_raw, true, now(), v_order.id
  )
  ON CONFLICT (binance_order_id) DO UPDATE SET
    conciliado = true, conciliado_at = now(), order_id = v_order.id, raw_data = p_raw;

  SELECT c.nombre, c.telefono, c.telegram_chat_id, coalesce(c.es_revendedor, false)
  INTO v_cust_nombre, v_cust_tel, v_cust_tg, v_cust_es_rev
  FROM public.customers c WHERE c.id = v_order.customer_id;

  SELECT pr.nombre INTO v_prod_nombre FROM public.products pr WHERE pr.id = v_order.product_id;

  SELECT coalesce(m.correo, ''), coalesce(public.dec_text(m.clave), ''),
         coalesce(prof.nombre_perfil, ''), coalesce(prof.pin, '')
  INTO v_mother_correo, v_mother_clave, v_prof_nombre, v_prof_pin
  FROM public.orders o
  JOIN public.profiles_inventory prof ON prof.id = o.profile_id
  LEFT JOIN public.mother_accounts m ON m.id = prof.mother_id
  WHERE o.id = v_order.id;

  RETURN jsonb_build_object(
    'ok', true, 'matched', true, 'order_id', v_order.id,
    'banco', 'Binance Pay (USDT)', 'cliente', coalesce(v_cust_nombre, 'Cliente'),
    'telefono', coalesce(v_cust_tel, ''), 'telegram_chat_id', v_cust_tg,
    'es_revendedor', v_cust_es_rev,
    'cliente_rol', CASE WHEN v_cust_es_rev THEN 'Revendedor Oficial' ELSE 'Cliente Final' END,
    'producto', coalesce(v_prod_nombre, 'Servicio Digital'),
    'total_usd', v_order.total_usd, 'monto_usdt', p_monto_usdt,
    'binance_order_id', v_clean_ord, 'transaction_id', v_clean_tx,
    'payer_name', coalesce(p_payer_name, ''), 'payer_binance_id', coalesce(p_payer_id, ''),
    'correo_cuenta', v_mother_correo, 'clave_cuenta', v_mother_clave,
    'nombre_perfil', v_prof_nombre, 'pin_perfil', v_prof_pin
  );
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.conciliar_pedido_binance_checkout(uuid,text,text,numeric,text,text,text,jsonb) FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.conciliar_pedido_binance_checkout(uuid,text,text,numeric,text,text,text,jsonb) TO authenticated, service_role;


COMMIT;
