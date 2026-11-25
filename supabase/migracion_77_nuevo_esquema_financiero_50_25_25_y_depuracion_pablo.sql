-- ==============================================================================
-- MIGRACIÓN 77: NUEVO ESQUEMA FINANCIERO OFICIAL (50% GREGORY / 25% CAJA / 25% RESERVA)
-- Y DEPURACIÓN HISTÓRICA DE COMISIONES DE PABLO
-- Fecha: 2026-11-25
-- Autor: Antigravity & Gregory Izquierdo
-- Descripción:
--   1. Elimina a Pablo de la comisión fija por cada venta realizada.
--      Pablo opera como Revendedor Oficial (monetiza por su margen de revendedor)
--      y recibe la cartera de nuevos clientes registrados en la tienda online.
--   2. Salda y elimina todo el registro histórico de comisiones acumuladas de Pablo
--      en partner_commissions hasta el 25/11/2026.
--   3. Fija reparto_bs_pablo = 0.00 en todos los productos.
--   4. Reestructura la función registrar_comision_orden(p_order_id) para aplicar
--      el nuevo reparto financiero del 100% de la Ganancia Bruta:
--        - 50% Ganancia Personal / Retiro de Gregory Izquierdo (Dueño)
--        - 25% Caja Operativa del Negocio
--        - 25% Fondo de Reserva Estratégica y Garantías
--        - 0% Comisiones por venta a revendedores (su ganancia es el precio revendedor)
-- ==============================================================================

-- 1. Fajar a 0.00 cualquier reparto de comisión a revendedores en catálogo de productos
UPDATE public.products
SET reparto_bs_pablo = 0.00;

-- 2. Eliminar todo el histórico de comisiones viejas acumuladas de Pablo hasta hoy 25/11/2026
DELETE FROM public.partner_commissions
WHERE created_at <= '2026-11-25 23:59:59+00'::timestamptz;

-- 3. Actualizar la función maestra de reparto registrar_comision_orden()
CREATE OR REPLACE FUNCTION public.registrar_comision_orden(p_order_id uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public, extensions
AS $$
DECLARE
  v_ord record;
  v_prod record;
  v_pm record;
  v_rate numeric;
  v_gregory_id uuid;
  v_cobrado numeric := 0.00;
  v_costo numeric := 0.00;
  v_ganancia_bruta numeric := 0.00;
  v_gan_gregory numeric := 0.00;
  v_caja_negocio numeric := 0.00;
  v_reserva_estrategica numeric := 0.00;
  v_gan_negocio_total numeric := 0.00;
  v_tipo_venta text := 'venta_online';
  v_metodo_tipo text := 'bolivares';
  v_is_binance boolean := false;
BEGIN
  -- Obtener orden
  SELECT * INTO v_ord FROM public.orders WHERE id = p_order_id;
  IF NOT FOUND OR v_ord.estado NOT IN ('entregado', 'pagado') THEN
    RETURN;
  END IF;

  -- Obtener producto
  SELECT * INTO v_prod FROM public.products WHERE id = v_ord.product_id;

  -- Tasa de cambio vigente
  SELECT bs_por_usd INTO v_rate FROM public.exchange_rates ORDER BY fecha DESC LIMIT 1;
  v_rate := COALESCE(v_ord.tasa_bs, v_rate, 919.8220);

  -- Detectar método de pago (Binance vs Bolívares)
  IF v_ord.metodo_id IS NOT NULL THEN
    SELECT * INTO v_pm FROM public.payment_methods WHERE id = v_ord.metodo_id;
    IF v_pm.tipo = 'binance' OR lower(coalesce(v_pm.nombre, '')) LIKE '%binance%' THEN
      v_is_binance := true;
    END IF;
  END IF;

  IF NOT v_is_binance THEN
    IF lower(coalesce(v_ord.referencia, '')) LIKE '%binance%' OR lower(coalesce(v_ord.referencia, '')) LIKE '%usdt%' THEN
      v_is_binance := true;
    END IF;
  END IF;

  -- Calcular Cobro y Costo
  IF v_is_binance THEN
    v_tipo_venta := 'binance_usdt';
    v_metodo_tipo := 'binance';
    v_cobrado := COALESCE(v_ord.total_usd, v_prod.precio_binance_usd, v_prod.precio_usd, 0.00);
    v_costo   := COALESCE(v_prod.costo_usdt, 0.00);
  ELSE
    v_tipo_venta := 'tienda_bs';
    v_metodo_tipo := 'bolivares';
    v_cobrado := COALESCE(v_ord.total_usd, v_prod.precio_usd, 0.00);
    v_costo   := COALESCE(v_prod.costo_bs, v_prod.costo_usdt, 0.00);
  END IF;

  -- GANANCIA BRUTA DEL NEGOCIO = Cobrado - Costo Base Proveedor
  v_ganancia_bruta := GREATEST(0.00, ROUND(v_cobrado - v_costo, 2));

  -- ESQUEMA 50% GREGORY (DUEÑO) / 25% CAJA OPERATIVA / 25% RESERVA ESTRATÉGICA
  v_gan_gregory         := ROUND(v_ganancia_bruta * 0.50, 2);
  v_caja_negocio        := ROUND(v_ganancia_bruta * 0.25, 2);
  v_reserva_estrategica := ROUND(v_ganancia_bruta - v_gan_gregory - v_caja_negocio, 2); -- Ajuste exacto al centavo
  v_gan_negocio_total   := ROUND(v_caja_negocio + v_reserva_estrategica, 2);

  -- Registrar en partner_commissions (registro financiero de la orden)
  INSERT INTO public.partner_commissions (
    order_id,
    customer_id,
    vendedor_id,
    product_id,
    servicio_nombre,
    tipo_venta,
    metodo_origen,
    monto_cobrado_usd,
    costo_proveedor_usd,
    ganancia_vendedor_usd,
    ganancia_gregory_usd,
    ganancia_negocio_usd,
    reserva_estrategica_usd,
    caja_negocio_usd,
    tasa_bs,
    ganancia_vendedor_bs,
    ganancia_gregory_bs,
    ganancia_negocio_bs,
    reserva_estrategica_bs,
    caja_negocio_bs,
    estado
  )
  VALUES (
    v_ord.id,
    v_ord.customer_id,
    NULL, -- No genera deuda de comisión por venta a intermediarios
    v_ord.product_id,
    COALESCE(v_prod.nombre, 'Servicio Digital'),
    v_tipo_venta,
    v_metodo_tipo,
    v_cobrado,
    v_costo,
    0.00, -- ganancia_vendedor_usd = 0.00
    v_gan_gregory,
    v_gan_negocio_total,
    v_reserva_estrategica,
    v_caja_negocio,
    v_rate,
    0.00, -- ganancia_vendedor_bs = 0.00
    ROUND(v_gan_gregory * v_rate, 2),
    ROUND(v_gan_negocio_total * v_rate, 2),
    ROUND(v_reserva_estrategica * v_rate, 2),
    ROUND(v_caja_negocio * v_rate, 2),
    'pendiente'
  )
  ON CONFLICT (order_id) DO UPDATE SET
    tipo_venta = EXCLUDED.tipo_venta,
    metodo_origen = EXCLUDED.metodo_origen,
    monto_cobrado_usd = EXCLUDED.monto_cobrado_usd,
    costo_proveedor_usd = EXCLUDED.costo_proveedor_usd,
    ganancia_vendedor_usd = 0.00,
    ganancia_gregory_usd = EXCLUDED.ganancia_gregory_usd,
    ganancia_negocio_usd = EXCLUDED.ganancia_negocio_usd,
    reserva_estrategica_usd = EXCLUDED.reserva_estrategica_usd,
    caja_negocio_usd = EXCLUDED.caja_negocio_usd,
    tasa_bs = EXCLUDED.tasa_bs,
    ganancia_vendedor_bs = 0.00,
    ganancia_gregory_bs = EXCLUDED.ganancia_gregory_bs,
    ganancia_negocio_bs = EXCLUDED.ganancia_negocio_bs,
    reserva_estrategica_bs = EXCLUDED.reserva_estrategica_bs,
    caja_negocio_bs = EXCLUDED.caja_negocio_bs;
END;
$$;
