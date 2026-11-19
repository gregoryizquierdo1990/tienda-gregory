-- ==============================================================================
-- MIGRACIÓN 68: NUEVAS APKS EN CATÁLOGO Y POOL COMPARTIDO FLUJOTV MULTIDURACIÓN
-- ==============================================================================

BEGIN;

-- ------------------------------------------------------------------------------
-- 1. INCORPORACIÓN DE 9 NUEVAS APKS AL CATÁLOGO
-- Costo: $0.95 USDT | PVP: $3.00 USD | Revendedor: $2.00 USD | Binance: $1.20 USD
-- Categoría: Música & Productividad (e23806c0-6237-4dfc-bf16-99a7e8e66b23)
-- ------------------------------------------------------------------------------
INSERT INTO public.products (
  id, category_id, categoria, nombre, tipo, precio_usd, precio_revendedor_usd, precio_binance_usd,
  costo_usdt, costo_bs, duracion_dias, garantia_dias, orden, activo, badge, descripcion, permite_cuotas, es_exclusivo_central
)
VALUES
  (
    'a1b2c3d4-0001-4000-8000-000000000001',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'CINEFLIX PRO APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 27, true, 'POPULAR',
    'Acceso CineFlix Pro APK con películas, series y estrenos en alta definición. Compatible con teléfonos Android y Smart TVs / TV Box.',
    false, false
  ),
  (
    'a1b2c3d4-0002-4000-8000-000000000002',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'DIGITALVISION APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 28, true, 'NUEVO',
    'Acceso DigitalVision APK con canales en vivo, series y películas. Compatible con teléfonos Android y Smart TVs / TV Box.',
    false, false
  ),
  (
    'a1b2c3d4-0003-4000-8000-000000000003',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'MOVIEBOX APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 29, true, 'OFERTA',
    'Acceso MovieBox APK con catálogo ilimitado de películas y series en español. Compatible con teléfonos Android y Smart TVs / TV Box.',
    false, false
  ),
  (
    'a1b2c3d4-0004-4000-8000-000000000004',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'SUPTV APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 30, true, 'TOP',
    'Acceso SupTv APK con canales de entretenimiento y contenido prémium. Compatible con teléfonos Android y Smart TVs / TV Box.',
    false, false
  ),
  (
    'a1b2c3d4-0005-4000-8000-000000000005',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'XUPERTV APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 31, true, 'POPULAR',
    'Acceso XuperTV APK con canales en vivo, películas y series. Compatible tanto para teléfonos Android como para Smart TVs / TV Box / Firestick.',
    false, false
  ),
  (
    'a1b2c3d4-0006-4000-8000-000000000006',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'SUPERTV ARGENTINA APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 32, true, 'NUEVO',
    'Acceso SuperTV Argentina APK con canales en vivo, deportes y entretenimiento. Compatible con teléfonos Android y Smart TVs / TV Box.',
    false, false
  ),
  (
    'a1b2c3d4-0007-4000-8000-000000000007',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'DUOLINGO SUPER APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 33, true, 'POPULAR',
    'Acceso Duolingo Super / Plus APK con vidas ilimitadas, lecciones sin anuncios y práctica personalizada para Android.',
    false, false
  ),
  (
    'a1b2c3d4-0008-4000-8000-000000000008',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'GROK AI APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 34, true, 'NUEVO',
    'Acceso Grok AI APK con funciones avanzadas de inteligencia artificial, análisis y respuestas en tiempo real para Android.',
    false, false
  ),
  (
    'a1b2c3d4-0009-4000-8000-000000000009',
    'e23806c0-6237-4dfc-bf16-99a7e8e66b23',
    'Música & Productividad',
    'PERPLEXITY PRO APK',
    'servicio',
    3.00, 2.00, 1.20,
    0.95, 0.00, 30, 30, 35, true, 'OFERTA',
    'Acceso Perplexity Pro APK con motor de búsqueda y respuestas avanzadas impulsadas por IA para Android.',
    false, false
  )
ON CONFLICT (id) DO UPDATE SET
  nombre = EXCLUDED.nombre,
  descripcion = EXCLUDED.descripcion,
  precio_usd = EXCLUDED.precio_usd,
  precio_revendedor_usd = EXCLUDED.precio_revendedor_usd,
  precio_binance_usd = EXCLUDED.precio_binance_usd,
  costo_usdt = EXCLUDED.costo_usdt,
  badge = EXCLUDED.badge,
  activo = true;

-- ------------------------------------------------------------------------------
-- 2. REGISTRAR EL PRODUCTO FLUJOTV PERFIL 60 DÍAS
-- ------------------------------------------------------------------------------
INSERT INTO public.products (
  id, category_id, categoria, nombre, tipo, precio_usd, precio_revendedor_usd, precio_binance_usd,
  costo_usdt, costo_bs, duracion_dias, garantia_dias, orden, activo, badge, descripcion, permite_cuotas, es_exclusivo_central
)
VALUES (
  'e7a9fcd1-9771-4bec-85ba-b139185de560',
  'e23806c0-6237-4dfc-bf16-99a7e8e66b20',
  'Perfiles & Pantallas',
  'FLUJOTV PERFIL 60 DIAS',
  'pantalla',
  8.50, 6.20, 5.15,
  2.00, 2.40, 60, 60, 4, true, '60 DÍAS',
  'Perfil Oficial Flujo TV durante 60 días continuos de entretenimiento en alta definición.',
  false, false
)
ON CONFLICT (id) DO UPDATE SET
  nombre = EXCLUDED.nombre,
  precio_usd = EXCLUDED.precio_usd,
  precio_revendedor_usd = EXCLUDED.precio_revendedor_usd,
  precio_binance_usd = EXCLUDED.precio_binance_usd,
  duracion_dias = EXCLUDED.duracion_dias,
  activo = true;

-- ------------------------------------------------------------------------------
-- 3. ACTUALIZAR FUNCIÓN stock(): POOL COMPARTIDO PARA PERFILES FLUJOTV
-- Todos los productos de perfiles FlujoTV (30, 60, 90, 180, 365 días)
-- reflejan la totalidad de perfiles disponibles en las cuentas madre de FlujoTV.
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.stock()
RETURNS TABLE(product_id uuid, disponibles bigint)
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  v_flujo_disp bigint := 0;
BEGIN
  PERFORM release_expired();

  -- Calcular total de perfiles disponibles en cuentas madre de FlujoTV
  SELECT COUNT(pi.id) INTO v_flujo_disp
  FROM public.profiles_inventory pi
  JOIN public.mother_accounts m ON m.id = pi.mother_id
  WHERE pi.estado = 'disponible'
    AND COALESCE(m.activa, true) IS TRUE
    AND (m.vence IS NULL OR m.vence >= current_date)
    AND (
      UPPER(m.plataforma) LIKE '%FLUJO%'
      OR EXISTS (
        SELECT 1 FROM public.products p_sub
        WHERE p_sub.id = pi.product_id AND UPPER(p_sub.nombre) LIKE '%FLUJO%'
      )
    );

  RETURN QUERY
  -- 1. Perfiles normales (no FlujoTV)
  SELECT pi.product_id, COUNT(*)
  FROM public.profiles_inventory pi
  JOIN public.mother_accounts m ON m.id = pi.mother_id
  JOIN public.products pr ON pr.id = pi.product_id
  WHERE pi.estado = 'disponible'
    AND pi.product_id IS NOT NULL
    AND COALESCE(m.activa, true) IS TRUE
    AND (m.vence IS NULL OR m.vence >= current_date)
    AND NOT (UPPER(pr.nombre) LIKE '%FLUJO%' AND pr.tipo = 'pantalla')
    AND NOT (UPPER(m.plataforma) LIKE '%FLUJO%')
  GROUP BY pi.product_id

  UNION ALL

  -- 2. Asignar el stock compartido de FlujoTV a cada uno de sus productos de perfil activos
  SELECT pr.id AS product_id, v_flujo_disp AS disponibles
  FROM public.products pr
  WHERE pr.activo IS TRUE
    AND pr.tipo = 'pantalla'
    AND UPPER(pr.nombre) LIKE '%FLUJO%';
END;
$$;

GRANT EXECUTE ON FUNCTION public.stock() TO anon, authenticated, service_role;

-- ------------------------------------------------------------------------------
-- 4. ACTUALIZAR create_order: RESERVA COMPARTIDA DE PERFIL FLUJOTV
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public.create_order(
  p_product uuid,
  p_metodo uuid DEFAULT NULL,
  p_ref text DEFAULT NULL,
  p_zeny numeric DEFAULT 0,
  p_datos_recarga jsonb DEFAULT '{}'::jsonb,
  p_es_cuotas boolean DEFAULT false
) RETURNS uuid
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  pr products;
  pf uuid;
  o uuid;
  rate numeric;
  bal numeric;
  holds numeric;
  z numeric := coalesce(p_zeny, 0);
  pm payment_methods;
  eff_price numeric;
  is_res boolean := false;
  has_active_card boolean := false;
  v_limite numeric := 30.00;
  v_credito_usado numeric := 0;
  v_cuota_1 numeric;
  v_cuota_2 numeric;
  v_order_total numeric;
BEGIN
  IF auth.uid() IS NULL THEN RAISE EXCEPTION 'Inicia sesion primero'; END IF;
  PERFORM release_expired();

  SELECT * INTO pr FROM products WHERE id = p_product AND activo;
  IF NOT FOUND THEN RAISE EXCEPTION 'Producto no disponible o inactivo'; END IF;

  SELECT coalesce(es_revendedor, false), coalesce(limite_credito, 30.00)
    INTO is_res, v_limite
  FROM customers WHERE id = auth.uid();

  IF p_metodo IS NOT NULL THEN
    SELECT * INTO pm FROM payment_methods WHERE id = p_metodo;
  END IF;

  -- 1. Determinar precio base (Binance, Revendedor o Minorista)
  IF (pm.tipo = 'binance' OR lower(coalesce(pm.nombre,'')) LIKE '%binance%') AND pr.precio_binance_usd IS NOT NULL AND pr.precio_binance_usd > 0 THEN
    eff_price := pr.precio_binance_usd;
  ELSIF NOT pr.es_exclusivo_central AND is_res AND pr.precio_revendedor_usd IS NOT NULL AND pr.precio_revendedor_usd > 0 THEN
    eff_price := pr.precio_revendedor_usd;
  ELSE
    eff_price := pr.precio_usd;
  END IF;

  -- 2. Descuento del 5% de Tarjeta Zeny si el cliente la tiene activa
  SELECT EXISTS (
    SELECT 1 FROM zeny_cards
    WHERE customer_id = auth.uid() AND estado = 'activa'
  ) INTO has_active_card;

  IF has_active_card THEN
    eff_price := round(eff_price * 0.95, 2);
  END IF;

  -- 3. Lógica de Financiamiento en Cuotas (BNPL)
  IF p_es_cuotas THEN
    IF NOT pr.permite_cuotas THEN
      RAISE EXCEPTION 'Este servicio no permite financiamiento en cuotas';
    END IF;

    IF EXISTS (
      SELECT 1 FROM installments
      WHERE customer_id = auth.uid()
        AND (estado = 'vencida' OR (estado = 'pendiente' AND fecha_vencimiento < current_date))
    ) THEN
      RAISE EXCEPTION 'Tienes cuotas vencidas pendientes. Debes ponerte al día para solicitar un nuevo financiamiento.';
    END IF;

    SELECT coalesce(sum(monto_usd), 0) INTO v_credito_usado
    FROM installments
    WHERE customer_id = auth.uid() AND estado IN ('pendiente', 'en_revision');

    v_cuota_1 := round(eff_price * 0.50, 2);
    v_cuota_2 := eff_price - v_cuota_1;

    IF (v_credito_usado + v_cuota_2) > v_limite THEN
      RAISE EXCEPTION 'El monto a financiar ($%) excede tu límite de crédito disponible ($%)',
        v_cuota_2, greatest(0, v_limite - v_credito_usado);
    END IF;

    v_order_total := v_cuota_1;
  ELSE
    v_order_total := eff_price;
  END IF;

  -- 4. Validar saldo Zeny aplicado
  IF z < 0 OR z > v_order_total THEN RAISE EXCEPTION 'Monto Zeny invalido'; END IF;
  IF z < v_order_total AND p_metodo IS NULL THEN RAISE EXCEPTION 'Elige un metodo de pago para el resto'; END IF;

  IF z > 0 THEN
    SELECT zeny_balance INTO bal FROM customers WHERE id = auth.uid() FOR UPDATE;
    SELECT coalesce(sum(-monto), 0) INTO holds FROM zeny_ledger WHERE customer_id = auth.uid() AND tipo = 'compra' AND estado = 'pendiente';
    IF z > coalesce(bal,0) - holds THEN RAISE EXCEPTION 'Saldo Zeny insuficiente'; END IF;
  END IF;

  -- 5. Asignar y reservar perfil de inventario
  IF pr.tipo NOT IN ('servicio', 'gaming', 'recarga_telefonica') THEN
    -- CASO FLUJOTV: Se toma de cualquier cuenta madre FlujoTV activa con perfiles libres
    IF UPPER(pr.nombre) LIKE '%FLUJO%' AND pr.tipo = 'pantalla' THEN
      SELECT pi.id INTO pf
      FROM profiles_inventory pi
      JOIN mother_accounts m ON m.id = pi.mother_id
      WHERE pi.estado = 'disponible'
        AND COALESCE(m.activa, true) IS TRUE
        AND (m.vence IS NULL OR m.vence >= current_date)
        AND (
          UPPER(m.plataforma) LIKE '%FLUJO%'
          OR EXISTS (
            SELECT 1 FROM products p_sub WHERE p_sub.id = pi.product_id AND UPPER(p_sub.nombre) LIKE '%FLUJO%'
          )
        )
      ORDER BY pi.id LIMIT 1 FOR UPDATE SKIP LOCKED;
    ELSE
      SELECT id INTO pf
      FROM profiles_inventory
      WHERE product_id = p_product AND estado = 'disponible'
      ORDER BY id LIMIT 1 FOR UPDATE SKIP LOCKED;
    END IF;

    IF pf IS NULL THEN RAISE EXCEPTION 'Agotado'; END IF;
    UPDATE profiles_inventory SET estado = 'reservado' WHERE id = pf;
  END IF;

  SELECT bs_por_usd INTO rate FROM exchange_rates ORDER BY fecha DESC LIMIT 1;
  PERFORM set_config('app.internal','1',true);

  -- 6. Insertar el Pedido
  INSERT INTO orders(
    customer_id, product_id, profile_id, total_usd, tasa_bs, total_bs, metodo_id, referencia, estado, zeny_aplicado, datos_recarga
  )
  VALUES (
    auth.uid(), p_product, pf, v_order_total, rate, v_order_total * coalesce(rate, 0), p_metodo, left(coalesce(p_ref,''), 120), 'pendiente', z, coalesce(p_datos_recarga, '{}'::jsonb)
  )
  RETURNING id INTO o;

  -- 7. Retención Zeny si aplica
  IF z > 0 THEN
    INSERT INTO zeny_ledger(customer_id, tipo, monto, referencia, estado, order_id)
    VALUES (auth.uid(), 'compra', -z, 'Retencion pedido ' || left(o::text, 8), 'pendiente', o);
  END IF;

  -- 8. Si es financiado, generar cuotas
  IF p_es_cuotas THEN
    INSERT INTO installments(
      order_id, customer_id, numero_cuota, total_cuotas, monto_usd, tasa_bs, monto_bs, fecha_vencimiento, estado, metodo_id, referencia
    ) VALUES (
      o, auth.uid(), 1, 2, v_cuota_1, rate, v_cuota_1 * coalesce(rate, 0), current_date,
      case when z >= v_cuota_1 then 'pagada' else 'en_revision' end,
      p_metodo, left(coalesce(p_ref,''), 120)
    );

    INSERT INTO installments(
      order_id, customer_id, numero_cuota, total_cuotas, monto_usd, tasa_bs, monto_bs, fecha_vencimiento, estado
    ) VALUES (
      o, auth.uid(), 2, 2, v_cuota_2, rate, v_cuota_2 * coalesce(rate, 0), (current_date + interval '15 days')::date, 'pendiente'
    );
  END IF;

  RETURN o;
END;
$$;

-- ------------------------------------------------------------------------------
-- 5. ACTUALIZAR _deliver: DESPACHO COMPARTIDO FLUJOTV CON FECHA DE CORTE DINÁMICA
-- ------------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION public._deliver(p_order uuid)
RETURNS void
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path = public
AS $$
DECLARE
  o public.orders;
  pr public.products;
  pf uuid;
  st text;
  v_cur_vence date;
  v_new_vence date;
  v_duracion int := 30;
  v_is_renewal boolean := false;
  v_reseller_name text;
  v_buyer_name text;
BEGIN
  -- 1. Bloquear y validar orden
  SELECT * INTO o FROM public.orders WHERE id = p_order FOR UPDATE;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Pedido no encontrado.';
  END IF;

  IF o.estado NOT IN ('pendiente', 'pagado', 'vencido') THEN
    RAISE EXCEPTION 'Estado de pedido inválido para entrega: %', o.estado;
  END IF;

  -- 2. Obtener producto y duración
  SELECT * INTO pr FROM public.products WHERE id = o.product_id;
  v_duracion := coalesce(pr.duracion_dias, 30);

  pf := o.profile_id;

  -- Si el pedido ya trae un perfil asignado o el producto es de tipo pantalla
  IF pf IS NOT NULL OR pr.tipo NOT IN ('servicio', 'gaming', 'recarga_telefonica') THEN

    -- CASO A: Perfil ya reservado o renovación
    IF pf IS NOT NULL THEN
      SELECT estado, vence INTO st, v_cur_vence
      FROM public.profiles_inventory
      WHERE id = pf FOR UPDATE;

      IF st IS NOT NULL THEN
        IF st = 'vendido' THEN
          v_is_renewal := true;
          IF v_cur_vence IS NOT NULL AND v_cur_vence >= current_date THEN
            v_new_vence := v_cur_vence + v_duracion;
          ELSE
            v_new_vence := current_date + v_duracion;
          END IF;
        ELSE
          v_is_renewal := false;
          v_new_vence := current_date + v_duracion;
        END IF;

        IF o.vendedor_id IS NOT NULL THEN
          SELECT nombre INTO v_reseller_name FROM public.customers WHERE id = o.vendedor_id;
        END IF;

        UPDATE public.profiles_inventory
        SET estado = 'vendido',
            inicia = CASE WHEN v_is_renewal THEN coalesce(inicia, current_date) ELSE current_date END,
            vence = v_new_vence,
            assigned_customer_id = coalesce(assigned_customer_id, o.customer_id),
            vendedor_id = coalesce(o.vendedor_id, vendedor_id),
            vendedor = coalesce(o.vendedor_nombre, v_reseller_name, vendedor),
            no_renueva = false,
            no_renueva_reportado_at = null,
            no_renueva_motivo = null
        WHERE id = pf;

        UPDATE public.orders
        SET estado = 'vencido',
            no_renueva = false
        WHERE profile_id = pf
          AND id <> p_order
          AND estado IN ('entregado', 'pagado');
      ELSE
        pf := null;
      END IF;
    END IF;

    -- CASO B: Compra nueva sin perfil pre-asignado
    IF pf IS NULL AND pr.tipo NOT IN ('servicio', 'gaming', 'recarga_telefonica') THEN
      -- B1: Buscar stock franquicia si aplica
      IF o.franchise_id IS NOT NULL THEN
        SELECT pi.id INTO pf
        FROM public.profiles_inventory pi
        JOIN public.mother_accounts m ON m.id = pi.mother_id
        WHERE pi.product_id = o.product_id
          AND pi.estado = 'disponible'
          AND pi.franchise_id = o.franchise_id
          AND COALESCE(m.activa, true) IS TRUE
          AND (m.vence IS NULL OR m.vence >= current_date)
        ORDER BY pi.id LIMIT 1 FOR UPDATE SKIP LOCKED;
      END IF;

      -- B2: Buscar stock central disponible (con soporte especial FlujoTV)
      IF pf IS NULL THEN
        IF UPPER(pr.nombre) LIKE '%FLUJO%' AND pr.tipo = 'pantalla' THEN
          SELECT pi.id INTO pf
          FROM public.profiles_inventory pi
          JOIN public.mother_accounts m ON m.id = pi.mother_id
          WHERE pi.estado = 'disponible'
            AND (pi.franchise_id IS NULL OR o.franchise_id IS NULL)
            AND COALESCE(m.activa, true) IS TRUE
            AND (m.vence IS NULL OR m.vence >= current_date)
            AND (
              UPPER(m.plataforma) LIKE '%FLUJO%'
              OR EXISTS (
                SELECT 1 FROM products p_sub WHERE p_sub.id = pi.product_id AND UPPER(p_sub.nombre) LIKE '%FLUJO%'
              )
            )
          ORDER BY pi.id LIMIT 1 FOR UPDATE SKIP LOCKED;
        ELSE
          SELECT pi.id INTO pf
          FROM public.profiles_inventory pi
          JOIN public.mother_accounts m ON m.id = pi.mother_id
          WHERE pi.product_id = o.product_id
            AND pi.estado = 'disponible'
            AND (pi.franchise_id IS NULL OR o.franchise_id IS NULL)
            AND COALESCE(m.activa, true) IS TRUE
            AND (m.vence IS NULL OR m.vence >= current_date)
          ORDER BY pi.id LIMIT 1 FOR UPDATE SKIP LOCKED;
        END IF;
      END IF;

      IF pf IS NULL THEN
        RAISE EXCEPTION 'Sin stock disponible para % (con cuenta madre activa)', coalesce(pr.nombre, 'Servicio');
      END IF;

      v_new_vence := current_date + v_duracion;

      IF o.vendedor_id IS NOT NULL THEN
        SELECT nombre INTO v_reseller_name FROM public.customers WHERE id = o.vendedor_id;
      END IF;

      UPDATE public.profiles_inventory
      SET estado = 'vendido',
          inicia = current_date,
          vence = v_new_vence,
          assigned_customer_id = coalesce(assigned_customer_id, o.customer_id),
          vendedor_id = coalesce(o.vendedor_id, vendedor_id),
          vendedor = coalesce(o.vendedor_nombre, v_reseller_name, vendedor),
          no_renueva = false,
          no_renueva_reportado_at = null,
          no_renueva_motivo = null
      WHERE id = pf;
    END IF;

  ELSE
    v_new_vence := current_date + v_duracion;
  END IF;

  -- 3. Actualizar la orden a entregado con fechas sincronizadas
  UPDATE public.orders
  SET estado = 'entregado',
      estado_recarga = 'recargado',
      profile_id = pf,
      inicia = coalesce(inicia, current_date),
      vence = coalesce(v_new_vence, vence, current_date + v_duracion),
      proximo_pago = coalesce(v_new_vence, proximo_pago, current_date + v_duracion),
      pagado_at = coalesce(pagado_at, now())
  WHERE id = p_order;

  -- 4. Conciliar saldo Zeny retenido en compra
  UPDATE public.zeny_ledger
  SET estado = 'aprobado'
  WHERE order_id = p_order AND tipo = 'compra' AND estado = 'pendiente';

  -- 5. Si tenía cuota inicial en revisión, conciliarla
  UPDATE public.installments
  SET estado = 'pagada',
      pagada_at = coalesce(pagada_at, now())
  WHERE order_id = p_order AND numero_cuota = 1 AND estado = 'en_revision';

  -- 6. Emitir factura cuadrada
  INSERT INTO public.invoices(order_id, customer_id, total_usd, total_bs, tasa_bs, estado, franchise_id)
  SELECT id, customer_id, total_usd, total_bs, tasa_bs, 'emitida', franchise_id
  FROM public.orders WHERE id = p_order
  ON CONFLICT (order_id) DO NOTHING;

  -- 7. Si fue pagado con Zeny, disparar notificación
  IF coalesce(o.zeny_aplicado, 0) > 0 THEN
    SELECT coalesce(nombre, email, 'Cliente') INTO v_buyer_name FROM public.customers WHERE id = o.customer_id;
    PERFORM notify_admin('order', '⚡ DESPACHO AUTOMÁTICO ZENY: ' || coalesce(pr.nombre, 'Servicio') || ' entregado a ' || coalesce(v_buyer_name, 'Cliente') || ' ($' || o.zeny_aplicado || ' USD). Estado: Entregado');
  END IF;
END;
$$;

COMMIT;
