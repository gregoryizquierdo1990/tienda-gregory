import assert from 'node:assert/strict';
import fs from 'node:fs';
import vm from 'node:vm';

const read = (path) => fs.readFileSync(path, 'utf8');
const html = read('tienda/index.html');
const admin = read('tienda/admin-extra.js');
const notify = read('tienda/api/notify-event.js');
const migration88 = read('supabase/migracion_88_autorizacion_manual_entregas.sql');
const migration89 = read('supabase/migracion_89_portal_revendedor_seguro.sql');

const inlineScripts = [...html.matchAll(/<script\\b([^>]*)>([\\s\\S]*?)<\\/script>/gi)]
  .filter((match) => !/\\bsrc\\s*=/.test(match[1]))
  .map((match) => match[2])
  .filter((source) => source.trim());

assert.ok(inlineScripts.length > 0, 'index.html debe contener scripts inline');
inlineScripts.forEach((source, index) => new vm.Script(source, { filename: `index.inline.${index + 1}.js` }));

assert.match(migration88, /IF NOT public\\.is_admin\\(\\)/, '_deliver debe exigir administrador');
assert.match(migration88, /renovar_suscripcion_perfil/, 'La migración debe proteger las renovaciones');
assert.match(migration88, /pendiente_autorizacion/, 'Las renovaciones deben esperar autorización');
assert.match(migration88, /order_id <> p_order/, 'La aprobación de crédito no debe contar dos veces la reserva');
assert.match(migration88, /estado = ''reservado''/, 'Cancelar una renovación no debe liberar perfiles ya vendidos');

assert.match(migration89, /my_reseller_clients_v2/, 'Debe existir el RPC seguro del portal');
assert.match(migration89, /REVOKE ALL ON FUNCTION public\\.my_reseller_clients\\(\\) FROM PUBLIC, anon, authenticated/, 'Debe revocarse el RPC histórico inseguro');

assert.match(html, /my_reseller_clients_v2/);
assert.match(html, /fecha_compra/);
assert.match(html, /pago_zeny_pendiente_autorizacion/);
assert.match(html, /renovacion_pendiente_autorizacion/);
assert.doesNotMatch(html, /Servicio activado al instante|liberará automáticamente/);

assert.match(admin, /Pago verificado · Autorizar entrega/);
assert.match(admin, /pendiente de autorización manual de entrega/);

const zenyStart = notify.indexOf("case 'pago_zeny_pendiente_autorizacion'");
const renewalStart = notify.indexOf("case 'renovacion_pendiente_autorizacion'");
const demoStart = notify.indexOf("case 'solicitud_demo'", renewalStart);
assert.ok(zenyStart >= 0 && renewalStart > zenyStart && demoStart > renewalStart);
const safeNotices = notify.slice(zenyStart, demoStart);
assert.doesNotMatch(safeNotices, /correo_cuenta|clave_cuenta|pin_perfil|Credenciales Entregadas|entregado automáticamente/i);

console.log('Manual-approval safety checks passed.');
