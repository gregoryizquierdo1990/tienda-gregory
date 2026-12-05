BEGIN;

-- Public franchise cards expose only safe columns and only active records.
-- The invoker view avoids owner-level RLS bypass; anon receives column-level
-- SELECT on the six projected columns and an RLS policy limited to active rows.
DROP POLICY IF EXISTS franchises_public_select ON public.franchises;
CREATE POLICY franchises_public_select ON public.franchises
  FOR SELECT TO anon
  USING (estado = 'activo');

GRANT SELECT (id, subdominio, nombre_comercial, logo_url, color_primario, estado)
  ON TABLE public.franchises TO anon;

CREATE OR REPLACE VIEW public.public_franchises
WITH (security_barrier = true, security_invoker = true)
AS
SELECT id, subdominio, nombre_comercial, logo_url, color_primario, estado
FROM public.franchises;

REVOKE ALL ON TABLE public.public_franchises FROM PUBLIC;
GRANT SELECT ON TABLE public.public_franchises TO anon, authenticated;

COMMIT;