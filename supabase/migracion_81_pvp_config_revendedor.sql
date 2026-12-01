-- migracion_81: PVP propio del revendedor, persistente entre dispositivos (ya aplicada en producción).
-- No hace falta una tabla: cada usuario ya puede actualizar su propia fila de customers (policy me_cust_upd)
-- y los campos sensibles (zeny_balance, etc.) siguen protegidos por los triggers existentes.
-- Verificado: el usuario guarda en su fila, no puede escribir en la de otro y no puede cambiar su saldo.
ALTER TABLE public.customers ADD COLUMN IF NOT EXISTS pvp_config jsonb NOT NULL DEFAULT '{}'::jsonb;
ALTER TABLE public.customers DROP CONSTRAINT IF EXISTS customers_pvp_config_chk;
ALTER TABLE public.customers ADD CONSTRAINT customers_pvp_config_chk
  CHECK (jsonb_typeof(pvp_config) = 'object' AND pg_column_size(pvp_config) <= 20000);
COMMENT ON COLUMN public.customers.pvp_config IS 'PVP propio del revendedor por producto: {"<product_id>": precio_usd}. Solo afecta al mensaje de Lista Oficial para Clientes.';
