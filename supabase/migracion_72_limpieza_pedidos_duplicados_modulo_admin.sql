-- ==============================================================================
-- MIGRACIÓN 72: Limpieza de Pedidos Duplicados Huérfanos en Módulo de Pedidos Admin
-- Fecha: 19 de Noviembre de 2026
-- Descripción:
--   Elimina los registros huérfanos/duplicados en estado 'pendiente' y sin cliente
--   generados accidentalmente durante la sincronización inicial de compras externas,
--   así como sus facturas y comisiones asociadas.
--   Mantiene intactas las órdenes oficiales y entregadas vinculadas a Jesús Pereira
--   (con atención por Pablo González).
-- ==============================================================================

DO $$
DECLARE
  v_dup_orders uuid[] := ARRAY[
    'a02c50da-139d-4584-999b-808931feef8f'::uuid, -- Duplicado huérfano DramaBox APK
    'af5632d7-7385-4894-9d5a-e5add6aa0a4b'::uuid, -- Duplicado huérfano ReelShort APK
    '405b0148-d2ed-4e8b-a3f8-744908b54518'::uuid  -- Orden huérfana descartada combo
  ];
BEGIN
  SET LOCAL app.internal = '1';

  -- 1. Eliminar comisiones de socios asociadas a pedidos duplicados
  DELETE FROM public.partner_commissions 
  WHERE order_id = ANY(v_dup_orders);

  -- 2. Eliminar facturas asociadas a pedidos duplicados
  DELETE FROM public.invoices 
  WHERE order_id = ANY(v_dup_orders);

  -- 3. Eliminar los pedidos huérfanos/duplicados
  DELETE FROM public.orders 
  WHERE id = ANY(v_dup_orders);

  RAISE NOTICE 'Limpieza de módulo de pedidos completada exitosamente.';
END $$;
