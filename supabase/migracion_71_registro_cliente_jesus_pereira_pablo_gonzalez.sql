-- ==============================================================================
-- REGISTRO Y CONCILIACIÓN: CLIENTE JESUS PEREIRA (GESTIONADO POR PABLO GONZALEZ)
-- ==============================================================================

BEGIN;

-- 1. Actualización de credenciales y asignación de gestor
UPDATE auth.users
SET encrypted_password = crypt('434069', gen_salt('bf')),
    email_confirmed_at = COALESCE(email_confirmed_at, now()),
    raw_user_meta_data = raw_user_meta_data || '{"email_verified":true}'::jsonb
WHERE id = '94c4eb29-b3fe-408b-900f-46a161ed3952';

UPDATE public.customers
SET vendedor_id = 'b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c',
    vendedor_nombre = 'Pablo Gonzalez',
    debe_cambiar_password = false
WHERE id = '94c4eb29-b3fe-408b-900f-46a161ed3952';

-- 2. Asegurar inclusión de órdenes APK en la vista de clientes del revendedor
CREATE OR REPLACE FUNCTION public.my_reseller_clients()
 RETURNS TABLE(profile_id uuid, cliente_id uuid, cliente_nombre text, cliente_telefono text, cliente_email text, servicio text, plataforma text, nombre_perfil text, pin text, correo text, clave text, vence date, estado text, no_renueva boolean, tiene_pendiente boolean, orden_pendiente_id uuid, orden_pendiente_ref text)
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO 'public', 'extensions'
AS $function$
declare
  v_user_id uuid := auth.uid();
  v_is_adm boolean := false;
  v_seller_name text := null;
begin
  if v_user_id is null then return; end if;

  v_is_adm := is_admin();
  select nombre into v_seller_name from customers where id = v_user_id;

  if v_is_adm then
    return query
    select distinct
      pi.id as profile_id,
      coalesce(c.id, o.customer_id) as cliente_id,
      coalesce(nullif(trim(pi.cliente_final), ''), c.nombre, o_cust.nombre, 'Cliente Tienda') as cliente_nombre,
      coalesce(nullif(trim(pi.cliente_telefono), ''), c.telefono, o_cust.telefono, '') as cliente_telefono,
      coalesce(c.email, o_cust.email, '') as cliente_email,
      coalesce(p.nombre, m.plataforma) as servicio,
      m.plataforma as plataforma,
      pi.nombre_perfil as nombre_perfil,
      case when pi.pin like 'enc:%' then dec_text(pi.pin) else pi.pin end as pin,
      m.correo as correo,
      case when m.clave like 'enc:%' then dec_text(m.clave) else m.clave end as clave,
      coalesce(pi.vence, o.vence) as vence,
      pi.estado as estado,
      coalesce(pi.no_renueva, false) as no_renueva,
      (ord_pend.p_id is not null) as tiene_pendiente,
      ord_pend.p_id as orden_pendiente_id,
      ord_pend.p_ref as orden_pendiente_ref
    from profiles_inventory pi
    join mother_accounts m on m.id = pi.mother_id
    left join products p on p.id = pi.product_id
    left join customers c on c.id = pi.assigned_customer_id
    left join orders o on o.profile_id = pi.id and o.estado in ('entregado', 'pagado')
    left join customers o_cust on o_cust.id = o.customer_id
    left join lateral (
      select o2.id as p_id, o2.referencia as p_ref
      from public.orders o2
      where o2.profile_id = pi.id and o2.estado = 'pendiente'
      order by o2.created_at desc limit 1
    ) ord_pend on true
    where (
      (pi.vendedor_id is null and coalesce(c.vendedor_id, o.vendedor_id) is null)
      or lower(trim(coalesce(pi.vendedor, ''))) in ('directo tienda', 'tienda', 'directo')
      or lower(trim(coalesce(c.vendedor_nombre, o_cust.vendedor_nombre, ''))) in ('directo tienda', 'tienda', 'directo')
    )
    order by vence asc nulls last;

  else
    return query
    select distinct
      pi.id as profile_id,
      coalesce(c.id, o.customer_id) as cliente_id,
      coalesce(nullif(trim(pi.cliente_final), ''), c.nombre, o_cust.nombre, 'Cliente Asignado') as cliente_nombre,
      coalesce(nullif(trim(pi.cliente_telefono), ''), c.telefono, o_cust.telefono, '') as cliente_telefono,
      coalesce(c.email, o_cust.email, '') as cliente_email,
      coalesce(p.nombre, m.plataforma) as servicio,
      m.plataforma as plataforma,
      pi.nombre_perfil as nombre_perfil,
      case when pi.pin like 'enc:%' then dec_text(pi.pin) else pi.pin end as pin,
      m.correo as correo,
      case when m.clave like 'enc:%' then dec_text(m.clave) else m.clave end as clave,
      coalesce(pi.vence, o.vence) as vence,
      pi.estado as estado,
      coalesce(pi.no_renueva, false) as no_renueva,
      (ord_pend.p_id is not null) as tiene_pendiente,
      ord_pend.p_id as orden_pendiente_id,
      ord_pend.p_ref as orden_pendiente_ref
    from profiles_inventory pi
    join mother_accounts m on m.id = pi.mother_id
    left join products p on p.id = pi.product_id
    left join customers c on c.id = pi.assigned_customer_id
    left join orders o on o.profile_id = pi.id and o.estado in ('entregado', 'pagado')
    left join customers o_cust on o_cust.id = o.customer_id
    left join lateral (
      select o2.id as p_id, o2.referencia as p_ref
      from public.orders o2
      where o2.profile_id = pi.id and o2.estado = 'pendiente'
      order by o2.created_at desc limit 1
    ) ord_pend on true
    where (
      pi.vendedor_id = v_user_id
      or c.vendedor_id = v_user_id
      or o.vendedor_id = v_user_id
      or pi.assigned_customer_id = v_user_id
      or o.customer_id = v_user_id
      or (pi.vendedor is not null and v_seller_name is not null and lower(trim(pi.vendedor)) = lower(trim(v_seller_name)))
      or exists (
        select 1 from public.customers cust
        where cust.id = v_user_id
          and (
            lower(trim(coalesce(pi.vendedor, ''))) in (lower(trim(coalesce(cust.nombre, ''))), lower(trim(coalesce(cust.codigo_identificacion, ''))))
            or (coalesce(cust.codigo_identificacion, '') = 'RVD:1001' and lower(coalesce(pi.vendedor, '')) like '%pablo%')
          )
      )
    )

    UNION ALL

    -- Órdenes de servicios APK entregados al cliente asignado al revendedor
    select
      null::uuid as profile_id,
      c.id as cliente_id,
      coalesce(c.nombre, 'Cliente Asignado') as cliente_nombre,
      coalesce(c.telefono, '') as cliente_telefono,
      coalesce(c.email, '') as cliente_email,
      coalesce(p.nombre, 'Servicio APK') as servicio,
      'APK / Licencia' as plataforma,
      coalesce(o.datos_recarga->>'app', 'Dispositivo') as nombre_perfil,
      coalesce(o.datos_recarga->>'pin', o.datos_recarga->>'codigo_activacion', 'Sin PIN') as pin,
      'N/A (APK)' as correo,
      'N/A' as clave,
      o.vence as vence,
      o.estado as estado,
      coalesce(o.no_renueva, false) as no_renueva,
      false as tiene_pendiente,
      null::uuid as orden_pendiente_id,
      null::text as orden_pendiente_ref
    from orders o
    join products p on p.id = o.product_id
    join customers c on c.id = o.customer_id
    where o.profile_id is null
      and o.estado in ('entregado', 'pagado')
      and (
        o.vendedor_id = v_user_id
        or c.vendedor_id = v_user_id
      )
    order by vence asc nulls last;
  end if;
end;
$function$;

COMMIT;
