-- ==============================================================================
-- MIGRACIÓN 61: HABILITAR COMPRAS A CRÉDITO PARA REVENDEDORES AUTORIZADOS
-- ==============================================================================
-- Permite a los revendedores con crédito activo (como Pablo González)
-- comprar productos/pantallas desde el catálogo de la tienda a su precio mayorista,
-- financiado al 100% con su Línea de Crédito a 7 días de plazo.
-- ==============================================================================

-- 1. Actualizar política de lectura de installments para soportar reseller_id
DROP POLICY IF EXISTS installments_user_select ON public.installments;
CREATE POLICY installments_user_select ON public.installments
  FOR SELECT TO authenticated
  USING (
    customer_id = (SELECT auth.uid())
    OR reseller_id = (SELECT auth.uid())
    OR is_admin()
  );

-- 2. Función RPC: comprar_producto_credito_revendedor
CREATE OR REPLACE FUNCTION public.comprar_producto_credito_revendedor(
  p_product uuid,
  p_datos_recarga jsonb DEFAULT '{}'::jsonb,
  p_cliente_final text DEFAULT NULL
)
RETURNS jsonb
LANGUAGE plpgsql
SECURITY DEFINER
SET search_path TO 'public', 'extensions'
AS $function$
DECLARE
  v_user_id uuid := auth.uid();
  v_is_res boolean := false;
  v_limite numeric(10,2) := 0;
  v_cred_activo boolean := false;
  v_buyer_name text;
  v_buyer_email text;
  v_buyer_phone text;
  v_used_cred numeric(10,2) := 0;
  pr public.products%rowtype;
  eff_price numeric(10,2) := 0;
  rate numeric(12,4) := 1;
  pf uuid;
  o uuid;
  v_duracion int := 30;
  v_f_vence date;
  v_f_credito date;
  v_ret_correo text;
  v_ret_clave text;
  v_ret_perfil text;
  v_ret_pin text;
  v_nom_final text;
BEGIN
  IF v_user_id IS NULL THEN
    RAISE EXCEPTION 'Debes iniciar sesión para realizar compras a crédito.';
  END IF;

  -- Activar bypass app.internal para evitar bloqueos de orders_guard
  PERFORM set_config('app.internal', '1', true);

  -- 1. Verificar datos del revendedor
  SELECT es_revendedor, limite_credito, credito_activo, nombre, email, telefono
    INTO v_is_res, v_limite, v_cred_activo, v_buyer_name, v_buyer_email, v_buyer_phone
  FROM public.customers WHERE id = v_user_id;

  IF NOT coalesce(v_is_res, false) THEN
    RAISE EXCEPTION 'Solo los revendedores oficiales autorizados pueden comprar a crédito.';
  END IF;

  IF v_cred_activo IS FALSE THEN
    RAISE EXCEPTION 'Tu línea de crédito se encuentra actualmente pausada por la administración.';
  END IF;

  v_limite := coalesce(v_limite, 0);
  IF v_limite <= 0 THEN
    RAISE EXCEPTION 'No tienes cupo de crédito asignado para compras.';
  END IF;

  -- 2. Verificar producto
  SELECT * INTO pr FROM public.products WHERE id = p_product AND activo;
  IF NOT FOUND THEN
    RAISE EXCEPTION 'Producto no disponible o inactivo.';
  END IF;

  IF pr.es_exclusivo_central IS TRUE THEN
    RAISE EXCEPTION 'Este producto es exclusivo de la tienda central.';
  END IF;

  -- 3. Calcular precio mayorista del revendedor
  IF pr.precio_revendedor_usd IS NOT NULL AND pr.precio_revendedor_usd > 0 THEN
    eff_price := pr.precio_revendedor_usd;
  ELSE
    eff_price := coalesce(pr.precio_usd, 0);
  END IF;

  IF eff_price <= 0 THEN
    RAISE EXCEPTION 'Precio no válido para este producto.';
  END IF;

  -- 4. Verificar cupo de crédito disponible
  SELECT coalesce(sum(monto_usd), 0) INTO v_used_cred
  FROM public.installments
  WHERE (reseller_id = v_user_id OR (customer_id = v_user_id AND reseller_id IS NULL))
    AND estado IN ('pendiente', 'en_revision', 'vencida');

  IF (v_used_cred + eff_price) > v_limite THEN
    RAISE EXCEPTION 'Límite de crédito superado. Tu límite es $% USD, ya utilizaste $% USD y esta compra requiere $% USD. Disponible: $% USD.',
      v_limite, v_used_cred, eff_price, greatest(0, v_limite - v_used_cred);
  END IF;

  -- 5. Duración y Fechas
  v_duracion := coalesce(pr.duracion_dias, 30);
  v_f_vence := (current_date + v_duracion)::date;
  v_f_credito := (current_date + interval '7 days')::date;
  v_nom_final := coalesce(nullif(trim(p_cliente_final), ''), nullif(trim(v_buyer_name), ''), 'Revendedor');

  -- 6. Asignar perfil de inventario si no es servicio bajo pedido o recarga
  IF pr.tipo NOT IN ('servicio', 'gaming', 'recarga_telefonica') THEN
    SELECT pi.id INTO pf
    FROM public.profiles_inventory pi
    JOIN public.mother_accounts m ON m.id = pi.mother_id
    WHERE pi.product_id = p_product
      AND pi.estado = 'disponible'
      AND coalesce(m.activa, true) IS TRUE
      AND (m.vence IS NULL OR m.vence >= current_date)
    ORDER BY pi.id LIMIT 1 FOR UPDATE SKIP LOCKED;

    IF pf IS NULL THEN
      RAISE EXCEPTION 'Agotado: No hay inventario disponible en este momento con cuenta madre activa.';
    END IF;

    -- Asignar y marcar vendido el perfil
    UPDATE public.profiles_inventory SET
      estado = 'vendido',
      inicia = current_date,
      vence = v_f_vence,
      assigned_customer_id = v_user_id,
      cliente_final = v_nom_final,
      cliente_telefono = coalesce(v_buyer_phone, ''),
      vendedor_id = v_user_id,
      vendedor = coalesce(v_buyer_name, 'Revendedor'),
      no_renueva = false,
      no_renueva_reportado_at = null,
      no_renueva_motivo = null
    WHERE id = pf;
  END IF;

  -- 7. Tasa de cambio BCV
  SELECT bs_por_usd INTO rate FROM public.exchange_rates ORDER BY fecha DESC LIMIT 1;
  rate := coalesce(rate, 1);

  -- 8. Crear la Orden
  INSERT INTO public.orders (
    customer_id, vendedor_id, profile_id, product_id,
    total_usd, tasa_bs, total_bs, estado,
    referencia, inicia, vence, proximo_pago, pagado_at,
    datos_recarga, vendedor_nombre
  ) VALUES (
    v_user_id,
    v_user_id,
    pf,
    p_product,
    eff_price,
    rate,
    round(eff_price * rate, 2),
    CASE WHEN pr.tipo IN ('servicio', 'gaming', 'recarga_telefonica') THEN 'pendiente' ELSE 'entregado' END,
    '[CRÉDITO REVENDEDOR] ' || v_nom_final || ' - ' || pr.nombre || ' ($' || eff_price || ' USD a 7d)',
    current_date,
    v_f_vence,
    v_f_vence,
    now(),
    coalesce(p_datos_recarga, '{}'::jsonb),
    coalesce(v_buyer_name, 'Revendedor')
  ) RETURNING id INTO o;

  -- 9. Marcar órdenes previas del mismo perfil como vencidas
  IF pf IS NOT NULL THEN
    UPDATE public.orders
    SET estado = 'vencido', no_renueva = false
    WHERE profile_id = pf
      AND id <> o
      AND estado IN ('entregado', 'pagado');
  END IF;

  -- 10. Factura emitida
  INSERT INTO public.invoices (order_id, customer_id, total_usd, total_bs, tasa_bs, estado)
  VALUES (o, v_user_id, eff_price, round(eff_price * rate, 2), rate, 'emitida')
  ON CONFLICT (order_id) DO NOTHING;

  -- 11. Generar cuota a crédito en installments (7 días de plazo)
  INSERT INTO public.installments (
    order_id, customer_id, reseller_id, numero_cuota, total_cuotas,
    monto_usd, monto_bs, tasa_bs, fecha_vencimiento, estado, referencia
  ) VALUES (
    o,
    v_user_id,
    v_user_id,
    1, 1,
    eff_price,
    round(eff_price * rate, 2),
    rate,
    v_f_credito,
    'pendiente',
    '[CRÉDITO REVENDEDOR] ' || pr.nombre || ' - ' || v_nom_final || ' ($' || eff_price || ' USD)'
  );

  -- 12. Obtener datos de acceso para retorno inmediato
  IF pf IS NOT NULL THEN
    SELECT m.correo,
           CASE WHEN m.clave LIKE 'enc:%' THEN dec_text(m.clave) ELSE m.clave END,
           pi.nombre_perfil,
           CASE WHEN pi.pin LIKE 'enc:%' THEN dec_text(pi.pin) ELSE pi.pin END
      INTO v_ret_correo, v_ret_clave, v_ret_perfil, v_ret_pin
    FROM public.profiles_inventory pi
    JOIN public.mother_accounts m ON m.id = pi.mother_id
    WHERE pi.id = pf;
  END IF;

  RETURN jsonb_build_object(
    'success', true,
    'order_id', o,
    'profile_id', pf,
    'servicio', pr.nombre,
    'correo', v_ret_correo,
    'clave', v_ret_clave,
    'perfil', v_ret_perfil,
    'pin', v_ret_pin,
    'vence', v_f_vence,
    'total_usd', eff_price,
    'fecha_vencimiento_credito', v_f_credito,
    'mensaje', '¡Compra a crédito procesada exitosamente! Servicio activado y registrado en tus Cuentas por Pagar (7 días).'
  );
END;
$function$;

REVOKE EXECUTE ON FUNCTION public.comprar_producto_credito_revendedor(uuid, jsonb, text) FROM public, anon;
GRANT EXECUTE ON FUNCTION public.comprar_producto_credito_revendedor(uuid, jsonb, text) TO authenticated;
