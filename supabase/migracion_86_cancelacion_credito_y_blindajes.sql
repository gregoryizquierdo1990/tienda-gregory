-- ==============================================================================
-- MIGRACIÓN 86: Cancelación/devolución de ventas a crédito + blindajes
-- ==============================================================================
-- PROBLEMAS QUE CORRIGE
-- 1. Al devolver o cancelar una venta a crédito, la deuda (installments) quedaba viva:
--    seguía en "Cuentas por pagar" del revendedor, consumía su cupo y se contaba en
--    "cuotas por cobrar". Además, si la devolución iba a Zeny, se acreditaba dinero que
--    nunca se cobró y las finanzas restaban una devolución de una venta sin cobrar.
-- 2. _close_order intentaba marcar cuotas como 'cancelada' (estado no permitido por el
--    CHECK de installments): rechazar/cancelar un pedido a crédito pendiente fallaba.
-- 3. pagar_deuda_revendedor: la validación de pertenencia fallaba con reseller_id NULL
--    (cualquier usuario podía operar cuotas ajenas) y permitía pagar deudas de pedidos
--    ya cancelados.
-- 4. Un revendedor podía reactivar su propia línea de crédito (credito_activo), o
--    cambiar es_franquicia / es_demo, editando su fila de customers.
-- Diseño: las cuotas sin cobrar se ELIMINAN (igual que admin_delete_order) para que todas
-- las pantallas y RPC que cuentan "estado <> pagada" queden correctas sin tocar la UI.
-- La nota de auditoría queda en orders.referencia.
-- ==============================================================================

-- Helper interno: aplica la acción elegida sobre el perfil del inventario
create or replace function public._aplicar_accion_perfil(p_profile uuid, p_accion text)
returns void
language plpgsql security definer set search_path = public as $$
begin
  if p_profile is null then return; end if;
  if p_accion = 'liberar' then
    update public.profiles_inventory
    set estado = 'disponible',
        assigned_customer_id = null,
        inicia = null,
        vence = null,
        cliente_final = null,
        cliente_telefono = null,
        vendedor_id = null,
        vendedor = null,
        no_renueva = false,
        no_renueva_reportado_at = null,
        no_renueva_motivo = null,
        no_renueva_por = null
    where id = p_profile;
  elsif p_accion = 'suspender' then
    update public.profiles_inventory set estado = 'suspendido' where id = p_profile;
  end if;
end $$;
revoke all on function public._aplicar_accion_perfil(uuid, text) from public, anon, authenticated;

-- Devolución / cancelación (misma firma que antes: la UI no cambia)
create or replace function public.registrar_devolucion_avanzada(
  p_order_id uuid,
  p_monto_usd numeric,
  p_metodo text default 'zeny',
  p_motivo text default null,
  p_referencia text default null,
  p_destinatario text default null,
  p_accion_perfil text default 'liberar',
  p_diferencia_usd numeric default 0.00,
  p_tasa numeric default null
) returns jsonb
language plpgsql security definer set search_path = public as $$
declare
  v_ord record;
  v_rid uuid;
  v_prev numeric := 0.00;
  v_monto numeric(10,2);
  v_monto_bs numeric(16,2) := 0.00;
  v_tasa numeric(14,2);
  v_destino_legacy text;
  v_has_inst boolean := false;
  v_cobrado numeric(12,2) := 0.00;
  v_en_revision int := 0;
  v_pend_usd numeric(12,2) := 0.00;
  v_cierra boolean := false;
begin
  if not is_admin() then
    raise exception 'No autorizado: se requieren permisos de administrador';
  end if;
  perform set_config('app.internal', '1', true);

  select * into v_ord from orders where id = p_order_id for update;
  if not found then
    raise exception 'El pedido indicado no existe';
  end if;
  if v_ord.estado not in ('pagado', 'entregado', 'vencido') then
    raise exception 'Solo se pueden reembolsar pedidos pagados o entregados';
  end if;

  select exists(select 1 from installments where order_id = p_order_id) into v_has_inst;

  if v_has_inst then
    select coalesce(sum(monto_usd) filter (where estado = 'pagada'), 0),
           count(*) filter (where estado = 'en_revision'),
           coalesce(sum(monto_usd) filter (where estado in ('pendiente', 'vencida')), 0)
      into v_cobrado, v_en_revision, v_pend_usd
    from installments where order_id = p_order_id;

    if v_en_revision > 0 then
      raise exception 'Este pedido tiene un pago en revisión. Apruébalo o recházalo en Cuentas por Cobrar antes de devolver o cancelar.';
    end if;
  else
    v_cobrado := v_ord.total_usd;
  end if;

  select coalesce(sum(monto_usd), 0.00) into v_prev from refunds where order_id = p_order_id;

  -- CASO A: venta a crédito sin nada cobrado -> se cancela la deuda, sin mover dinero
  if v_has_inst and v_cobrado <= 0 then
    delete from installments where order_id = p_order_id;

    update orders
    set estado = 'cancelado',
        referencia = coalesce(referencia, '') || ' [CRÉDITO CANCELADO ' || to_char(now(), 'YYYY-MM-DD') ||
                     ': $' || v_pend_usd::text || ' USD anulados' ||
                     coalesce(' - ' || nullif(trim(p_motivo), ''), '') || ']'
    where id = p_order_id;
    update invoices set estado = 'anulada' where order_id = p_order_id;
    perform public._aplicar_accion_perfil(v_ord.profile_id, p_accion_perfil);

    return jsonb_build_object(
      'ok', true,
      'tipo', 'cancelacion_credito',
      'order_id', p_order_id,
      'deuda_anulada_usd', v_pend_usd,
      'monto_usd', 0
    );
  end if;

  -- CASO B: hay dinero cobrado -> devolución (máximo = lo efectivamente cobrado)
  v_monto := coalesce(p_monto_usd, v_cobrado - v_prev);
  if v_monto <= 0 or (v_monto + v_prev) > (v_cobrado + 0.01) then
    raise exception 'Monto inválido (máximo reembolsable: $%)', round(v_cobrado - v_prev, 2);
  end if;

  select bs_por_usd into v_tasa from exchange_rates order by fecha desc limit 1;
  v_tasa := coalesce(p_tasa, v_tasa, 50.00);
  v_monto_bs := round(v_monto * v_tasa, 2);
  v_destino_legacy := case when p_metodo = 'zeny' then 'zeny' else 'externo' end;

  insert into refunds (
    order_id, customer_id, monto_usd, destino, motivo, liberado,
    metodo_reembolso, referencia_soporte, destinatario_datos,
    accion_perfil, diferencia_precio_usd, tasa_cambio, monto_bs
  ) values (
    p_order_id, v_ord.customer_id, v_monto, v_destino_legacy, p_motivo, (p_accion_perfil = 'liberar'),
    p_metodo, p_referencia, p_destinatario,
    p_accion_perfil, coalesce(p_diferencia_usd, 0.00), v_tasa, v_monto_bs
  ) returning id into v_rid;

  if p_metodo = 'zeny' then
    insert into zeny_ledger (customer_id, tipo, monto, referencia, estado, order_id)
    values (v_ord.customer_id, 'reembolso', v_monto, 'Reembolso / Devolución Pedido ' || left(v_ord.id::text, 8), 'aprobado', v_ord.id);
  end if;

  perform public._aplicar_accion_perfil(v_ord.profile_id, p_accion_perfil);

  v_cierra := (v_monto + v_prev) >= (v_cobrado - 0.01);
  if v_cierra then
    -- Lo que aún estuviera sin cobrar deja de ser deuda
    if v_has_inst then
      delete from installments where order_id = p_order_id and estado in ('pendiente', 'vencida');
    end if;
    update orders set estado = 'reembolsado' where id = p_order_id;
    update invoices set estado = 'anulada' where order_id = p_order_id;
  end if;

  return jsonb_build_object(
    'ok', true,
    'tipo', 'devolucion',
    'refund_id', v_rid,
    'order_id', p_order_id,
    'monto_usd', v_monto,
    'monto_bs', v_monto_bs,
    'metodo', p_metodo
  );
end;
$$;
grant execute on function public.registrar_devolucion_avanzada(uuid, numeric, text, text, text, text, text, numeric, numeric) to authenticated;

-- refund_order (ruta de respaldo de la UI): ahora delega en la función anterior
create or replace function public.refund_order(
  p_order uuid,
  p_monto numeric,
  p_destino text,
  p_motivo text,
  p_liberar boolean default true
) returns uuid
language plpgsql security definer set search_path = public as $$
declare r jsonb;
begin
  if not is_admin() then raise exception 'No autorizado'; end if;
  if p_destino not in ('zeny', 'usdt', 'bolivares', 'externo') then
    raise exception 'Destino de devolución inválido';
  end if;
  r := public.registrar_devolucion_avanzada(
    p_order, p_monto, p_destino, p_motivo, null, null,
    case when p_liberar then 'liberar' else 'suspender' end, 0, null
  );
  return nullif(r->>'refund_id', '')::uuid;
end $$;

-- _close_order: al cerrar un pedido pendiente, elimina sus cuotas sin cobrar
create or replace function public._close_order(p_order uuid, p_estado text)
returns void
language plpgsql security definer set search_path = public as $$
declare
  o public.orders;
begin
  select * into o from public.orders where id = p_order for update;
  if o.estado <> 'pendiente' then
    raise exception 'Solo se puede cerrar un pedido pendiente';
  end if;
  if exists (select 1 from public.installments where order_id = p_order and estado = 'en_revision') then
    raise exception 'Este pedido tiene un pago en revisión. Apruébalo o recházalo antes de cerrarlo.';
  end if;

  update public.orders set estado = p_estado where id = p_order;

  if o.profile_id is not null then
    update public.profiles_inventory
    set estado = 'disponible',
        assigned_customer_id = null,
        cliente_final = null,
        cliente_telefono = null,
        vendedor_id = null,
        vendedor = null,
        inicia = null,
        vence = null
    where id = o.profile_id and estado in ('reservado', 'vendido');
  end if;

  update public.zeny_ledger
  set estado = 'rechazado'
  where order_id = p_order and tipo = 'compra' and estado = 'pendiente';

  -- Deuda a crédito sin cobrar: deja de existir (cupo liberado)
  delete from public.installments where order_id = p_order and estado in ('pendiente', 'vencida');
end $$;

-- pagar_deuda_revendedor: pertenencia a prueba de NULL y sin cobrar pedidos cancelados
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
  if not is_admin() and v_inst.reseller_id is distinct from v_user_id and v_inst.customer_id is distinct from v_user_id then
    raise exception 'No estás autorizado para pagar este crédito.';
  end if;

  if v_inst.estado = 'pagada' then
    raise exception 'Esta cuenta por pagar ya fue saldada previamente.';
  end if;

  if v_inst.order_id is not null and exists (
    select 1 from public.orders o where o.id = v_inst.order_id and o.estado in ('reembolsado','cancelado','rechazado')
  ) then
    raise exception 'Este pedido fue cancelado o reembolsado; la deuda ya no aplica.';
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

-- Blindaje de columnas que el propio usuario no debe poder editar.
-- Va en customers_guard (NO es SECURITY DEFINER, así que current_user es el rol real del
-- que llama). En protect_customer_fields (SECURITY DEFINER) current_user siempre es el
-- dueño de la función, por lo que su comprobación no protege nada.
create or replace function public.customers_guard()
returns trigger
language plpgsql
set search_path to 'public', 'pg_temp'
as $$
begin
  if current_user in ('authenticated','anon') and not is_admin() then
    new.id := old.id; new.zeny_balance := old.zeny_balance; new.limite_credito := old.limite_credito; new.nivel_credito := old.nivel_credito;
    new.es_revendedor := old.es_revendedor; new.codigo_identificacion := old.codigo_identificacion; new.gcontact_id := old.gcontact_id;
    new.email := old.email; new.creado := old.creado;
    new.credito_activo := old.credito_activo; new.es_franquicia := old.es_franquicia; new.es_demo := old.es_demo;
  end if;
  return new;
end $$;

notify pgrst, 'reload schema';
