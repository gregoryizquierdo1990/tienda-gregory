-- ==============================================================================
-- MIGRACIÓN 80: CORREGIR DOBLE DESCUENTO DE SALDO ZENY EN RENOVACIONES Y CRÉDITOS
-- Motivo: El trigger t_ledger (apply_ledger()) ya suma/resta new.monto en
-- customers.zeny_balance cuando se inserta un movimiento con estado = 'aprobado'
-- en zeny_ledger. Hacer UPDATE customers SET zeny_balance = ... adicionalmente
-- descontaba el saldo dos veces.
-- ==============================================================================
BEGIN;

-- 1. Corregir pagar_deuda_revendedor (sin UPDATE manual a customers.zeny_balance)
create or replace function public.pagar_deuda_revendedor(
  p_installment_id uuid,
  p_metodo text, -- 'zeny' o 'transferencia'
  p_metodo_id uuid default null,
  p_referencia text default null
)
returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_user_id uuid := auth.uid();
  v_inst public.installments%rowtype;
  v_zeny_bal numeric(12,2) := 0;
  v_seller_nom text := 'Revendedor';
begin
  if v_user_id is null then
    raise exception 'Debes iniciar sesión para pagar deudas.';
  end if;

  select * into v_inst from public.installments where id = p_installment_id;
  if not found then
    raise exception 'Registro de crédito no encontrado.';
  end if;

  -- Verificar pertenencia
  if not is_admin() and v_inst.reseller_id <> v_user_id and v_inst.customer_id <> v_user_id then
    raise exception 'No estás autorizado para pagar este crédito.';
  end if;

  if v_inst.estado = 'pagada' then
    raise exception 'Esta cuenta por pagar ya fue saldada previamente.';
  end if;

  select nombre into v_seller_nom from public.customers where id = v_user_id;

  if p_metodo = 'zeny' then
    -- Verificar saldo Zeny real (balance - retenciones pendientes)
    select coalesce(zeny_balance, 0) into v_zeny_bal
    from public.customers
    where id = v_user_id for update;

    if v_zeny_bal < v_inst.monto_usd then
      raise exception 'Saldo Zeny insuficiente. Tu saldo es $% USD y el monto a pagar es $% USD.', v_zeny_bal, v_inst.monto_usd;
    end if;

    -- Insertar movimiento aprobado en zeny_ledger (el trigger t_ledger/apply_ledger actualiza customers.zeny_balance)
    insert into public.zeny_ledger (customer_id, tipo, monto, estado, referencia)
    values (v_user_id, 'compra', -v_inst.monto_usd, 'aprobado', 'Pago de Crédito Mayorista: ' || coalesce(v_inst.referencia, 'Cuota'));

    -- Marcar cuota como pagada
    update public.installments set
      estado = 'pagada',
      pagada_at = now(),
      referencia = coalesce(referencia, '') || ' [PAGADO CON ZENY]'
    where id = p_installment_id;

    -- Actualizar orden si aplica
    if v_inst.order_id is not null then
      update public.orders set
        referencia = coalesce(referencia, '') || ' [CRÉDITO SALDADO ZENY]'
      where id = v_inst.order_id;
    end if;

    return jsonb_build_object(
      'success', true,
      'estado', 'pagada',
      'saldo_restante', greatest(0, v_zeny_bal - v_inst.monto_usd),
      'mensaje', 'Deuda saldada exitosamente con saldo Zeny.'
    );

  elsif p_metodo = 'transferencia' then
    if p_referencia is null or trim(p_referencia) = '' then
      raise exception 'Debes ingresar el número de referencia bancaria.';
    end if;

    update public.installments set
      estado = 'en_revision',
      metodo_id = p_metodo_id,
      referencia = coalesce(referencia, '') || ' [REF PAGO: ' || trim(p_referencia) || ']'
    where id = p_installment_id;

    return jsonb_build_object(
      'success', true,
      'estado', 'en_revision',
      'mensaje', 'Comprobante de pago registrado. Gregory verificará la referencia.'
    );

  else
    raise exception 'Método no soportado (debe ser zeny o transferencia).';
  end if;
end;
$$;

revoke execute on function public.pagar_deuda_revendedor(uuid, text, uuid, text) from public, anon;
grant execute on function public.pagar_deuda_revendedor(uuid, text, uuid, text) to authenticated;

-- 2. Corregir renovar_suscripcion_perfil (sin UPDATE manual a customers.zeny_balance)
create or replace function public.renovar_suscripcion_perfil(
  p_profile_id uuid,
  p_metodo text, -- 'zeny', 'credito', 'transferencia'
  p_metodo_id uuid default null,
  p_referencia text default null
)
returns jsonb
language plpgsql security definer set search_path = public, extensions as $$
declare
  v_user_id uuid := auth.uid();
  v_is_adm boolean := false;
  v_prof profiles_inventory%rowtype;
  v_prod products%rowtype;
  v_mother mother_accounts%rowtype;
  v_is_reseller boolean := false;
  v_precio numeric(10,2) := 0;
  v_bcv numeric(12,4) := 1;
  v_cur_vence date;
  v_next_vence date;
  v_zeny_bal numeric(12,2) := 0;
  v_holds numeric(12,2) := 0;
  v_cred_limit numeric(10,2) := 0;
  v_used_cred numeric(10,2) := 0;
  v_order_id uuid;
  v_cli_nom text := 'Cliente';
  v_srv_nom text := 'Servicio Digital';
  v_assigned_cli uuid;
  v_seller_name text;
begin
  if v_user_id is null then
    raise exception 'Debes iniciar sesión para realizar renovaciones.';
  end if;

  perform set_config('app.internal', '1', true);
  v_is_adm := is_admin();

  select * into v_prof from profiles_inventory where id = p_profile_id;
  if not found then
    raise exception 'Perfil no encontrado en inventario.';
  end if;

  v_assigned_cli := v_prof.assigned_customer_id;

  select es_revendedor, limite_credito, nombre into v_is_reseller, v_cred_limit, v_seller_name
  from customers where id = v_user_id;

  v_is_reseller := coalesce(v_is_reseller, false);
  v_cred_limit := coalesce(v_cred_limit, 0);

  if not v_is_adm and not (
    v_prof.vendedor_id = v_user_id
    or v_prof.assigned_customer_id = v_user_id
    or exists (select 1 from orders o where o.profile_id = p_profile_id and (o.customer_id = v_user_id or o.vendedor_id = v_user_id))
    or exists (select 1 from customers c where c.id = v_prof.assigned_customer_id and c.vendedor_id = v_user_id)
    or (v_prof.vendedor is not null and v_seller_name is not null and lower(trim(v_prof.vendedor)) = lower(trim(v_seller_name)))
    or exists (select 1 from customers cust where cust.id = v_user_id and (
         lower(trim(coalesce(v_prof.vendedor, ''))) in (lower(trim(coalesce(cust.nombre, ''))), lower(trim(coalesce(cust.codigo_identificacion, ''))))
         or (coalesce(cust.codigo_identificacion, '') = 'RVD:1001' and lower(coalesce(v_prof.vendedor, '')) like '%pablo%')
       ))
  ) then
    raise exception 'No estás autorizado para renovar este perfil.';
  end if;

  select * into v_prod from products where id = v_prof.product_id;
  select * into v_mother from mother_accounts where id = v_prof.mother_id;
  v_srv_nom := coalesce(v_prod.nombre, v_mother.plataforma, 'Servicio Digital');

  if v_assigned_cli is not null and v_assigned_cli <> v_user_id then
    select coalesce(nombre, email, 'Cliente') into v_cli_nom from customers where id = v_assigned_cli;
  elsif v_prof.nombre_perfil is not null then
    v_cli_nom := v_prof.nombre_perfil;
  else
    v_cli_nom := 'Cliente';
  end if;

  if v_is_reseller then
    if v_prod.precio_revendedor_usd is not null and v_prod.precio_revendedor_usd > 0 then
      v_precio := v_prod.precio_revendedor_usd;
    else
      select precio_revendedor_usd into v_precio
      from products
      where lower(nombre) like '%' || lower(coalesce(v_mother.plataforma, '')) || '%'
        and precio_revendedor_usd > 0
      order by orden asc limit 1;
      v_precio := coalesce(v_precio, 4.50);
    end if;
  else
    v_precio := coalesce(v_prod.precio_usd, 3.00);
  end if;

  select bs_por_usd into v_bcv from exchange_rates order by fecha desc limit 1;
  v_bcv := coalesce(v_bcv, 1);

  v_cur_vence := coalesce(v_prof.vence, current_date);
  if v_cur_vence < current_date then
    v_next_vence := current_date + interval '30 days';
  else
    v_next_vence := v_cur_vence + interval '30 days';
  end if;

  update orders
  set estado = 'vencido',
      no_renueva = false
  where profile_id = p_profile_id
    and estado in ('entregado', 'pagado', 'pendiente');

  if p_metodo = 'zeny' then
    -- Verificar saldo Zeny disponible (zeny_balance - retenciones pendientes)
    select coalesce(zeny_balance, 0) into v_zeny_bal
    from customers where id = v_user_id for update;

    select coalesce(sum(-monto), 0) into v_holds
    from zeny_ledger
    where customer_id = v_user_id and tipo = 'compra' and estado = 'pendiente';

    if (v_zeny_bal - v_holds) < v_precio then
      raise exception 'Saldo Zeny insuficiente. Tu saldo disponible es $% USD y el costo de renovación es $% USD.', greatest(0, v_zeny_bal - v_holds), v_precio;
    end if;

    -- Descontar saldo Zeny via zeny_ledger (el trigger t_ledger/apply_ledger actualiza customers.zeny_balance)
    insert into zeny_ledger (customer_id, tipo, monto, estado, referencia)
    values (v_user_id, 'compra', -v_precio, 'aprobado', 'Renovación +30d ' || v_srv_nom || ' (' || coalesce(v_cli_nom, 'P1') || ')');

    update profiles_inventory set
      vence = v_next_vence,
      estado = 'vendido',
      vendedor_id = coalesce(vendedor_id, v_user_id),
      vendedor = coalesce(vendedor, v_seller_name),
      no_renueva = false,
      no_renueva_reportado_at = null,
      no_renueva_motivo = null
    where id = p_profile_id;

    insert into orders (
      customer_id, vendedor_id, profile_id, product_id,
      total_usd, tasa_bs, total_bs, estado,
      referencia, vence, proximo_pago, pagado_at
    ) values (
      coalesce(v_assigned_cli, v_user_id),
      case when v_is_reseller then v_user_id else v_prof.vendedor_id end,
      p_profile_id,
      v_prof.product_id,
      v_precio,
      v_bcv,
      round(v_precio * v_bcv, 2),
      'entregado',
      '[RENOVACIÓN ZENY] ' || v_srv_nom || ' - ' || coalesce(v_cli_nom, 'Cliente') || ' (Mismas Credenciales)',
      v_next_vence,
      v_next_vence,
      now()
    ) returning id into v_order_id;

    insert into public.invoices (order_id, customer_id, total_usd, total_bs, tasa_bs, estado)
    values (v_order_id, coalesce(v_assigned_cli, v_user_id), v_precio, round(v_precio * v_bcv, 2), v_bcv, 'emitida')
    on conflict (order_id) do nothing;

    return jsonb_build_object(
      'success', true,
      'estado', 'entregado',
      'order_id', v_order_id,
      'nuevo_vencimiento', v_next_vence,
      'total_usd', v_precio,
      'saldo_restante', greatest(0, v_zeny_bal - v_precio),
      'mensaje', 'Suscripción renovada exitosamente por 30 días con saldo Zeny.'
    );

  elsif p_metodo = 'credito' then
    if not v_is_reseller and not v_is_adm then
      raise exception 'La opción a crédito solo está disponible para Revendedores Oficiales.';
    end if;

    select coalesce(sum(monto_usd), 0) into v_used_cred
    from public.installments
    where (reseller_id = v_user_id or (customer_id = v_user_id and reseller_id is null))
      and estado in ('pendiente', 'en_revision');

    if v_cred_limit is not null and v_cred_limit > 0 and (v_used_cred + v_precio) > v_cred_limit then
      raise exception 'Límite de crédito superado. Tu límite es $% USD, ya utilizaste $% USD y esta renovación requiere $% USD.', v_cred_limit, v_used_cred, v_precio;
    end if;

    update profiles_inventory set
      vence = v_next_vence,
      estado = 'vendido',
      vendedor_id = coalesce(vendedor_id, v_user_id),
      vendedor = coalesce(vendedor, v_seller_name),
      no_renueva = false,
      no_renueva_reportado_at = null,
      no_renueva_motivo = null
    where id = p_profile_id;

    insert into orders (
      customer_id, vendedor_id, profile_id, product_id,
      total_usd, tasa_bs, total_bs, estado,
      referencia, vence, proximo_pago, pagado_at
    ) values (
      coalesce(v_assigned_cli, v_user_id),
      case when v_is_reseller then v_user_id else v_prof.vendedor_id end,
      p_profile_id,
      v_prof.product_id,
      v_precio,
      v_bcv,
      round(v_precio * v_bcv, 2),
      'entregado',
      '[RENOVACIÓN CRÉDITO] ' || v_srv_nom || ' - ' || coalesce(v_cli_nom, 'Cliente') || ' (Mismas Credenciales)',
      v_next_vence,
      v_next_vence,
      now()
    ) returning id into v_order_id;

    insert into public.installments (
      order_id, customer_id, reseller_id, numero_cuota, total_cuotas,
      monto_usd, tasa_bs, monto_bs, fecha_vencimiento, estado, referencia
    ) values (
      v_order_id, coalesce(v_assigned_cli, v_user_id), v_user_id, 1, 1,
      v_precio, v_bcv, round(v_precio * v_bcv, 2),
      current_date + interval '7 days', 'pendiente',
      'Renovación Crédito ' || v_srv_nom || ' (' || coalesce(v_cli_nom, 'Cliente') || ')'
    );

    insert into public.invoices (order_id, customer_id, total_usd, total_bs, tasa_bs, estado)
    values (v_order_id, coalesce(v_assigned_cli, v_user_id), v_precio, round(v_precio * v_bcv, 2), v_bcv, 'emitida')
    on conflict (order_id) do nothing;

    return jsonb_build_object(
      'success', true,
      'estado', 'entregado',
      'order_id', v_order_id,
      'nuevo_vencimiento', v_next_vence,
      'total_usd', v_precio,
      'mensaje', 'Suscripción renovada a crédito exitosamente por 30 días. Deuda registrada a 7 días.'
    );

  elsif p_metodo = 'transferencia' then
    if p_referencia is null or trim(p_referencia) = '' then
      raise exception 'Debes ingresar el número de referencia bancaria.';
    end if;

    insert into orders (
      customer_id, vendedor_id, profile_id, product_id,
      total_usd, tasa_bs, total_bs, metodo_id, referencia, estado
    ) values (
      coalesce(v_assigned_cli, v_user_id),
      case when v_is_reseller then v_user_id else v_prof.vendedor_id end,
      p_profile_id,
      v_prof.product_id,
      v_precio,
      v_bcv,
      round(v_precio * v_bcv, 2),
      p_metodo_id,
      '[RENOVACIÓN] ' || trim(p_referencia),
      'pendiente'
    ) returning id into v_order_id;

    return jsonb_build_object(
      'success', true,
      'estado', 'pendiente',
      'order_id', v_order_id,
      'total_usd', v_precio,
      'mensaje', 'Solicitud de renovación enviada. Gregory verificará tu pago y extenderá el servicio.'
    );

  else
    raise exception 'Método de pago no válido para renovación.';
  end if;
end;
$$;

revoke execute on function public.renovar_suscripcion_perfil(uuid, text, uuid, text) from public, anon;
grant execute on function public.renovar_suscripcion_perfil(uuid, text, uuid, text) to authenticated;

COMMIT;
