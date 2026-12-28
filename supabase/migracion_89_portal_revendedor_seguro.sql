-- =============================================================================
-- MIGRACIÓN 89: PORTAL REVENDEDOR CON AISLAMIENTO POR UUID Y FECHA DE COMPRA
-- Mantiene el RPC anterior intacto; la tienda pasa a consumir esta versión segura.
-- =============================================================================

-- Algunos registros históricos pueden contener cifrados antiguos o dañados.
-- Un registro inválido no debe tumbar todo el portal ni exponer el ciphertext.
CREATE OR REPLACE FUNCTION public._try_dec_text(p_value text)
RETURNS text
LANGUAGE plpgsql
SET search_path TO 'public', 'extensions'
AS $function$
BEGIN
  IF p_value IS NULL THEN RETURN NULL; END IF;
  IF p_value NOT LIKE 'enc:%' THEN RETURN p_value; END IF;
  BEGIN
    RETURN public.dec_text(p_value);
  EXCEPTION WHEN OTHERS THEN
    RETURN NULL;
  END;
END;
$function$;
REVOKE ALL ON FUNCTION public._try_dec_text(text) FROM PUBLIC, anon, authenticated;

CREATE OR REPLACE FUNCTION public.my_reseller_clients_v2()
RETURNS TABLE(
  profile_id uuid,
  cliente_id uuid,
  cliente_nombre text,
  cliente_telefono text,
  cliente_email text,
  servicio text,
  plataforma text,
  nombre_perfil text,
  pin text,
  correo text,
  clave text,
  vence date,
  estado text,
  no_renueva boolean,
  tiene_pendiente boolean,
  orden_pendiente_id uuid,
  orden_pendiente_ref text,
  fecha_compra timestamptz
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
BEGIN
  IF v_user_id IS NULL THEN
    RETURN;
  END IF;

  -- El portal solo devuelve filas a un revendedor autenticado.
  IF NOT EXISTS (
    SELECT 1 FROM public.customers c
    WHERE c.id = v_user_id AND coalesce(c.es_revendedor, false) IS TRUE
  ) THEN
    RETURN;
  END IF;

  RETURN QUERY
  SELECT
    pi.id,
    coalesce(c.id, last_order.customer_id),
    coalesce(nullif(trim(pi.cliente_final), ''), c.nombre, last_customer.nombre, 'Cliente Asignado'),
    coalesce(nullif(trim(pi.cliente_telefono), ''), c.telefono, last_customer.telefono, ''),
    coalesce(c.email, last_customer.email, ''),
    coalesce(p.nombre, m.plataforma),
    m.plataforma,
    pi.nombre_perfil,
    public._try_dec_text(pi.pin),
    m.correo,
    public._try_dec_text(m.clave),
    pi.vence,
    pi.estado,
    coalesce(pi.no_renueva, false),
    (pending_order.id IS NOT NULL),
    pending_order.id,
    pending_order.referencia,
    last_order.created_at
  FROM public.profiles_inventory pi
  JOIN public.mother_accounts m ON m.id = pi.mother_id
  LEFT JOIN public.products p ON p.id = pi.product_id
  LEFT JOIN public.customers c ON c.id = pi.assigned_customer_id
  LEFT JOIN LATERAL (
    SELECT o.customer_id, o.created_at
    FROM public.orders o
    WHERE o.profile_id = pi.id
      AND o.estado IN ('entregado', 'pagado')
      AND (o.vendedor_id = v_user_id OR (o.customer_id = pi.assigned_customer_id AND c.vendedor_id = v_user_id))
    ORDER BY o.created_at DESC
    LIMIT 1
  ) last_order ON true
  LEFT JOIN public.customers last_customer ON last_customer.id = last_order.customer_id
  LEFT JOIN LATERAL (
    SELECT o.id, o.referencia
    FROM public.orders o
    WHERE o.profile_id = pi.id
      AND o.estado = 'pendiente'
      AND (o.vendedor_id = v_user_id OR (o.customer_id = pi.assigned_customer_id AND c.vendedor_id = v_user_id))
    ORDER BY o.created_at DESC
    LIMIT 1
  ) pending_order ON true
  WHERE pi.estado = 'vendido'
    AND (
      pi.vendedor_id = v_user_id
      OR c.vendedor_id = v_user_id
      OR pi.assigned_customer_id = v_user_id
      OR last_order.customer_id = v_user_id
      OR EXISTS (
        SELECT 1 FROM public.orders owned_order
        WHERE owned_order.profile_id = pi.id
          AND owned_order.vendedor_id = v_user_id
      )
    )

  UNION ALL

  SELECT
    NULL::uuid,
    c.id,
    coalesce(c.nombre, 'Cliente Asignado'),
    coalesce(c.telefono, ''),
    coalesce(c.email, ''),
    coalesce(p.nombre, 'Servicio APK'),
    'APK / Licencia',
    coalesce(o.datos_recarga->>'app', 'Dispositivo'),
    coalesce(o.datos_recarga->>'pin', o.datos_recarga->>'codigo_activacion', 'Sin PIN'),
    'N/A (APK)',
    'N/A',
    o.vence,
    o.estado,
    coalesce(o.no_renueva, false),
    false,
    NULL::uuid,
    NULL::text,
    o.created_at
  FROM public.orders o
  JOIN public.products p ON p.id = o.product_id
  JOIN public.customers c ON c.id = o.customer_id
  WHERE o.profile_id IS NULL
    AND o.estado IN ('entregado', 'pagado')
    AND (o.vendedor_id = v_user_id OR c.vendedor_id = v_user_id)
  ORDER BY 18 DESC NULLS LAST;
END;
$function$;

REVOKE ALL ON FUNCTION public.my_reseller_clients_v2() FROM PUBLIC, anon;
-- Deshabilitar el RPC histórico: filtraba por nombre de vendedor y podía cruzar datos.
REVOKE ALL ON FUNCTION public.my_reseller_clients() FROM PUBLIC, anon, authenticated;
GRANT EXECUTE ON FUNCTION public.my_reseller_clients_v2() TO authenticated;
