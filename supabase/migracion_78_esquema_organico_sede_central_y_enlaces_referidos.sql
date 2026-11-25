-- ==============================================================================
-- MIGRACIÓN 78: MODELO ORGÁNICO SEDE CENTRAL Y REFERIDOS POR ENLACE DE REVENDEDOR
-- Fecha: 2026-11-25
-- Autor: Antigravity & Gregory Izquierdo
-- Descripción:
--   1. Los clientes que se registran directamente en la tienda web (tráfico orgánico)
--      pertenecen a Sede Central (vendedor_id = NULL / vendedor_nombre = NULL).
--      Pagan a las cuentas de Sede Central y la ganancia se distribuye bajo el
--      modelo oficial 50% Gregory / 25% Caja Operativa / 25% Reserva Estratégica.
--   2. Únicamente los clientes que se registren mediante el enlace de referido de un
--      revendedor (?ref=pablo, ?ref=RVD:1001, etc.) o por venta directa quedan
--      vinculados a la cartera de dicho revendedor.
--   3. Todo cliente que ascienda a Revendedor pasa a tutela, control y supervisión
--      directa de Sede Central (vendedor_id = NULL).
--   4. Se actualizan las funciones fn_auto_assign_customer_vendedor(), handle_new_user()
--      y switch_customer_role().
-- ==============================================================================

-- 1. Función y Trigger de asignación de clientes
CREATE OR REPLACE FUNCTION public.fn_auto_assign_customer_vendedor()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
BEGIN
  -- A. Si el usuario es o asciende a Revendedor:
  --    Queda bajo tutoría y control directo de Sede Central (vendedor_id = NULL).
  IF NEW.es_revendedor = true THEN
    NEW.vendedor_id := NULL;
    NEW.vendedor_nombre := NULL;
  END IF;

  -- B. Si es un cliente regular (no revendedor):
  --    Si ya trae vendedor_id (por enlace de referido o asignación manual de Sede Central), se respeta.
  --    Si viene sin vendedor_id (registro orgánico en la web), queda como cliente de Sede Central (vendedor_id = NULL).

  RETURN NEW;
END;
$$;

DROP TRIGGER IF EXISTS trg_auto_assign_customer_vendedor ON public.customers;
CREATE TRIGGER trg_auto_assign_customer_vendedor
BEFORE INSERT OR UPDATE OF es_revendedor, vendedor_id
ON public.customers
FOR EACH ROW
EXECUTE FUNCTION public.fn_auto_assign_customer_vendedor();


-- 2. Actualizar handle_new_user() para registros directos de auth.users
CREATE OR REPLACE FUNCTION public.handle_new_user()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $fn$
DECLARE
  assigned_code text;
  v_ref_id uuid := NULL;
  v_ref_nombre text := NULL;
BEGIN
  assigned_code := get_next_customer_code(false); -- Código de cliente CLT:...
  
  -- Si el registro incluye metadata de referido (vendedor_id / vendedor_nombre)
  IF (new.raw_user_meta_data->>'vendedor_id') IS NOT NULL AND (new.raw_user_meta_data->>'vendedor_id') != '' THEN
    v_ref_id := (new.raw_user_meta_data->>'vendedor_id')::uuid;
    v_ref_nombre := new.raw_user_meta_data->>'vendedor_nombre';
  END IF;

  INSERT INTO public.customers (
    id,
    nombre,
    email,
    telefono,
    codigo_identificacion,
    es_revendedor,
    vendedor_id,
    vendedor_nombre
  )
  VALUES (
    new.id,
    coalesce(new.raw_user_meta_data->>'full_name', new.raw_user_meta_data->>'nombre'),
    new.email,
    coalesce(new.phone, new.raw_user_meta_data->>'telefono'),
    assigned_code,
    false,
    v_ref_id,
    v_ref_nombre
  )
  ON CONFLICT (id) DO UPDATE SET
    codigo_identificacion = coalesce(customers.codigo_identificacion, assigned_code),
    vendedor_id = coalesce(customers.vendedor_id, excluded.vendedor_id),
    vendedor_nombre = coalesce(customers.vendedor_nombre, excluded.vendedor_nombre);

  RETURN new;
END;
$fn$;


-- 3. Actualizar switch_customer_role()
CREATE OR REPLACE FUNCTION public.switch_customer_role(p_customer_id uuid, p_make_reseller boolean)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $fn$
DECLARE
  new_code text;
BEGIN
  IF NOT is_admin() THEN
    RAISE EXCEPTION 'No autorizado';
  END IF;

  new_code := get_next_customer_code(p_make_reseller);

  IF p_make_reseller = true THEN
    -- Ascenso a revendedor: control y tutoría total de Sede Central
    UPDATE public.customers
    SET es_revendedor = true,
        codigo_identificacion = new_code,
        vendedor_id = NULL,
        vendedor_nombre = NULL
    WHERE id = p_customer_id;
  ELSE
    -- Descenso a cliente común: retorna a Sede Central
    UPDATE public.customers
    SET es_revendedor = false,
        codigo_identificacion = new_code,
        vendedor_id = NULL,
        vendedor_nombre = NULL
    WHERE id = p_customer_id;
  END IF;

  RETURN new_code;
END;
$fn$;

GRANT EXECUTE ON FUNCTION public.switch_customer_role(uuid, boolean) TO authenticated;
