-- =============================================================================
-- MIGRACIÓN 88: AUTORIZACIÓN MANUAL DE ENTREGAS (ZENY, CRÉDITO Y BINANCE)
-- La conciliación de pago no entrega credenciales. Solo una acción administrativa
-- explícita puede completar la entrega. Se conserva la reserva de inventario.
-- =============================================================================
BEGIN;

DO $migration$
DECLARE v_def text; v_old text; v_new text; v_sig text;
BEGIN
  -- Barrera central: solo una sesión administrativa autenticada puede entregar.
  SELECT pg_get_functiondef('public._deliver(uuid)'::regprocedure) INTO v_def;
  v_old := E'BEGIN\n  SELECT * INTO o FROM public.orders WHERE id = p_order FOR UPDATE;';
  v_new := E'BEGIN\n  IF NOT public.is_admin() THEN\n    RAISE EXCEPTION ''Entrega pendiente de autorización manual del administrador.'';\n  END IF;\n  SELECT * INTO o FROM public.orders WHERE id = p_order FOR UPDATE;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Ancla _deliver no coincide'; END IF;
  IF position('pagado_at = coalesce(pagado_at, now())' in v_def)=0 THEN RAISE EXCEPTION 'No se encontró pagado_at en _deliver'; END IF;
  v_def := replace(v_def,'pagado_at = coalesce(pagado_at, now())','pagado_at = CASE WHEN coalesce(o.referencia, '''') ILIKE ''%CRÉDITO%'' THEN pagado_at ELSE coalesce(pagado_at, now()) END');
  v_def := replace(v_def,v_old,v_new);
  IF position('IF NOT public.is_admin()' in v_def)=0 THEN RAISE EXCEPTION 'Falta barrera administrativa en _deliver'; END IF;
  EXECUTE v_def;
  REVOKE ALL ON FUNCTION public._deliver(uuid) FROM PUBLIC, anon, authenticated;

  -- Zeny: retener saldo y reservar inventario sin autoentrega.
  SELECT pg_get_functiondef('public.create_order(uuid,uuid,text,numeric,jsonb,boolean,uuid)'::regprocedure) INTO v_def;
  v_old := E'  -- ENTREGA AUTOMÁTICA: si paga 100% con Zeny y no es cuotas\n  if not p_es_cuotas and z >= v_order_total and v_order_total > 0 then\n    perform public._deliver(o);\n  end if;\n';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'Ancla autoentrega Zeny no coincide'; END IF;
  v_def := replace(v_def,v_old,E'  -- La entrega queda pendiente de autorización administrativa.\n');
  IF position('public._deliver(o)' in v_def)>0 THEN RAISE EXCEPTION 'create_order aún autoentrega'; END IF;
  EXECUTE v_def;

  -- Crédito de revendedor: reservar perfil y cupo, sin activar fechas ni exponer credenciales.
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
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró fechas de activación crédito'; END IF;
  v_def := replace(v_def,v_old,E'    NULL,\n    NULL,\n    NULL,\n    NULL,');
  v_old := E'  -- 10. Factura emitida\n  INSERT INTO public.invoices (order_id, customer_id, total_usd, total_bs, tasa_bs, estado)\n  VALUES (o, v_user_id, eff_price, round(eff_price * rate, 2), rate, ''emitida'')\n  ON CONFLICT (order_id) DO NOTHING;\n\n';
  v_def := replace(v_def,v_old,'');
  v_old := E'    ''correo'', v_ret_correo,\n    ''clave'', v_ret_clave,\n    ''perfil'', v_ret_perfil,\n    ''pin'', v_ret_pin,\n    ''vence'', v_f_vence,';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró retorno de credenciales crédito'; END IF;
  v_def := replace(v_def,v_old,E'    ''estado'', ''pendiente_autorizacion'',');
  v_def := replace(v_def,'¡Compra a crédito procesada exitosamente! Servicio activado y registrado en tus Cuentas por Pagar (7 días).','Solicitud de crédito recibida. Perfil reservado y pendiente de autorización del administrador.');
  IF position('''clave''' in v_def)>0 OR position('''correo''' in v_def)>0 OR position('''pin''' in v_def)>0 THEN RAISE EXCEPTION 'RPC crédito aún devuelve claves'; END IF;
  IF position('estado = ''vendido''' in v_def)>0 OR position('''entregado''' in v_def)>0 THEN RAISE EXCEPTION 'RPC crédito aún activa el perfil u orden'; END IF;
  EXECUTE v_def;

  -- El crédito aprobado desde el panel no duplica la cuota ya reservada y no
  -- sobrescribe la fecha de vencimiento del servicio con la fecha de cobro.
  SELECT pg_get_functiondef('public.deliver_order_credit(uuid,integer,uuid)'::regprocedure) INTO v_def;
  v_old := E'  -- Entregar credenciales y fijar estado\n  perform public._deliver(p_order);';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró inicio de deliver_order_credit'; END IF;
  v_def := replace(v_def,v_old,E'  -- Marcar el pedido como crédito antes de activar el perfil.\n  UPDATE public.orders SET referencia = coalesce(referencia, '''') || '' [CRÉDITO]'' WHERE id = p_order;\n  perform public._deliver(p_order);');
  v_old := E'  -- Actualizar orden para indicar crédito y fecha límite de pago\n  update public.orders\n  set vence = f_vence,\n      proximo_pago = f_vence,\n      referencia = ''[CRÉDITO] Vence '' || f_vence::text || '' ($'' || o.total_usd::text || '' USD)''\n  where id = p_order;\n\n';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró sobrescritura de vencimiento en deliver_order_credit'; END IF;
  v_def := replace(v_def,v_old,'');
  v_old := E'  from public.installments\n  where (customer_id = v_seller_id or reseller_id = v_seller_id)\n    and estado in (''pendiente'', ''en_revision'', ''vencida'');';
  v_new := E'  from public.installments\n  where (customer_id = v_seller_id or reseller_id = v_seller_id)\n    and order_id <> p_order\n    and estado in (''pendiente'', ''en_revision'', ''vencida'');';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró cálculo de cupo en deliver_order_credit'; END IF;
  v_def := replace(v_def,v_old,v_new);
  v_def := replace(v_def,'v_seller_id := coalesce(p_reseller_id, o.customer_id);','v_seller_id := coalesce(p_reseller_id, o.vendedor_id, o.customer_id);');

  v_old := E'  -- Insertar la cuenta por cobrar en installments para restar cupo inmediatamente\n  insert into public.installments(';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró inserción installments en deliver_order_credit'; END IF;
  v_new := E'  -- Actualizar la cuota reservada si existe; de lo contrario crearla.\n  UPDATE public.installments\n  SET reseller_id = v_seller_id, fecha_vencimiento = f_vence,\n      referencia = ''[CRÉDITO REVENDEDOR] Plazo '' || v_dias::text || ''d - Pedido '' || left(p_order::text, 8)\n  WHERE order_id = p_order AND numero_cuota = 1;\n  IF NOT EXISTS (SELECT 1 FROM public.installments WHERE order_id = p_order) THEN\n  insert into public.installments(';
  v_def := replace(v_def,v_old,v_new);
  v_old := E'  );\nend $function$';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró cierre de INSERT installments'; END IF;
  v_def := replace(v_def,v_old,E'  );\n  END IF;\nend $function$');
  IF position('IF NOT EXISTS (SELECT 1 FROM public.installments WHERE order_id = p_order)' in v_def)=0 THEN RAISE EXCEPTION 'No se protegió la cuota duplicada'; END IF;
  IF position('set vence = f_vence' in v_def)>0 THEN RAISE EXCEPTION 'deliver_order_credit aún sobrescribe vencimiento del servicio'; END IF;
  EXECUTE v_def;

  -- Renovar solo perfiles vinculados al usuario por UUID; nunca por coincidencia de nombres.
  SELECT pg_get_functiondef('public.renovar_suscripcion_perfil(uuid,text,uuid,text)'::regprocedure) INTO v_def;
  v_old := E'  if not v_is_adm and not (\n    v_prof.vendedor_id = v_user_id\n    or v_prof.assigned_customer_id = v_user_id\n    or exists (select 1 from orders o where o.profile_id = p_profile_id and (o.customer_id = v_user_id or o.vendedor_id = v_user_id))\n    or exists (select 1 from customers c where c.id = v_prof.assigned_customer_id and c.vendedor_id = v_user_id)\n    or (v_prof.vendedor is not null and v_seller_name is not null and lower(trim(v_prof.vendedor)) = lower(trim(v_seller_name)))\n    or exists (select 1 from customers cust where cust.id = v_user_id and (\n         lower(trim(coalesce(v_prof.vendedor, ''''))) in (lower(trim(coalesce(cust.nombre, ''''))), lower(trim(coalesce(cust.codigo_identificacion, ''''))))\n         or (coalesce(cust.codigo_identificacion, '''') = ''RVD:1001'' and lower(coalesce(v_prof.vendedor, '''')) like ''%pablo%'')\n       ))\n  ) then';
  v_new := E'  if not v_is_adm and not (\n    v_prof.vendedor_id = v_user_id\n    or v_prof.assigned_customer_id = v_user_id\n    or exists (select 1 from orders o where o.profile_id = p_profile_id and o.vendedor_id = v_user_id)\n    or exists (select 1 from customers c where c.id = v_prof.assigned_customer_id and c.vendedor_id = v_user_id)\n  ) then';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró autorización por nombre en renovar_suscripcion_perfil'; END IF;
  v_def := replace(v_def,v_old,v_new);

  -- Renovaciones: Zeny y crédito también esperan autorización manual.
  SELECT pg_get_functiondef('public.renovar_suscripcion_perfil(uuid,text,uuid,text)'::regprocedure) INTO v_def;
  IF position('v_seller_name text;' in v_def)=0 THEN RAISE EXCEPTION 'No se encontró declaración de vendedor en renovar_suscripcion_perfil'; END IF;
  v_def := replace(v_def,'  v_seller_name text;',E'  v_seller_name text;\n  v_ledger_id uuid;');

  -- Zeny queda retenido, asociado a la orden y se descuenta solo al aprobar la entrega.
  v_old := E'    insert into zeny_ledger (customer_id, tipo, monto, estado, referencia)\n    values (v_user_id, ''compra'', -v_precio, ''aprobado'', ''Renovación +30d '' || v_srv_nom || '' ('' || coalesce(v_cli_nom, ''P1'') || '')'');';
  v_new := E'    insert into zeny_ledger (customer_id, tipo, monto, estado, referencia)\n    values (v_user_id, ''compra'', -v_precio, ''pendiente'', ''Renovación +30d '' || v_srv_nom || '' ('' || coalesce(v_cli_nom, ''P1'') || '')'')\n    returning id into v_ledger_id;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró retención Zeny de renovación'; END IF;
  v_def := replace(v_def,v_old,v_new);

  -- No activar perfil ni marcar como entregada la orden antes del visto bueno.
  v_old := E'    update profiles_inventory set\n      vence = v_next_vence,\n      estado = ''vendido'',\n      vendedor_id = coalesce(vendedor_id, v_user_id),\n      vendedor = coalesce(vendedor, v_seller_name),\n      no_renueva = false,\n      no_renueva_reportado_at = null,\n      no_renueva_motivo = null\n    where id = p_profile_id;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró actualización de perfil en renovación'; END IF;
  v_def := replace(v_def,v_old,'    -- La vigencia del perfil no cambia hasta la autorización administrativa.');

  -- No cerrar la orden vigente mientras la renovación aún no está autorizada.
  -- _deliver cerrará las órdenes anteriores únicamente cuando se apruebe la nueva.
  v_old := E'  update orders\n  set estado = ''vencido'',\n      no_renueva = false\n  where profile_id = p_profile_id\n    and estado in (''entregado'', ''pagado'', ''pendiente'');';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró cierre anticipado de órdenes en renovación'; END IF;
  v_def := replace(v_def,v_old,'  -- Las órdenes anteriores se conservan hasta la autorización de la renovación.');

  -- Orden Zeny pendiente, sin fechas de activación ni factura anticipada.
  v_old := E'      ''entregado'',\n      ''[RENOVACIÓN ZENY] '' || v_srv_nom || '' - '' || coalesce(v_cli_nom, ''Cliente'') || '' (Mismas Credenciales)'',\n      v_next_vence,\n      v_next_vence,\n      now()\n    ) returning id into v_order_id;';
  v_new := E'      ''pendiente'',\n      ''[RENOVACIÓN ZENY] '' || v_srv_nom || '' - '' || coalesce(v_cli_nom, ''Cliente'') || '' (Mismas Credenciales)'',\n      NULL,\n      NULL,\n      NULL\n    ) returning id into v_order_id;\n\n    UPDATE public.zeny_ledger SET order_id = v_order_id WHERE id = v_ledger_id;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró INSERT de orden Zeny de renovación'; END IF;
  v_def := replace(v_def,v_old,v_new);

  -- Eliminar emisión anticipada de factura en ambos métodos; _deliver la crea al aprobar.
  v_old := E'    insert into public.invoices (order_id, customer_id, total_usd, total_bs, tasa_bs, estado)\n    values (v_order_id, coalesce(v_assigned_cli, v_user_id), v_precio, round(v_precio * v_bcv, 2), v_bcv, ''emitida'')\n    on conflict (order_id) do nothing;\n';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontraron facturas anticipadas de renovación'; END IF;
  v_def := replace(v_def,v_old,'');

  -- Respuesta de renovación Zeny: pago reservado, servicio aún no extendido.
  v_old := E'      ''estado'', ''entregado'',\n      ''order_id'', v_order_id,\n      ''nuevo_vencimiento'', v_next_vence,';
  v_new := E'      ''estado'', ''pendiente_autorizacion'',\n      ''order_id'', v_order_id,\n      ''vence_actual'', v_cur_vence,\n      ''nuevo_vencimiento_pendiente'', v_next_vence,';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró respuesta Zeny de renovación'; END IF;
  v_def := replace(v_def,v_old,v_new);
  v_def := replace(v_def,'Suscripción renovada exitosamente por 30 días con saldo Zeny.','Pago Zeny reservado. La renovación espera autorización del administrador.');

  -- Crédito: no extender perfil ni entregar; conservar la cuota como reserva de cupo.
  v_old := E'      ''entregado'',\n      ''[RENOVACIÓN CRÉDITO] '' || v_srv_nom || '' - '' || coalesce(v_cli_nom, ''Cliente'') || '' (Mismas Credenciales)'',\n      v_next_vence,\n      v_next_vence,\n      now()\n    ) returning id into v_order_id;';
  v_new := E'      ''pendiente'',\n      ''[RENOVACIÓN CRÉDITO] '' || v_srv_nom || '' - '' || coalesce(v_cli_nom, ''Cliente'') || '' (Mismas Credenciales)'',\n      NULL,\n      NULL,\n      NULL\n    ) returning id into v_order_id;';
  IF position(v_old in v_def)=0 THEN RAISE EXCEPTION 'No se encontró INSERT de orden crédito de renovación'; END IF;
  v_def := replace(v_def,v_old,v_new);

  v_def := replace(v_def,'Suscripción renovada a crédito exitosamente por 30 días. Deuda registrada a 7 días.','Solicitud de renovación a crédito recibida. Espera autorización administrativa.');

  -- La renovación bancaria ya crea una orden pendiente; el admin autoriza después de verificar.
  IF position('''estado'', ''pendiente''' in v_def)=0 THEN RAISE EXCEPTION 'Se perdió el estado pendiente de renovación bancaria'; END IF;
  IF position('''estado'', ''entregado''' in v_def)>0 THEN RAISE EXCEPTION 'Renovar todavía puede devolver estado entregado'; END IF;
  IF position('update profiles_inventory set' in v_def)>0 THEN RAISE EXCEPTION 'Renovar todavía activa el perfil antes de autorizar'; END IF;
  EXECUTE v_def;

  -- Binance: conciliar y registrar pago, pero no entregar ni devolver secretos.
  FOREACH v_sig IN ARRAY ARRAY[
    'public.conciliar_pedido_binance(text,text,numeric,text,text,text,jsonb)',
    'public.conciliar_pedido_binance_checkout(uuid,text,text,numeric,text,text,text,jsonb)',
    'public.conciliar_pedido_binance_servidor(uuid,uuid,text,text,numeric,text,text,text,jsonb)',
    'public.verificar_orden_binance_buffer(uuid)',
    'public.conciliar_pedido_bdv(text,numeric,text,text,text)',
    'public.verificar_orden_bdv_buffer(uuid)'
  ] LOOP
    SELECT pg_get_functiondef(v_sig::regprocedure) INTO v_def;
    IF position('PERFORM public._deliver(v_order.id);' in v_def)=0 THEN RAISE EXCEPTION 'No se encontró llamada _deliver en %',v_sig; END IF;
    v_def := replace(v_def,'PERFORM public._deliver(v_order.id);','-- Pago conciliado; entrega reservada para aprobación manual.');
    v_def := replace(v_def,'''correo_cuenta'', v_mother_correo, ''clave_cuenta'', v_mother_clave, ''nombre_perfil'', v_prof_nombre, ''pin_perfil'', v_prof_pin','''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'''correo_cuenta'', v_mother_correo,\n          ''clave_cuenta'', v_mother_clave,\n          ''nombre_perfil'', v_prof_nombre,\n          ''pin_perfil'', v_prof_pin',E'''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'''correo_cuenta'', v_mother_correo,\n    ''clave_cuenta'', v_mother_clave,\n    ''nombre_perfil'', v_prof_nombre,\n    ''pin_perfil'', v_prof_pin',E'''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'''correo_cuenta'', v_mother_correo,\n        ''clave_cuenta'', v_mother_clave,\n        ''nombre_perfil'', v_prof_nombre,\n        ''pin_perfil'', v_prof_pin',E'''requiere_autorizacion_admin'', true');
    v_def := replace(v_def,E'SET conciliado_por = ''BINANCE_AUTOMATIZADO'',','SET conciliado_at = now(), pagado_at = now(), conciliado_por = ''BINANCE_VERIFICADO'',');
    v_def := replace(v_def,E'SET conciliado_por = ''BINANCE_AUTOMATIZADO'',\n            referencia =','SET conciliado_at = now(), pagado_at = now(), conciliado_por = ''BINANCE_VERIFICADO'',\n            referencia =');
    v_def := replace(v_def,E'SET conciliado_por = v_banco_tag || ''_AUTOMATIZADO'',',E'SET conciliado_at = now(), pagado_at = now(), conciliado_por = v_banco_tag || ''_VERIFICADO'',');
    v_def := replace(v_def,E'SET conciliado_por = v_banco || ''_AUTOMATIZADO'',',E'SET conciliado_at = now(), pagado_at = now(), conciliado_por = v_banco || ''_VERIFICADO'',');
    IF position('PERFORM public._deliver(v_order.id);' in v_def)>0 THEN RAISE EXCEPTION 'Persistió autoentrega en %',v_sig; END IF;
    IF position('''clave_cuenta''' in v_def)>0 OR position('''correo_cuenta''' in v_def)>0 THEN RAISE EXCEPTION 'RPC de conciliación aún devuelve credenciales en %',v_sig; END IF;
    IF v_sig LIKE '%binance%' AND position('BINANCE_VERIFICADO' in v_def)=0 THEN RAISE EXCEPTION 'Binance no marca pago verificado en %',v_sig; END IF;
    IF v_sig LIKE '%bdv%' AND position('_VERIFICADO' in v_def)=0 THEN RAISE EXCEPTION 'BDV no marca pago verificado en %',v_sig; END IF;
    EXECUTE v_def;
  END LOOP;
END;
$migration$;

COMMIT;
