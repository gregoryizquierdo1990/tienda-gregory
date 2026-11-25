-- ==============================================================================
-- MIGRACIÓN 76: ASIGNACIÓN AUTOMÁTICA DE NUEVOS CLIENTES A PABLO GONZALEZ
-- Y CONTROL CENTRAL DE REVENDEDORES
-- Fecha: 2026-11-24
-- Autor: Antigravity & Gregory Izquierdo
-- Descripción:
--   1. Todo nuevo cliente que se registre en la tienda en línea es asignado
--      automáticamente al Revendedor Pablo González (b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c).
--   2. EXCEPCIÓN: Los usuarios que asciendan a revendedor (o sean revendedores)
--      quedan bajo la total tutoría, supervisión y control de la Sede Central
--      (vendedor_id = NULL / vendedor_nombre = NULL).
--   3. Se crea el trigger before insert/update trg_auto_assign_customer_vendedor.
--   4. Se actualizan las funciones handle_new_user() y switch_customer_role().
--   5. Se asignan clientes huérfanos sin vendedor a Pablo González.
-- ==============================================================================

-- 1. Función y Trigger de asignación automática en la tabla customers
CREATE OR REPLACE FUNCTION public.fn_auto_assign_customer_vendedor()
RETURNS trigger
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_pablo_id uuid := 'b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c'::uuid;
  v_pablo_nombre text := 'Pablo Gonzalez';
BEGIN
  -- A. Si el usuario es o asciende a Revendedor:
  --    Queda bajo tutoría y control directo de Sede Central (vendedor_id = NULL).
  IF NEW.es_revendedor = true THEN
    IF NEW.id != v_pablo_id THEN
      NEW.vendedor_id := NULL;
      NEW.vendedor_nombre := NULL;
    END IF;
  ELSE
    -- B. Si es un cliente regular (no revendedor):
    --    Se asigna automáticamente a Pablo González si no tiene vendedor asignado
    IF NEW.vendedor_id IS NULL AND NEW.id != v_pablo_id THEN
      NEW.vendedor_id := v_pablo_id;
      NEW.vendedor_nombre := v_pablo_nombre;
    END IF;
  END IF;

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
  v_pablo_id uuid := 'b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c'::uuid;
  v_pablo_nombre text := 'Pablo Gonzalez';
BEGIN
  assigned_code := get_next_customer_code(false); -- Código de cliente CLT:...
  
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
    CASE WHEN new.id = v_pablo_id THEN NULL ELSE v_pablo_id END,
    CASE WHEN new.id = v_pablo_id THEN NULL ELSE v_pablo_nombre END
  )
  ON CONFLICT (id) DO UPDATE SET
    codigo_identificacion = coalesce(customers.codigo_identificacion, assigned_code),
    vendedor_id = coalesce(customers.vendedor_id, excluded.vendedor_id),
    vendedor_nombre = coalesce(customers.vendedor_nombre, excluded.vendedor_nombre);

  RETURN new;
END;
$fn$;


-- 3. Actualizar switch_customer_role() para garantizar control central al ascender
CREATE OR REPLACE FUNCTION public.switch_customer_role(p_customer_id uuid, p_make_reseller boolean)
RETURNS text
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $fn$
DECLARE
  new_code text;
  v_pablo_id uuid := 'b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c'::uuid;
  v_pablo_nombre text := 'Pablo Gonzalez';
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
    -- Descenso a cliente común: asignado al revendedor Pablo González
    UPDATE public.customers
    SET es_revendedor = false,
        codigo_identificacion = new_code,
        vendedor_id = CASE WHEN p_customer_id = v_pablo_id THEN NULL ELSE v_pablo_id END,
        vendedor_nombre = CASE WHEN p_customer_id = v_pablo_id THEN NULL ELSE v_pablo_nombre END
    WHERE id = p_customer_id;
  END IF;

  RETURN new_code;
END;
$fn$;

GRANT EXECUTE ON FUNCTION public.switch_customer_role(uuid, boolean) TO authenticated;


-- 4. Asignar a Pablo González clientes actuales regulares sin vendedor
UPDATE public.customers
SET vendedor_id = 'b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c',
    vendedor_nombre = 'Pablo Gonzalez'
WHERE es_revendedor = false
  AND (vendedor_id IS NULL OR vendedor_id = '')
  AND id != 'b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c'
  AND lower(nombre) NOT LIKE '%demo%'
  AND lower(nombre) NOT LIKE '%agente ia%';

-- 5. Garantizar que todos los revendedores (excepto Pablo González en su auto-registro) no tengan intermediarios
UPDATE public.customers
SET vendedor_id = NULL,
    vendedor_nombre = NULL
WHERE es_revendedor = true
  AND id != 'b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c';
