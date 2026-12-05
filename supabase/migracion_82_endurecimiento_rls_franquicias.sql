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
-- La consulta publica debe usar exclusivamente la vista public_franchises.
DROP POLICY IF EXISTS "franchises_admin_full" ON public.franchises;
DROP POLICY IF EXISTS "franchises_public_select" ON public.franchises;
DROP POLICY IF EXISTS "franchises_admin" ON public.franchises;
CREATE POLICY "franchises_admin" ON public.franchises
  FOR ALL TO authenticated
  USING (is_admin())
  WITH CHECK (is_admin());

-- Reforzar que la vista publica (si existe) solo exponga los campos publicos
-- esperados por la tienda. No se concede SELECT anon sobre la tabla base.
REVOKE SELECT ON TABLE public.franchises FROM anon, PUBLIC;
GRANT SELECT ON TABLE public.franchises TO authenticated;
