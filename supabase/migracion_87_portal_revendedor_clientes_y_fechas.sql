-- ==============================================================================
-- MIGRACIÓN 87: Portal de servicios por revendedor y trazabilidad de compra
-- Devuelve exclusivamente servicios entregados/pagados pertenecientes al revendedor
-- autenticado (o todos para administrador). No expone pedidos pendientes.
-- ==============================================================================
BEGIN;

DROP FUNCTION IF EXISTS public.my_reseller_clients();

CREATE FUNCTION public.my_reseller_clients()
RETURNS TABLE (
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
  fecha_compra timestamptz,
  vendedor_id uuid,
  vendedor_nombre text
)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_seller_name text;
  v_is_admin boolean := public.is_admin();
BEGIN
  IF auth.uid() IS NULL THEN
    RETURN;
  END IF;

  IF NOT v_is_admin THEN
    SELECT c.nombre INTO v_seller_name
    FROM public.customers c
    WHERE c.id = auth.uid() AND coalesce(c.es_revendedor, false) = true;

    IF v_seller_name IS NULL THEN
      RAISE EXCEPTION 'Acceso reservado a revendedores autorizados';
    END IF;
  END IF;

  RETURN QUERY
  SELECT DISTINCT ON (pi.id)
    pi.id,
    coalesce(c.id, o.customer_id, pi.assigned_customer_id),
    coalesce(c.nombre, o_cust.nombre, pi.cliente_final, 'Cliente asignado'),
    coalesce(c.telefono, o_cust.telefono, pi.cliente_telefono, ''),
    coalesce(c.email, o_cust.email, ''),
    coalesce(p.nombre, m.plataforma, 'Servicio digital'),
    coalesce(m.plataforma, p.nombre, 'Servicio digital'),
    pi.nombre_perfil,
    CASE WHEN pi.pin LIKE 'enc:%' THEN public.dec_text(pi.pin) ELSE pi.pin END,
    m.correo,
    CASE WHEN m.clave LIKE 'enc:%' THEN public.dec_text(m.clave) ELSE m.clave END,
    coalesce(pi.vence, o.vence),
    pi.estado,
    coalesce(o.created_at, pi.created_at),
    coalesce(o.vendedor_id, pi.vendedor_id, c.vendedor_id),
    coalesce(v.nombre, pi.vendedor, c.vendedor_nombre)
  FROM public.profiles_inventory pi
  JOIN public.mother_accounts m ON m.id = pi.mother_id
  LEFT JOIN public.products p ON p.id = pi.product_id
  LEFT JOIN LATERAL (
    SELECT ord.*
    FROM public.orders ord
    WHERE ord.profile_id = pi.id
      AND ord.estado IN ('entregado', 'pagado', 'vencido')
    ORDER BY ord.created_at DESC NULLS LAST
    LIMIT 1
  ) o ON true
  LEFT JOIN public.customers c ON c.id = pi.assigned_customer_id
  LEFT JOIN public.customers o_cust ON o_cust.id = o.customer_id
  LEFT JOIN public.customers v ON v.id = coalesce(o.vendedor_id, pi.vendedor_id, c.vendedor_id)
  WHERE
    (v_is_admin OR
      coalesce(o.vendedor_id, pi.vendedor_id, c.vendedor_id) = auth.uid() OR
      (pi.vendedor IS NOT NULL AND v_seller_name IS NOT NULL
       AND lower(trim(pi.vendedor)) = lower(trim(v_seller_name))))
    AND (
      v_is_admin OR
      o.estado IN ('entregado', 'pagado', 'vencido') OR
      (pi.estado = 'vendido' AND pi.assigned_customer_id IS NOT NULL)
    )
  ORDER BY pi.id, coalesce(o.created_at, pi.created_at) DESC NULLS LAST;
END;
$$;

REVOKE ALL ON FUNCTION public.my_reseller_clients() FROM PUBLIC, anon;
GRANT EXECUTE ON FUNCTION public.my_reseller_clients() TO authenticated;

CREATE INDEX IF NOT EXISTS idx_orders_profile_created_reseller
  ON public.orders (profile_id, created_at DESC, vendedor_id);

NOTIFY pgrst, 'reload schema';
COMMIT;
