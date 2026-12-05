-- Migracion 84: retirar grants SQL heredados en tablas sensibles de franquicias.
-- RLS sigue siendo la capa de filas; estos grants limitan además el acceso a nivel tabla.
BEGIN;

REVOKE ALL PRIVILEGES ON TABLE public.admins FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.admins TO authenticated;

REVOKE ALL PRIVILEGES ON TABLE public.franchise_applications FROM anon, PUBLIC;
GRANT INSERT ON TABLE public.franchise_applications TO anon;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.franchise_applications TO authenticated;

REVOKE ALL PRIVILEGES ON TABLE public.franchise_wallet_ledger FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.franchise_wallet_ledger TO authenticated;

REVOKE ALL PRIVILEGES ON TABLE public.franchises FROM anon, PUBLIC;
GRANT SELECT, INSERT, UPDATE, DELETE ON TABLE public.franchises TO authenticated;

REVOKE ALL PRIVILEGES ON TABLE public.public_franchises FROM PUBLIC;
GRANT SELECT ON TABLE public.public_franchises TO anon, authenticated;

COMMIT;
