-- ==============================================================================
-- MIGRACIÓN 75: ACTUALIZACIÓN DE TASAS DE CAMBIO (BCV Y USDT) Y RECÁLCULO DE COSTOS
-- Fecha: 2026-11-23 / 2026-11-24
-- Autor: Antigravity & Gregory Izquierdo
-- Descripción:
--   1. Registra las nuevas tasas oficiales:
--      - Tasa BCV: 919.822 Bs/USD
--      - Tasa USDT (Binance / Paralelo): 1150.40 Bs/USDT
--      - Factor de paridad cambiado: 1150.40 / 919.822 = 1.25067676 (25.07% diferencial)
--   2. Actualiza 'exchange_rates' para las fechas 2026-11-23 y 2026-11-24 con 919.822.
--   3. Actualiza 'settings' (clave 'mesa_cambio_config') fijando tasa_usdt_bs = 1150.40.
--   4. Recalcula el costo expresado en dólares equivalentes a tasa BCV en 'products':
--      costo_bs = round((costo_usdt * 1150.40 / 919.822)::numeric, 2)
--      donde costo_usdt > 0.
-- ==============================================================================

-- 1. Actualización de exchange_rates
INSERT INTO public.exchange_rates (fecha, bs_por_usd, fuente)
VALUES 
  ('2026-11-23', 919.8220, 'BCV'),
  ('2026-11-24', 919.8220, 'BCV')
ON CONFLICT (fecha) 
DO UPDATE SET bs_por_usd = EXCLUDED.bs_por_usd, fuente = EXCLUDED.fuente;

-- 2. Actualización de mesa_cambio_config en settings
UPDATE public.settings
SET value = jsonb_set(value, '{tasa_usdt_bs}', '1150.40'::jsonb),
    updated_at = NOW()
WHERE key = 'mesa_cambio_config';

-- 3. Recálculo automático de costos de productos en base a las nuevas tasas
UPDATE public.products
SET costo_bs = round((costo_usdt * 1150.40 / 919.822)::numeric, 2)
WHERE costo_usdt > 0;
