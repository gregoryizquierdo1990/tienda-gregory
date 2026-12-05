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

COMMIT;
