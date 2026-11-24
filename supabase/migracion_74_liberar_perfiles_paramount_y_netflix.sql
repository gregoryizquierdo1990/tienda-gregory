-- ==============================================================================
-- MIGRACIÓN 74: Liberación de Perfiles de Paramount+ y Netflix para Venta Inmediata
-- ==============================================================================
-- 1. Paramount+ (safard334@mirai.re): Perfil 5 (Carlos León) y Perfil 4 (Gepeto)
-- 2. Netflix (birgulbgck_tr@maxfullmovi.com): Perfil 3 y Perfil 5

DO $$
DECLARE
  v_p RECORD;
BEGIN
  -- 1. PARAMOUNT+ (safard334@mirai.re) - Perfiles 4 y 5
  FOR v_p IN
    SELECT pi.id, pi.nombre_perfil
    FROM public.profiles_inventory pi
    JOIN public.mother_accounts ma ON ma.id = pi.mother_id
    WHERE lower(ma.correo) = 'safard334@mirai.re'
      AND (
        pi.nombre_perfil ILIKE '%5%' 
        OR pi.nombre_perfil ILIKE '%4%' 
        OR pi.cliente_final ILIKE '%carlos%' 
        OR pi.cliente_final ILIKE '%gepe%'
      )
  LOOP
    -- Liberar perfil en inventario dejándolo disponible para la venta
    UPDATE public.profiles_inventory
    SET estado = 'disponible',
        inicia = NULL,
        vence = NULL,
        assigned_customer_id = NULL,
        cliente_final = NULL,
        cliente_telefono = NULL,
        vendedor_id = NULL,
        vendedor = NULL,
        no_renueva = FALSE,
        no_renueva_reportado_at = NULL,
        no_renueva_motivo = NULL,
        no_renueva_por = NULL
    WHERE id = v_p.id;

    -- Cerrar órdenes anteriores para que no figuren en activo ni en calendario
    UPDATE public.orders
    SET estado = 'vencido',
        no_renueva = TRUE,
        no_renueva_motivo = 'Perfil liberado y puesto a la venta por administración'
    WHERE profile_id = v_p.id
      AND estado IN ('entregado', 'pagado');
  END LOOP;

  -- 2. NETFLIX (birgulbgck_tr@maxfullmovi.com) - Perfiles 3 y 5
  FOR v_p IN
    SELECT pi.id, pi.nombre_perfil
    FROM public.profiles_inventory pi
    JOIN public.mother_accounts ma ON ma.id = pi.mother_id
    WHERE lower(ma.correo) = 'birgulbgck_tr@maxfullmovi.com'
      AND (
        pi.nombre_perfil ILIKE '%3%' 
        OR pi.nombre_perfil ILIKE '%5%'
      )
  LOOP
    -- Liberar perfil en inventario dejándolo disponible para la venta
    UPDATE public.profiles_inventory
    SET estado = 'disponible',
        inicia = NULL,
        vence = NULL,
        assigned_customer_id = NULL,
        cliente_final = NULL,
        cliente_telefono = NULL,
        vendedor_id = NULL,
        vendedor = NULL,
        no_renueva = FALSE,
        no_renueva_reportado_at = NULL,
        no_renueva_motivo = NULL,
        no_renueva_por = NULL
    WHERE id = v_p.id;

    -- Cerrar órdenes anteriores para que no figuren en activo ni en calendario
    UPDATE public.orders
    SET estado = 'vencido',
        no_renueva = TRUE,
        no_renueva_motivo = 'Perfil liberado y puesto a la venta por administración'
    WHERE profile_id = v_p.id
      AND estado IN ('entregado', 'pagado');
  END LOOP;
END $$;
