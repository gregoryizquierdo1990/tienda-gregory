-- ==============================================================================
-- MIGRACIÓN 70: SEPARACIÓN DE XUPERTV EN CATÁLOGO Y GESTIÓN DE PIN / ACTIVACIÓN APK
-- ==============================================================================

BEGIN;

-- ------------------------------------------------------------------------------
-- 1. SEPARAR XUPERTV EN DOS PRODUCTOS CON MISMOS PRECIOS
-- ------------------------------------------------------------------------------

-- Producto 1: XUPERTV APK (TELÉFONOS)
UPDATE public.products
SET nombre = 'XUPERTV APK (TELÉFONOS)',
    descripcion = 'Código de activación XUPERTV APK para teléfonos Android. Canales en vivo, series y películas prémium.',
    precio_usd = 3.00,
    precio_revendedor_usd = 2.00,
    precio_binance_usd = 1.20,
    costo_usdt = 0.95,
    duracion_dias = 30,
    garantia_dias = 30,
    tipo = 'servicio',
    activo = true
WHERE id = 'a1b2c3d4-0005-4000-8000-000000000005';

-- Producto 2: XUPERTV APK (SMART TV / TV BOX)
INSERT INTO public.products (
  id, category_id, categoria, nombre, tipo, precio_usd, precio_revendedor_usd, precio_binance_usd,
  costo_usdt, costo_bs, duracion_dias, garantia_dias, orden, activo, descripcion, permite_cuotas, es_exclusivo_central
)
VALUES (
  'a1b2c3d4-0005-4000-8000-00000000005b',
  'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
  'Música & Productividad',
  'XUPERTV APK (SMART TV / TV BOX)',
  'servicio',
  3.00, 2.00, 1.20,
  0.95, 0.00, 30, 30, 31, true,
  'Código de activación XUPERTV APK para Smart TVs, TV Box y Firestick. Canales en vivo y entretenimiento en alta definición.',
  false, false
)
ON CONFLICT (id) DO UPDATE SET
  nombre = EXCLUDED.nombre,
  descripcion = EXCLUDED.descripcion,
  precio_usd = EXCLUDED.precio_usd,
  precio_revendedor_usd = EXCLUDED.precio_revendedor_usd,
  precio_binance_usd = EXCLUDED.precio_binance_usd,
  costo_usdt = EXCLUDED.costo_usdt,
  activo = true;

-- ------------------------------------------------------------------------------
-- 2. ACTUALIZAR admin_get_order_credentials PARA RETORNAR PIN / CÓDIGO APK
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_get_order_credentials(p_order_id uuid)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_res jsonb;
BEGIN
  IF NOT (is_admin() OR auth.role() = 'service_role' OR current_user IN ('postgres', 'supabase_admin')) THEN
    RAISE EXCEPTION 'No autorizado: Solo administradores pueden consultar credenciales de órdenes';
  END IF;

  SELECT jsonb_build_object(
    'order_id', o.id,
    'estado', o.estado,
    'inicia', o.inicia,
    'vence', o.vence,
    'dias_restantes', CASE WHEN o.vence IS NOT NULL THEN (o.vence - CURRENT_DATE) ELSE NULL END,
    'servicio', COALESCE(pr.nombre, ma.plataforma, 'Servicio Digital'),
    'plataforma', COALESCE(ma.plataforma, pr.nombre, ''),
    'tipo_producto', COALESCE(pr.tipo, 'servicio'),
    'es_apk', (UPPER(COALESCE(pr.nombre, '')) LIKE '%APK%' OR UPPER(COALESCE(pr.nombre, '')) LIKE '%XUPER%'),
    'cliente_nombre', COALESCE(c.nombre, c.email, 'Cliente'),
    'cliente_telefono', COALESCE(c.telefono, ''),
    'cliente_email', COALESCE(c.email, ''),
    'perfil', COALESCE(pi.nombre_perfil, ''),
    'pin', COALESCE(safe_dec_text(pi.pin), o.datos_recarga->>'pin', o.datos_recarga->>'codigo_activacion', ''),
    'correo', COALESCE(safe_dec_text(ma.correo), ''),
    'clave', COALESCE(safe_dec_text(ma.clave), ''),
    'datos_recarga', o.datos_recarga,
    'referencia', o.referencia,
    'total_usd', o.total_usd,
    'total_bs', o.total_bs,
    'profile_id', o.profile_id,
    'mother_id', pi.mother_id
  ) INTO v_res
  FROM orders o
  LEFT JOIN customers c ON c.id = o.customer_id
  LEFT JOIN products pr ON pr.id = o.product_id
  LEFT JOIN profiles_inventory pi ON pi.id = o.profile_id
  LEFT JOIN mother_accounts ma ON ma.id = pi.mother_id
  WHERE o.id = p_order_id;

  RETURN v_res;
END;
$function$;

-- ------------------------------------------------------------------------------
-- 3. RPC PARA ASIGNAR O ACTUALIZAR PIN MANUAL DE APK DESDE EL PANEL ADMIN
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.admin_set_order_apk_pin(p_order_id uuid, p_pin text)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_recarga jsonb;
BEGIN
  IF NOT (is_admin() OR auth.role() = 'service_role' OR current_user IN ('postgres', 'supabase_admin')) THEN
    RAISE EXCEPTION 'No autorizado';
  END IF;

  SELECT COALESCE(datos_recarga, '{}'::jsonb) INTO v_recarga FROM orders WHERE id = p_order_id;
  v_recarga := v_recarga || jsonb_build_object('codigo_activacion', trim(p_pin), 'pin', trim(p_pin));

  UPDATE orders
  SET datos_recarga = v_recarga,
      estado = CASE WHEN estado = 'pendiente' THEN 'entregado' ELSE estado END,
      entregado_at = COALESCE(entregado_at, now())
  WHERE id = p_order_id;

  RETURN jsonb_build_object('success', true, 'pin', trim(p_pin));
END;
$function$;

-- ------------------------------------------------------------------------------
-- 4. ACTUALIZAR my_credentials PARA MOSTRAR CÓDIGOS DE ACTIVACIÓN AL CLIENTE
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.my_credentials()
 RETURNS TABLE(order_id uuid, servicio text, tipo text, correo text, clave text, perfil text, pin text, vence date)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
BEGIN
  RETURN QUERY
  -- 1. Órdenes con cuenta madre / inventario
  SELECT 
    o.id AS order_id, 
    p.nombre AS servicio, 
    p.tipo, 
    COALESCE(m.correo, '') AS correo, 
    COALESCE(safe_dec_text(m.clave), '') AS clave, 
    COALESCE(pi.nombre_perfil, '') AS perfil, 
    COALESCE(safe_dec_text(pi.pin), o.datos_recarga->>'pin', o.datos_recarga->>'codigo_activacion', '') AS pin, 
    o.vence
  FROM orders o 
  JOIN products p ON p.id = o.product_id 
  JOIN profiles_inventory pi ON pi.id = o.profile_id 
  JOIN mother_accounts m ON m.id = pi.mother_id
  WHERE o.customer_id = auth.uid() AND o.estado = 'entregado'

  UNION ALL

  -- 2. Órdenes de tipo servicio o APK sin cuenta madre pero con código de activación
  SELECT 
    o.id AS order_id, 
    p.nombre AS servicio, 
    p.tipo, 
    '' AS correo, 
    '' AS clave, 
    'Código de Activación' AS perfil, 
    COALESCE(o.datos_recarga->>'pin', o.datos_recarga->>'codigo_activacion', 'Activación manual') AS pin, 
    o.vence
  FROM orders o 
  JOIN products p ON p.id = o.product_id 
  WHERE o.customer_id = auth.uid() 
    AND o.estado = 'entregado'
    AND o.profile_id IS NULL
    AND (p.tipo = 'servicio' OR UPPER(p.nombre) LIKE '%APK%');
END;
$function$;

COMMIT;
