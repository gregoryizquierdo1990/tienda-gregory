-- Migracion 82: endurecimiento de acceso a franquicias y tabla admins.
-- Ejecutar en Supabase SQL Editor despues de las migraciones anteriores.
-- La migracion es idempotente y no modifica datos.

-- La lista de administradores solo puede consultarla un administrador ya autorizado.
DROP POLICY IF EXISTS "admin_read" ON public.admins;
CREATE POLICY "admin_read" ON public.admins
  FOR SELECT TO authenticated
  USING (is_admin());

-- Las solicitudes publicas solo se pueden insertar desde el formulario anonimo.
-- La lectura y gestion quedan reservadas al administrador.
DROP POLICY IF EXISTS "fq_app_auth_all" ON public.franchise_applications;
DROP POLICY IF EXISTS "franchise_apps_admin_all" ON public.franchise_applications;
CREATE POLICY "franchise_apps_admin_all" ON public.franchise_applications
  FOR ALL TO authenticated
  USING (is_admin())
  WITH CHECK (is_admin());

-- El libro mayor contiene movimientos y saldos: nunca debe ser publico.
DROP POLICY IF EXISTS "fq_wallet_anon_select" ON public.franchise_wallet_ledger;
DROP POLICY IF EXISTS "fq_wallet_auth_all" ON public.franchise_wallet_ledger;
DROP POLICY IF EXISTS "franchise_wallet_anon_select" ON public.franchise_wallet_ledger;
DROP POLICY IF EXISTS "franchise_wallet_auth_all" ON public.franchise_wallet_ledger;
DROP POLICY IF EXISTS "franchise_wallet_admin_all" ON public.franchise_wallet_ledger;
CREATE POLICY "franchise_wallet_admin_all" ON public.franchise_wallet_ledger
  FOR ALL TO authenticated
  USING (is_admin())
  WITH CHECK (is_admin());

-- La tabla base contiene datos personales, contratos, KYC y notas internas.
-- Solo los administradores autenticados pueden consultar/modificar la tabla base.
DROP POLICY IF EXISTS "franchises_admin_full" ON public.franchises;
DROP POLICY IF EXISTS "franchises_public_select" ON public.franchises;
DROP POLICY IF EXISTS "franchises_admin" ON public.franchises;
CREATE POLICY "franchises_admin" ON public.franchises
  FOR ALL TO authenticated
  USING (is_admin())
  WITH CHECK (is_admin());

REVOKE SELECT ON TABLE public.franchises FROM anon, PUBLIC;
GRANT SELECT ON TABLE public.franchises TO authenticated;

-- La tienda necesita una ficha pública mínima. La vista se ejecuta con el
-- propietario (postgres), pero solo proyecta campos no sensibles. Así se evita
-- conceder SELECT anon sobre la tabla base o exponer teléfono/correo del titular.
DROP VIEW IF EXISTS public.public_franchises;
CREATE VIEW public.public_franchises
WITH (security_barrier = true, security_invoker = false)
AS
SELECT id, subdominio, nombre_comercial, logo_url, color_primario, estado
FROM public.franchises;

REVOKE ALL ON TABLE public.public_franchises FROM PUBLIC;
GRANT SELECT ON TABLE public.public_franchises TO anon, authenticated;
