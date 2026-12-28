-- =============================================================================
-- MIGRACIÓN 88: AUTORIZACIÓN MANUAL DE ENTREGAS (ZENY, CRÉDITO Y BINANCE)
-- La conciliación de pago no entrega credenciales. Solo una acción administrativa
-- explícita puede invocar _deliver(). Se conserva la reserva de inventario.
-- =============================================================================
BEGIN;

DO $migration$
DECLARE v_def text; v_old text; v_new text; v_sig text;
BEGIN
  -- Barrera central: incluso si una RPC antigua llama _deliver(), solo un admin
  -- autenticado puede completar la entrega.
  SELECT pg_get_functiondef('public._deliver(uuid)'::regprocedure) INTO v_def;
  v_old := E'BEGIN\n  SELECT * INTO o FROM public.orders WHERE id = p_order FOR UPDATE;';
  v_new := E'BEGIN\n  IF NOT public.is_admin() THEN\n    RAISE EXCEPTION ''Entrega pendiente de autorización manual del administrador.'';\n  END IF;\n  SELECT * INTO o FROM public.orders WHERE id = p_order FOR UPDATE;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Ancla _deliver no coincide'; END IF;
  IF position('pagado_at = coalesce(pagado_at, now())' in v_def)=0 THEN RAISE EXCEPTION 'No se encontró asignación de pagado_at en _deliver'; END IF;
  v_def := replace(v_def,'pagado_at = coalesce(pagado_at, now())','pagado_at = CASE WHEN coalesce(o.referencia, '''') ILIKE ''%CRÉDITO%'' THEN pagado_at ELSE coalesce(pagado_at, now()) END');
  EXECUTE replace(v_def,v_old,v_new);
  REVOKE ALL ON FUNCTION public._deliver(uuid) FROM PUBLIC, anon, authenticated;

  -- Zeny: la compra puede retener saldo y reservar inventario, pero no entregar.
  SELECT pg_get_functiondef('public.create_order(uuid,uuid,text,numeric,jsonb,boolean,uuid)'::regprocedure) INTO v_def;
  v_old := E'  -- ENTREGA AUTOMÁTICA: si paga 100% con Zeny y no es cuotas\n  if not p_es_cuotas and z >= v_order_total and v_order_total > 0 then\n    perform public._deliver(o);\n  end if;\n';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Ancla autoentrega Zeny no coincide'; END IF;
  EXECUTE replace(v_def,v_old,E'  -- La entrega queda pendiente de autorización administrativa.\n');

  -- Crédito de revendedor: reservar perfil y cupo; no activar fechas ni revelar secretos.
  SELECT pg_get_functiondef('public.comprar_producto_credito_revendedor(uuid,jsonb,text)'::regprocedure) INTO v_def;
  IF position('estado = ''vendido'',' in v_def)=0 THEN RAISE EXCEPTION 'No se encontró estado vendido en crédito revendedor'; END IF;
  v_def := replace(v_def,'estado = ''vendido'',','estado = ''reservado'',');
  v_old := E'        inicia = current_date,\n        vence = v_f_vence,\n        assigned_customer_id = v_user_id,\n        cliente_final = v_nom_final,\n        cliente_telefono = coalesce(v_buyer_phone, ''''),\n        vendedor_id = v_user_id,\n        vendedor = coalesce(v_buyer_name, ''Revendedor''),\n';
  v_def := replace(v_def,v_old,'');
  v_old := E'      inicia = current_date,\n      vence = v_f_vence,\n      assigned_customer_id = v_user_id,\n      cliente_final = v_nom_final,\n      cliente_telefono = coalesce(v_buyer_phone, ''''),\n      vendedor_id = v_user_id,\n      vendedor = coalesce(v_buyer_name, ''Revendedor''),\n';
  v_def := replace(v_def,v_old,'');
  v_old := E'  -- 9. Marcar órdenes previas del mismo perfil como vencidas\n  IF pf IS NOT NULL THEN\n    UPDATE public.orders\n    SET estado = ''vencido'', no_renueva = false\n    WHERE profile_id = pf\n      AND id <> o\n      AND estado IN (''entregado'', ''pagado'');\n  END IF;\n';
  v_def := replace(v_def,v_old,'');
  v_old := E'    CASE WHEN pr.tipo IN (''servicio'', ''gaming'', ''recarga_telefonica'') THEN ''pendiente'' ELSE ''entregado'' END,';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró estado de orden crédito'; END IF;
  v_def := replace(v_def,v_old,'    ''pendiente'',');
  v_old := E'    current_date,\n    v_f_vence,\n    v_f_vence,\n    NULL,';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró fechas activación crédito'; END IF;
  v_def := replace(v_def,v_old,E'    NULL,\n    NULL,\n    NULL,\n    NULL,');
  v_old := E'  -- 10. Factura emitida\n  INSERT INTO public.invoices (order_id, customer_id, total_usd, total_bs, tasa_bs, estado)\n  VALUES (o, v_user_id, eff_price, round(eff_price * rate, 2), rate, ''emitida'')\n  ON CONFLICT (order_id) DO NOTHING;\n\n';
  v_def := replace(v_def,v_old,'');
  v_old := E'    ''correo'', v_ret_correo,\n    ''clave'', v_ret_clave,\n    ''perfil'', v_ret_perfil,\n    ''pin'', v_ret_pin,\n    ''vence'', v_f_vence,';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró retorno credenciales crédito'; END IF;
  v_def := replace(v_def,v_old,E'    ''estado'', ''pendiente_autorizacion'',');
  v_def := replace(v_def,'¡Compra a crédito procesada exitosamente! Servicio activado y registrado en tus Cuentas por Pagar (7 días).','Solicitud de crédito recibida. Perfil reservado y pendiente de autorización del administrador.');
  IF position('''clave''' in v_def)>0 OR position('''correo''' in v_def)>0 OR position('''pin''' in v_def)>0 THEN RAISE EXCEPTION 'RPC crédito aún devuelve claves'; END IF;
  IF position('estado = ''vendido''' in v_def)>0 OR position('''entregado''' in v_def)>0 THEN RAISE EXCEPTION 'RPC crédito aún activa el perfil u orden'; END IF;
  EXECUTE v_def;

  -- Al aprobar un crédito de pedido, conservar la fecha de vencimiento del servicio,
  -- marcar el pedido como crédito antes de _deliver y actualizar la cuota existente
  -- en lugar de duplicar la cuenta por cobrar creada al solicitar crédito.
  SELECT pg_get_functiondef('public.deliver_order_credit(uuid,integer,uuid)'::regprocedure) INTO v_def;
  v_old := E'  -- Entregar credenciales y fijar estado\\n  perform public._deliver(p_order);';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró inicio de entrega en deliver_order_credit'; END IF;
  v_def := replace(v_def,v_old,E'  -- Marcar la naturaleza de crédito antes de activar el perfil.\\n  UPDATE public.orders SET referencia = coalesce(referencia, '''') || '' [CRÉDITO]'' WHERE id = p_order;\\n  perform public._deliver(p_order);');
  v_old := E'  -- Actualizar orden para indicar crédito y fecha límite de pago\\n  update public.orders\\n  set vence = f_vence,\\n      proximo_pago = f_vence,\\n      referencia = ''[CRÉDITO] Vence '' || f_vence::text || '' (
  -- La respuesta RPC ya no contiene correo, contraseña, perfil ni PIN.
  FOREACH v_sig IN ARRAY ARRAY[
    'public.conciliar_pedido_binance(text,text,numeric,text,text,text,jsonb)',
    'public.conciliar_pedido_binance_checkout(uuid,text,text,numeric,text,text,text,jsonb)',
    'public.conciliar_pedido_binance_servidor(uuid,uuid,text,text,numeric,text,text,text,jsonb)',
    'public.verificar_orden_binance_buffer(uuid)'
  ] LOOP
    SELECT pg_get_functiondef(v_sig::regprocedure) INTO v_def;
    IF position('PERFORM public._deliver(v_order.id);' in v_def)=0 THEN RAISE EXCEPTION 'No se encontró llamada _deliver en %',v_sig; END IF;
    v_def := replace(v_def,'PERFORM public._deliver(v_order.id);','-- Pago conciliado; entrega reservada para aprobación manual.');
    v_def := replace(v_def,'''correo_cuenta'', v_mother_correo, ''clave_cuenta'', v_mother_clave, ''nombre_perfil'', v_prof_nombre, ''pin_perfil'', v_prof_pin','''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'''correo_cuenta'', v_mother_correo,\n          ''clave_cuenta'', v_mother_clave,\n          ''nombre_perfil'', v_prof_nombre,\n          ''pin_perfil'', v_prof_pin',E'''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'''correo_cuenta'', v_mother_correo,\n    ''clave_cuenta'', v_mother_clave,\n    ''nombre_perfil'', v_prof_nombre,\n    ''pin_perfil'', v_prof_pin',E'''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'SET conciliado_por = ''BINANCE_AUTOMATIZADO'',','SET conciliado_at = now(), pagado_at = now(), conciliado_por = ''BINANCE_VERIFICADO'',');
    v_def := replace(v_def,E'SET conciliado_por = ''BINANCE_AUTOMATIZADO'',\n            referencia =','SET conciliado_at = now(), pagado_at = now(), conciliado_por = ''BINANCE_VERIFICADO'',\n            referencia =');
    IF position('PERFORM public._deliver(v_order.id);' in v_def)>0 THEN RAISE EXCEPTION 'Persistió autoentrega en %',v_sig; END IF;
    IF position('''clave_cuenta''' in v_def)>0 OR position('''correo_cuenta''' in v_def)>0 THEN RAISE EXCEPTION 'RPC Binance aún devuelve credenciales en %',v_sig; END IF;
    EXECUTE v_def;
  END LOOP;
END;
$migration$;

COMMIT;
' || o.total_usd::text || '' USD)''\\n  where id = p_order;\\n\\n';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró actualización de vencimiento en deliver_order_credit'; END IF;
  v_def := replace(v_def,v_old,'');
  v_old := E'  -- Insertar la cuenta por cobrar en installments para restar cupo inmediatamente\\n  insert into public.installments(\\n    order_id,\\n    customer_id,\\n    reseller_id,\\n    numero_cuota,\\n    total_cuotas,\\n    monto_usd,\\n    tasa_bs,\\n    monto_bs,\\n    fecha_vencimiento,\\n    estado,\\n    referencia\\n  ) values (\\n    p_order,\\n    o.customer_id,\\n    v_seller_id,\\n    1,\\n    1,\\n    o.total_usd,\\n    coalesce(o.tasa_bs, v_rate, 1),\\n    round(o.total_usd * coalesce(o.tasa_bs, v_rate, 1), 2),\\n    f_vence,\\n    ''pendiente'',\\n    ''[CRÉDITO REVENDEDOR] Plazo '' || v_dias::text || ''d - Pedido '' || left(p_order::text, 8)\\n  );';
  v_new := E'  -- Actualizar la cuenta por cobrar si ya fue reservada al solicitar el crédito.\\n  IF EXISTS (SELECT 1 FROM public.installments WHERE order_id = p_order) THEN\\n    UPDATE public.installments\\n    SET reseller_id = v_seller_id, fecha_vencimiento = f_vence,\\n        referencia = ''[CRÉDITO REVENDEDOR] Plazo '' || v_dias::text || ''d - Pedido '' || left(p_order::text, 8)\\n    WHERE order_id = p_order AND numero_cuota = 1;\\n  ELSE\\n    insert into public.installments(\\n      order_id, customer_id, reseller_id, numero_cuota, total_cuotas, monto_usd,\\n      tasa_bs, monto_bs, fecha_vencimiento, estado, referencia\\n    ) values (\\n      p_order, o.customer_id, v_seller_id, 1, 1, o.total_usd,\\n      coalesce(o.tasa_bs, v_rate, 1), round(o.total_usd * coalesce(o.tasa_bs, v_rate, 1), 2),\\n      f_vence, ''pendiente'',\\n      ''[CRÉDITO REVENDEDOR] Plazo '' || v_dias::text || ''d - Pedido '' || left(p_order::text, 8)\\n    );\\n  END IF;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró inserción installments en deliver_order_credit'; END IF;
  v_def := replace(v_def,v_old,v_new);
  EXECUTE v_def;

  -- Binance: conciliar el pago y guardar la referencia sin completar la entrega.
  -- La respuesta RPC ya no contiene correo, contraseña, perfil ni PIN.
  FOREACH v_sig IN ARRAY ARRAY[
    'public.conciliar_pedido_binance(text,text,numeric,text,text,text,jsonb)',
    'public.conciliar_pedido_binance_checkout(uuid,text,text,numeric,text,text,text,jsonb)',
    'public.conciliar_pedido_binance_servidor(uuid,uuid,text,text,numeric,text,text,text,jsonb)',
    'public.verificar_orden_binance_buffer(uuid)'
  ] LOOP
    SELECT pg_get_functiondef(v_sig::regprocedure) INTO v_def;
    IF position('PERFORM public._deliver(v_order.id);' in v_def)=0 THEN RAISE EXCEPTION 'No se encontró llamada _deliver en %',v_sig; END IF;
    v_def := replace(v_def,'PERFORM public._deliver(v_order.id);','-- Pago conciliado; entrega reservada para aprobación manual.');
    v_def := replace(v_def,'''correo_cuenta'', v_mother_correo, ''clave_cuenta'', v_mother_clave, ''nombre_perfil'', v_prof_nombre, ''pin_perfil'', v_prof_pin','''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'''correo_cuenta'', v_mother_correo,\n          ''clave_cuenta'', v_mother_clave,\n          ''nombre_perfil'', v_prof_nombre,\n          ''pin_perfil'', v_prof_pin',E'''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'''correo_cuenta'', v_mother_correo,\n    ''clave_cuenta'', v_mother_clave,\n    ''nombre_perfil'', v_prof_nombre,\n    ''pin_perfil'', v_prof_pin',E'''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'SET conciliado_por = ''BINANCE_AUTOMATIZADO'',','SET conciliado_at = now(), pagado_at = now(), conciliado_por = ''BINANCE_VERIFICADO'',');
    v_def := replace(v_def,E'SET conciliado_por = ''BINANCE_AUTOMATIZADO'',\n            referencia =','SET conciliado_at = now(), pagado_at = now(), conciliado_por = ''BINANCE_VERIFICADO'',\n            referencia =');
    IF position('PERFORM public._deliver(v_order.id);' in v_def)>0 THEN RAISE EXCEPTION 'Persistió autoentrega en %',v_sig; END IF;
    IF position('''clave_cuenta''' in v_def)>0 OR position('''correo_cuenta''' in v_def)>0 THEN RAISE EXCEPTION 'RPC Binance aún devuelve credenciales en %',v_sig; END IF;
    EXECUTE v_def;
  END LOOP;
END;
$migration$;

COMMIT;
