-- migracion_82: la conciliación entiende pagos con Zeny parcial (ya aplicada en producción).
--
-- orders.total_bs guarda el total COMPLETO del pedido en Bs (create_order: round(v_order_total * tasa, 2)),
-- sin restar orders.zeny_aplicado. Si el cliente pagaba parte con Zeny y el resto por Pago Móvil, el monto
-- que llega del banco nunca coincidía con total_bs y el pago quedaba siempre en revisión.
--
-- Monto esperado en Bs = total_bs * (total_usd - zeny_aplicado) / total_usd   (redondeado a 2 decimales).
-- Sin Zeny es exactamente total_bs, así que el comportamiento anterior no cambia.
-- Pedidos pagados 100% con Zeny nunca llegan aquí: create_order los entrega al instante.

CREATE OR REPLACE FUNCTION public._bs_a_pagar(p_total_bs numeric, p_total_usd numeric, p_zeny numeric, p_rate numeric)
 RETURNS numeric
 LANGUAGE sql
 IMMUTABLE
AS $function$
  SELECT CASE
    WHEN coalesce(p_total_usd, 0) <= 0 THEN NULL
    ELSE round(
      coalesce(p_total_bs, CASE WHEN coalesce(p_rate, 0) > 0 THEN p_total_usd * p_rate END)
      * greatest(p_total_usd - greatest(coalesce(p_zeny, 0), 0), 0) / p_total_usd, 2)
  END
$function$;

REVOKE ALL ON FUNCTION public._bs_a_pagar(numeric, numeric, numeric, numeric) FROM PUBLIC, anon, authenticated;

-- Parche de una sola línea en las dos funciones de conciliación (idempotente).
DO $patch$
DECLARE
  f record;
  d text;
  viejo constant text := 'v_expected_bs := coalesce(v_order.total_bs, CASE WHEN v_rate > 0 THEN round(coalesce(v_order.total_usd, 0) * v_rate, 2) END);';
  nuevo constant text := 'v_expected_bs := public._bs_a_pagar(v_order.total_bs, v_order.total_usd, v_order.zeny_aplicado, v_rate);';
BEGIN
  FOR f IN
    SELECT p.oid FROM pg_proc p
    WHERE p.pronamespace = 'public'::regnamespace
      AND ((p.proname = 'conciliar_pedido_bdv' AND p.pronargs = 5) OR p.proname = 'verificar_orden_bdv_buffer')
  LOOP
    d := pg_get_functiondef(f.oid);
    IF position(nuevo IN d) > 0 THEN CONTINUE; END IF;
    IF position(viejo IN d) = 0 THEN
      RAISE EXCEPTION 'No se encontró la línea a reemplazar en %', f.oid::regprocedure;
    END IF;
    EXECUTE replace(d, viejo, nuevo);
  END LOOP;
END
$patch$;
