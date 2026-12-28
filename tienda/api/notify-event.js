// API centralizada para recepción de eventos y despacho de notificaciones a Telegram & Push
import { sendAll, EVENT_TAGS, tagMessage } from './_notify.js';

export default async function handler(req, res) {
  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Método no permitido' });
  }

  const { type, data } = req.body || {};
  if (!type || !data) {
    return res.status(400).json({ error: 'Faltan parámetros type o data' });
  }

  const escHtml = str => String(str || '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  const cleanPhone = String(data.telefono || data.phone || data.whatsapp || '').replace(/\D/g, '');
  const waLink = cleanPhone ? `https://wa.me/${cleanPhone.startsWith('58') ? cleanPhone : (cleanPhone.startsWith('0') ? '58' + cleanPhone.slice(1) : '58' + cleanPhone)}` : '';
  const siteUrl = (process.env.NEXT_PUBLIC_SITE_URL || process.env.SITE_URL || (process.env.VERCEL_PROJECT_PRODUCTION_URL ? `https://${process.env.VERCEL_PROJECT_PRODUCTION_URL}` : 'https://www.gregoryizquierdo.xyz')).replace(/\/+$/, '');

  let plainMsg = '';
  let htmlMsg = '';
  let kind = type;

  switch (type) {
    // 1. COMPRA DE ALGUN SERVICIO
    case 'compra_servicio': {
      const prod = escHtml(data.producto || data.servicio || 'Servicio Digital');
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const correo = escHtml(data.correo || data.email || 'No especificado');
      const usd = Number(data.total_usd || data.monto_usd || 0).toFixed(2);
      const bs = data.total_bs ? Number(data.total_bs).toLocaleString('es-VE', { minimumFractionDigits: 2 }) : '';
      const metodo = escHtml(data.metodo || 'Pago Móvil');
      const ref = escHtml(data.referencia || 'N/A');
      const datosAct = escHtml(data.datos_activacion || data.datos_recarga || '');

      plainMsg = `🛒 ¡NUEVA COMPRA! ${prod} - $${usd} USD. Cliente: ${nom} (${cleanPhone}). Ref: ${ref}${datosAct ? ` [Dato: ${datosAct}]` : ''}`;
      htmlMsg = `🛒 <b>¡NUEVA COMPRA DE SERVICIO!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👤 <b>Cliente:</b> ${nom}
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
✉️ <b>Correo:</b> <code>${correo}</code>
📦 <b>Servicio:</b> <b>${prod}</b>
${datosAct ? `📝 <b>Datos / Activación:</b> <code>${datosAct}</code>\n` : ''}💵 <b>Total:</b> <b>$${usd} USD</b>${bs ? ` (Bs. ${bs})` : ''}
💳 <b>Método:</b> ${metodo}
🔢 <b>Referencia:</b> <code>${ref}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Ver pedido en Panel Admin</a>`;
      break;
    }

    // 2. SOLICITUD DE RECARGA DE BILLETERA ZENY
    case 'recarga_zeny': {
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const usd = Number(data.monto_usd || 0).toFixed(2);
      const bs = data.monto_bs ? Number(data.monto_bs).toLocaleString('es-VE', { minimumFractionDigits: 2 }) : '';
      const metodo = escHtml(data.metodo || 'Pago Móvil');
      const ref = escHtml(data.referencia || 'N/A');

      plainMsg = `💰 ¡SOLICITUD RECARGA ZENY! $${usd} USD. Cliente: ${nom} (${cleanPhone}). Ref: ${ref}`;
      htmlMsg = `💰 <b>¡SOLICITUD DE RECARGA BILLETERA ZENY!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👤 <b>Cliente:</b> ${nom}
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
💵 <b>Monto a Acreditar:</b> <b>$${usd} USD</b>${bs ? ` (Bs. ${bs})` : ''}
💳 <b>Forma de Pago:</b> ${metodo}
🔢 <b>Comprobante / Ref:</b> <code>${ref}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Revisar y Aprobar en Billetera Zeny</a>`;
      break;
    }

    // 3. SOLICITUD DE COMPRA DE USDT (MESA DE CAMBIO)
    case 'compra_usdt': {
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const usdt = Number(data.monto_usdt || data.usdt || 0).toFixed(2);
      const bs = data.total_bs ? Number(data.total_bs).toLocaleString('es-VE', { minimumFractionDigits: 2 }) : '';
      const tasa = data.tasa ? Number(data.tasa).toFixed(2) : '';
      const destTipo = data.destino_tipo === 'binance_email' ? 'Correo Binance' : 'ID Binance Pay';
      const destVal = escHtml(data.destino_valor || 'No especificado');
      const ref = escHtml(data.referencia || 'N/A');

      plainMsg = `💱 ¡SOLICITUD MESA DE CAMBIO! $${usdt} USDT. Destino: ${destVal}. Cliente: ${nom} (${cleanPhone}).`;
      htmlMsg = `💱 <b>¡NUEVA SOLICITUD DE USDT (MESA DE CAMBIO)!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👤 <b>Cliente:</b> ${nom}
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
💵 <b>Monto USDT:</b> <b>$${usdt} USDT</b>
🇻🇪 <b>Total a Recibir:</b> <b>Bs. ${bs}</b> ${tasa ? `(Tasa: ${tasa})` : ''}
🆔 <b>Destino (${destTipo}):</b> <code>${destVal}</code>
🔢 <b>Referencia Pago Móvil:</b> <code>${ref}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Conciliar Abono en Mesa de Cambio</a>`;
      break;
    }

    // 4. REPORTE DE FALLAS (INCIDENCIAS)
    case 'reporte_falla': {
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const srv = escHtml(data.servicio || data.producto || 'Servicio Digital');
      const desc = escHtml(data.descripcion || data.detalle || 'Falla reportada por el cliente');
      const motivo = escHtml(data.motivo || 'Incidencia Técnica');

      plainMsg = `⚠️ ¡REPORTE DE FALLA! Servicio: ${srv}. Cliente: ${nom} (${cleanPhone}). Detalle: ${desc}`;
      htmlMsg = `⚠️ <b>¡REPORTE DE FALLA / INCIDENCIA!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👤 <b>Cliente:</b> ${nom}
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
📦 <b>Servicio Afectado:</b> <b>${srv}</b>
🏷️ <b>Tipo de Falla:</b> ${motivo}
📝 <b>Descripción del Problema:</b>
<i>"${desc}"</i>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 ${waLink ? `<a href="${waLink}?text=${encodeURIComponent(`Hola ${nom}! 👋 Recibimos tu reporte de soporte sobre ${srv}. Ya lo estamos revisando.`)}">Contactar al cliente por WhatsApp</a>` : '<a href="${siteUrl}/#admin">Ver en Incidencias</a>'}`;
      break;
    }

    // 5. LISTADO DE VENCIMIENTOS DEL DÍA (CLIENTES Y CUENTAS MADRE)
    case 'vencimientos_resumen': {
      const fecha = escHtml(data.fecha || new Date().toISOString().slice(0, 10));
      const totCli = data.total_clientes || 0;
      const totMad = data.total_madres || 0;
      const listCli = (data.clientes || []).map(c => `• 👤 <b>[${escHtml(c.plataforma || 'Servicio')}]</b> ${escHtml(c.perfil || '')} (${escHtml(c.correo || '')}) - ${escHtml(c.cliente || 'Cliente')}${c.telefono ? ` 📱 <a href="https://wa.me/${c.telefono.replace(/\D/g,'')}">${c.telefono}</a>` : ''}`).join('\n') || '<i>No hay perfiles de clientes por vencer hoy.</i>';
      const listMad = (data.madres || []).map(m => `• 🔑 <b>[${escHtml(m.plataforma || 'Cuenta')}]</b> <code>${escHtml(m.correo || '')}</code> (Perfiles: ${m.perfiles_activos || 0})`).join('\n') || '<i>No hay cuentas madre por vencer hoy.</i>';

      plainMsg = `📅 VENCIMIENTOS DE HOY (${fecha}): ${totCli} clientes y ${totMad} cuentas madre.`;
      htmlMsg = `📅 <b>CONTROL DE VENCIMIENTOS - HOY (${fecha})</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👤 <b>CLIENTES / PERFILES POR VENCER (${totCli}):</b>
${listCli}

🔑 <b>CUENTAS MADRE POR VENCER (${totMad}):</b>
${listMad}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📊 <b>Total a gestionar hoy:</b> ${totCli} clientes · ${totMad} cuentas madre.
👉 <a href="${siteUrl}/#admin">Abrir Calendario de Vencimientos</a>`;
      break;
    }

    // 6. CUANDO SE REGISTRA UN NUEVO CLIENTE AL PORTAL
    case 'nuevo_cliente': {
      const nom = escHtml(data.nombre || 'Nuevo Usuario');
      const correo = escHtml(data.email || data.correo || 'No indicado');
      const tel = escHtml(data.telefono || 'No indicado');

      plainMsg = `👤 ¡NUEVO CLIENTE REGISTRADO! ${nom} (${tel}) - ${correo}`;
      htmlMsg = `👤 <b>¡NUEVO CLIENTE REGISTRADO AL PORTAL!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👤 <b>Nombre y Apellido:</b> ${nom}
✉️ <b>Correo Electrónico:</b> <code>${correo}</code>
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : tel}
💳 <b>Tarjeta Digital Zeny:</b> Asignada y lista para compras
📅 <b>Fecha de Alta:</b> ${new Date().toLocaleDateString('es-VE')}
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Ver en Directorio de Clientes</a>`;
      break;
    }

    // 7. SOLICITUD DE CAMBIO DE CLIENTE A REVENDEDOR
    case 'solicitud_revendedor': {
      const nom = escHtml(data.nombre || data.cliente || 'Cliente');
      const correo = escHtml(data.email || 'No indicado');
      const ped = data.pedidos_previos || 0;
      const notas = escHtml(data.notas || data.mensaje || 'Desea acceder a catálogo de mayorista / revendedor');

      plainMsg = `🎖️ ¡SOLICITUD DE REVENDEDOR! ${nom} (${cleanPhone}). Pedidos: ${ped}. Notas: ${notas}`;
      htmlMsg = `🎖️ <b>¡SOLICITUD DE CAMBIO A REVENDEDOR!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👤 <b>Cliente:</b> ${nom}
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
✉️ <b>Correo:</b> <code>${correo}</code>
🛍️ <b>Historial de Compras:</b> ${ped} pedidos previos
📝 <b>Propuesta / Volumen Estimado:</b>
<i>"${notas}"</i>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 ${waLink ? `<a href="${waLink}?text=${encodeURIComponent(`Hola ${nom}! 👋 Recibimos tu solicitud para ser Revendedor Oficial de Emprendimiento Gregory. Cuéntanos sobre tus requerimientos.`)}">Contactar por WhatsApp</a>` : '<a href="${siteUrl}/#admin">Ver en Clientes</a>'}`;
      break;
    }

    // 8. SOLICITUD DE ACTIVACION DE FRANQUICIA
    case 'solicitud_franquicia': {
      const biz = escHtml(data.negocio || data.businessName || 'Nueva Franquicia');
      const owner = escHtml(data.titular || data.ownerName || 'Titular');
      const correo = escHtml(data.email || 'No indicado');
      const tg = escHtml(data.telegramUser || 'No indicado');
      const notas = escHtml(data.notes || 'Ninguna');

      plainMsg = `🏢 ¡NUEVA SOLICITUD DE FRANQUICIA! ${biz} - ${owner} (${cleanPhone})`;
      htmlMsg = `🏢 <b>¡NUEVA SOLICITUD DE FRANQUICIA SAAS!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🏢 <b>Nombre del Negocio:</b> <b>${biz}</b>
👤 <b>Titular:</b> ${owner}
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
✉️ <b>Correo:</b> <code>${correo}</code>
✈️ <b>Telegram:</b> @${tg.replace(/^@/, '')}
📝 <b>Experiencia / Planes:</b>
<i>"${notas}"</i>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 ${waLink ? `<a href="${waLink}?text=${encodeURIComponent(`Hola ${owner}! 👋 Te escribe Gregory Izquierdo respecto a tu solicitud para la franquicia ${biz}.`)}">Contactar por WhatsApp</a>` : '<a href="${siteUrl}/#admin">Ver en Franquicias</a>'}`;
      break;
    }

    // 9. SOLICITUD DE TAQUILLA PARA RECARGAS TELEFONICAS
    case 'solicitud_taquilla': {
      const punto = escHtml(data.nombre_punto || data.punto || 'Punto de Venta');
      const titular = escHtml(data.titular || 'Titular');
      const ubicacion = escHtml(data.ubicacion || data.ciudad || 'No especificada');
      const user247 = escHtml(data.usuario_247 || 'Por asignar');
      const canon = Number(data.canon_usd || 10).toFixed(2);

      plainMsg = `📱 ¡NUEVA TAQUILLA RECARGAS247! ${punto} - ${titular} (${cleanPhone}). Canon: $${canon}`;
      htmlMsg = `📱 <b>¡NUEVA SOLICITUD / ALTA DE DISTRIBUIDOR DE RECARGAS!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🏪 <b>Punto de Venta:</b> <b>${punto}</b>
👤 <b>Titular:</b> ${titular}
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
📍 <b>Ubicación:</b> ${ubicacion}
💼 <b>Usuario Recargas247:</b> <code>${user247}</code>
💵 <b>Canon Mensual Acordado:</b> <b>$${canon} USD</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Gestionar en Red de Distribuidores</a>`;
      break;
    }

    // 10. RENOVACION DE SUSCRIPCION (MISMAS CREDENCIALES)
    case 'renovacion_suscripcion': {
      const nom = escHtml(data.cliente || 'Cliente');
      const srv = escHtml(data.servicio || 'Servicio Digital');
      const prof = escHtml(data.perfil || 'Perfil 1');
      const rev = escHtml(data.revendedor || 'Directo');
      const usd = Number(data.monto_usd || 0).toFixed(2);
      const met = escHtml(data.metodo || 'Zeny');
      const nv = escHtml(data.nuevo_vencimiento || '');

      plainMsg = `🔄 ¡RENOVACIÓN (+30d)! ${srv} (${prof}) - $${usd} USD. Cliente: ${nom}. Revendedor: ${rev}`;
      htmlMsg = `🔄 <b>¡RENOVACIÓN DE SUSCRIPCIÓN (+30 DÍAS)!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👤 <b>Cliente:</b> ${nom}
🤝 <b>Gestionado por:</b> ${rev}
📦 <b>Servicio:</b> <b>${srv}</b> (Perfil: <code>${prof}</code>)
💵 <b>Monto:</b> <b>$${usd} USD</b>
💳 <b>Método:</b> ${met}
📅 <b>Nuevo Vencimiento:</b> <code>${nv}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Ver en Panel Admin</a>`;
      break;
    }

    // 11. PAGO DE CREDITO / CUENTA POR PAGAR DE REVENDEDOR
    case 'pago_credito_revendedor': {
      const rev = escHtml(data.revendedor || 'Revendedor');
      const nom = escHtml(data.cliente || 'Cliente');
      const srv = escHtml(data.servicio || 'Servicio Digital');
      const usd = Number(data.monto_usd || 0).toFixed(2);
      const met = escHtml(data.metodo || 'Zeny');
      const ref = escHtml(data.referencia || 'Pago directo');

      plainMsg = `💳 ¡PAGO DE CRÉDITO DE REVENDEDOR! ${rev} pagó $${usd} USD (${srv} - ${nom}). Ref: ${ref}`;
      htmlMsg = `💳 <b>¡PAGO DE CRÉDITO MAYORISTA RECIBIDO!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🤝 <b>Revendedor:</b> ${rev}
👤 <b>Cliente Asociado:</b> ${nom}
📦 <b>Servicio:</b> <b>${srv}</b>
💵 <b>Monto Abonado:</b> <b>$${usd} USD</b>
💳 <b>Método:</b> ${met}
🔢 <b>Referencia:</b> <code>${ref}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Conciliar en Cuentas por Cobrar</a>`;
      break;
    }

    // 12. ALERTA DE STOCK AGOTADO EN PRODUCTO
    case 'stock_agotado': {
      const prod = escHtml(data.producto || data.nombre || 'Producto Digital');
      const tipo = escHtml(data.tipo || 'Servicio');

      plainMsg = `🚨 ¡STOCK AGOTADO! ${prod} (${tipo}) se quedó sin disponibilidad en inventario.`;
      htmlMsg = `🚨 <b>¡ALERTA DE INVENTARIO: STOCK AGOTADO!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 <b>Producto Agotado:</b> <b>${prod}</b>
🏷️ <b>Categoría / Tipo:</b> ${tipo}
⚠️ <b>Disponibilidad:</b> 0 unidades en inventario
💡 <i>Por favor recarga cuentas madre o nuevos perfiles para reanudar entregas automáticas sin pausas.</i>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Recargar Stock en Panel Admin</a>`;
      break;
    }

    // 13. ENTREGA AUTOMÁTICA DE PEDIDO (PAGO MÓVIL BDV / BNC)
    case 'pedido_entregado_auto': {
      const orderId = escHtml(data.order_id ? data.order_id.slice(0, 8) : 'N/A');
      const ref = escHtml(data.referencia || 'N/A');
      const banco = escHtml(data.banco || 'BDV');
      const usd = Number(data.monto_usd || data.total_usd || 0).toFixed(2);
      const bs = data.monto_bs ? Number(data.monto_bs).toLocaleString('es-VE', { minimumFractionDigits: 2 }) : '';
      const prod = escHtml(data.producto || 'Suscripción Digital');
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const rol = data.es_revendedor ? 'Revendedor' : 'Cliente';
      const correo = escHtml(data.correo_cuenta || 'Ver en panel');
      const clave = escHtml(data.clave_cuenta || 'Ver en panel');
      const perfil = escHtml(data.nombre_perfil || data.perfil || '');
      const pin = escHtml(data.pin_perfil || data.pin || '');
      const hora = escHtml(data.hora || new Date().toLocaleTimeString('es-VE'));

      plainMsg = `⚡ ¡ENTREGA AUTOMÁTICA ${banco}! #${orderId} - ${prod} entregado a ${nom} (${rol}). Ref: ${ref}`;
      htmlMsg = `⚡ <b>¡ENTREGA AUTOMÁTICA DE PEDIDO (${banco})!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
📦 <b>Pedido:</b> <code>#${orderId}</code>
🏦 <b>Banco Receptor:</b> <b>${banco}</b>
🔢 <b>Referencia:</b> <code>${ref}</code>
💵 <b>Monto:</b> ${bs ? `Bs. ${bs} ` : ''}($${usd} USD)
⏰ <b>Hora Transacción:</b> ${hora}
👤 <b>Destinatario:</b> ${nom} (<b>${rol}</b>)
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
📺 <b>Producto:</b> <b>${prod}</b>

🔑 <b>Credenciales Entregadas:</b>
📧 <b>Correo:</b> <code>${correo}</code>
🔑 <b>Clave:</b> <code>${clave}</code>
${perfil ? `👤 <b>Perfil:</b> <code>${perfil}</code>\n` : ''}${pin ? `🔒 <b>PIN:</b> <code>${pin}</code>\n` : ''}
📝 <b>Mensaje de Confirmación al Cliente:</b>
<code>¡Hola ${nom}! 🎉 Confirmamos tu pago de ${prod}. Tus credenciales ya están activas: Usuario: ${correo} | Clave: ${clave}${perfil ? ` | Perfil: ${perfil}` : ''}${pin ? ` | PIN: ${pin}` : ''}. ¡Gracias por preferirnos!</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin">Ver en Panel Admin</a>`;
      break;
    }

    // Pago Zeny: solo aviso administrativo, sin credenciales ni entrega automática.
    case 'pago_zeny_pendiente_autorizacion':
    case 'despacho_automatico_zeny': {
      const operacion = escHtml(data.operacion || 'Compra con Zeny');
      const prod = escHtml(data.producto || data.servicio || 'Servicio Digital');
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const usd = Number(data.total_usd || data.monto_usd || 0).toFixed(2);
      const ordId = escHtml(data.order_id ? String(data.order_id).slice(0, 8) : 'N/D');
      plainMsg = 'PAGO ZENY REGISTRADO — PENDIENTE DE AUTORIZACIÓN. Pedido #' + ordId + ', ' + prod + ', cliente ' + nom + ', 
      const operacion = escHtml(data.operacion || data.tipo_operacion || 'Compra Instantánea');
      const prod = escHtml(data.producto || data.servicio || 'Suscripción Digital');
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const correo = escHtml(data.correo || data.email || 'No especificado');
      const rol = data.es_revendedor ? 'Revendedor Oficial' : 'Cliente Directo';
      const usd = Number(data.total_usd || data.monto_usd || 0).toFixed(2);
      const saldoRestante = Number(data.saldo_restante != null ? data.saldo_restante : (data.zeny_balance || 0)).toFixed(2);
      const perfil = escHtml(data.perfil || data.nombre_perfil || '');
      const pin = escHtml(data.pin || '');
      const cuentaMadre = escHtml(data.cuenta_madre || data.correo_cuenta || '');
      const vencimiento = escHtml(data.nuevo_vencimiento || data.vence || '');
      const ordId = escHtml(data.order_id ? String(data.order_id).slice(0, 8) : 'OK');
      const datosAct = escHtml(data.datos_activacion || '');

      plainMsg = `⚡ ¡DESPACHO AUTOMÁTICO ZENY! [${operacion}] ${prod} - $${usd} USD. Destinatario: ${nom} (${rol}). Saldo rest: $${saldoRestante} ZP.`;
      htmlMsg = `⚡ <b>¡DESPACHO AUTOMÁTICO CON BILLETERA ZENY!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🏷️ <b>Operación:</b> <b>${operacion}</b>
👤 <b>Destinatario:</b> <b>${nom}</b> (<b>${rol}</b>)
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
✉️ <b>Correo:</b> <code>${correo}</code>
📺 <b>Servicio / Producto:</b> <b>${prod}</b>
${perfil ? `👤 <b>Perfil:</b> <code>${perfil}</code>\n` : ''}${pin ? `🔒 <b>PIN:</b> <code>${pin}</code>\n` : ''}${cuentaMadre ? `📧 <b>Cuenta:</b> <code>${cuentaMadre}</code>\n` : ''}${vencimiento ? `📅 <b>Vencimiento (+30d):</b> <code>${vencimiento}</code>\n` : ''}${datosAct ? `📝 <b>Datos:</b> <code>${datosAct}</code>\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
💰 <b>Monto Descontado:</b> <b>$${usd} ZP (USD)</b>
💳 <b>Saldo Zeny Restante:</b> <b>$${saldoRestante} ZP</b>
🆔 <b>Pedido ID:</b> <code>#${ordId}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ <i>Despachado y entregado automáticamente. 0 segundos sin conciliación manual.</i>
👉 <a href="${siteUrl}/#admin">Ver en Panel Admin</a>`;
      break;
    }

    // 10. SOLICITUD DE DEMO (APK / PERFIL) POR REVENDEDOR
    case 'solicitud_demo': {
      const rvdNom = escHtml(data.vendedor_nombre || 'Revendedor');
      const cliNom = escHtml(data.cliente_nombre || 'Cliente');
      const srv = escHtml(data.servicio_nombre || 'Servicio');
      const tipoLabel = data.tipo === 'apk' ? '📱 Aplicación APK' : '📺 Perfil / Pantalla';
      const dur = `${Number(data.duracion_valor || 24)} ${escHtml(data.duracion_unidad || 'horas')}`;
      const notas = escHtml(data.notas || '');

      plainMsg = `🎁 ¡SOLICITUD DE DEMO! ${rvdNom} pide ${srv} (${dur}) para ${cliNom}.`;
      htmlMsg = `🎁 <b>¡NUEVA SOLICITUD DE DEMO!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🤝 <b>Revendedor:</b> <b>${rvdNom}</b>
👤 <b>Cliente:</b> <b>${cliNom}</b>
📱 <b>WhatsApp Cliente:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
🏷️ <b>Tipo:</b> ${tipoLabel}
📦 <b>Servicio:</b> <b>${srv}</b>
⏱️ <b>Duración Solicitada:</b> <b>${dur}</b>
${notas ? `📝 <b>Notas:</b> ${notas}\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin/demos">Aprobar y entregar Demo en Panel Admin</a>`;
      break;
    }

    default: {
      plainMsg = `🔔 Aviso: ${JSON.stringify(data).slice(0, 200)}`;
      htmlMsg = `🔔 <b>AVISO DEL SISTEMA</b><br><code>${escHtml(JSON.stringify(data, null, 2))}</code>`;
      break;
    }
  }

  try {
    const botKey = 'milos';
    const tagKey = EVENT_TAGS[type] ? type : 'aviso';
    htmlMsg = tagMessage(tagKey, htmlMsg, true);
    plainMsg = tagMessage(tagKey, plainMsg, false);
    const resNotify = await sendAll(kind, plainMsg, htmlMsg, null, botKey);
    return res.json({ ok: true, bot: botKey, ...resNotify });
  } catch (err) {
    console.error('Error enviando notificación Telegram/Push:', err);
    return res.status(500).json({ error: err.message });
  }
}
 + usd + ' USD.';
      htmlMsg = '<b>💳 PAGO ZENY REGISTRADO — PENDIENTE DE AUTORIZACIÓN</b>\n' +
        '━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n' +
        '🏷️ <b>Operación:</b> ' + operacion + '\n' +
        '🆔 <b>Pedido:</b> <code>#' + ordId + '</code>\n' +
        '👤 <b>Cliente:</b> ' + nom + '\n' +
        '📺 <b>Servicio:</b> ' + prod + '\n' +
        '💵 <b>Monto:</b> 
      const operacion = escHtml(data.operacion || data.tipo_operacion || 'Compra Instantánea');
      const prod = escHtml(data.producto || data.servicio || 'Suscripción Digital');
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const correo = escHtml(data.correo || data.email || 'No especificado');
      const rol = data.es_revendedor ? 'Revendedor Oficial' : 'Cliente Directo';
      const usd = Number(data.total_usd || data.monto_usd || 0).toFixed(2);
      const saldoRestante = Number(data.saldo_restante != null ? data.saldo_restante : (data.zeny_balance || 0)).toFixed(2);
      const perfil = escHtml(data.perfil || data.nombre_perfil || '');
      const pin = escHtml(data.pin || '');
      const cuentaMadre = escHtml(data.cuenta_madre || data.correo_cuenta || '');
      const vencimiento = escHtml(data.nuevo_vencimiento || data.vence || '');
      const ordId = escHtml(data.order_id ? String(data.order_id).slice(0, 8) : 'OK');
      const datosAct = escHtml(data.datos_activacion || '');

      plainMsg = `⚡ ¡DESPACHO AUTOMÁTICO ZENY! [${operacion}] ${prod} - $${usd} USD. Destinatario: ${nom} (${rol}). Saldo rest: $${saldoRestante} ZP.`;
      htmlMsg = `⚡ <b>¡DESPACHO AUTOMÁTICO CON BILLETERA ZENY!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🏷️ <b>Operación:</b> <b>${operacion}</b>
👤 <b>Destinatario:</b> <b>${nom}</b> (<b>${rol}</b>)
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
✉️ <b>Correo:</b> <code>${correo}</code>
📺 <b>Servicio / Producto:</b> <b>${prod}</b>
${perfil ? `👤 <b>Perfil:</b> <code>${perfil}</code>\n` : ''}${pin ? `🔒 <b>PIN:</b> <code>${pin}</code>\n` : ''}${cuentaMadre ? `📧 <b>Cuenta:</b> <code>${cuentaMadre}</code>\n` : ''}${vencimiento ? `📅 <b>Vencimiento (+30d):</b> <code>${vencimiento}</code>\n` : ''}${datosAct ? `📝 <b>Datos:</b> <code>${datosAct}</code>\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
💰 <b>Monto Descontado:</b> <b>$${usd} ZP (USD)</b>
💳 <b>Saldo Zeny Restante:</b> <b>$${saldoRestante} ZP</b>
🆔 <b>Pedido ID:</b> <code>#${ordId}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ <i>Despachado y entregado automáticamente. 0 segundos sin conciliación manual.</i>
👉 <a href="${siteUrl}/#admin">Ver en Panel Admin</a>`;
      break;
    }

    // 10. SOLICITUD DE DEMO (APK / PERFIL) POR REVENDEDOR
    case 'solicitud_demo': {
      const rvdNom = escHtml(data.vendedor_nombre || 'Revendedor');
      const cliNom = escHtml(data.cliente_nombre || 'Cliente');
      const srv = escHtml(data.servicio_nombre || 'Servicio');
      const tipoLabel = data.tipo === 'apk' ? '📱 Aplicación APK' : '📺 Perfil / Pantalla';
      const dur = `${Number(data.duracion_valor || 24)} ${escHtml(data.duracion_unidad || 'horas')}`;
      const notas = escHtml(data.notas || '');

      plainMsg = `🎁 ¡SOLICITUD DE DEMO! ${rvdNom} pide ${srv} (${dur}) para ${cliNom}.`;
      htmlMsg = `🎁 <b>¡NUEVA SOLICITUD DE DEMO!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🤝 <b>Revendedor:</b> <b>${rvdNom}</b>
👤 <b>Cliente:</b> <b>${cliNom}</b>
📱 <b>WhatsApp Cliente:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
🏷️ <b>Tipo:</b> ${tipoLabel}
📦 <b>Servicio:</b> <b>${srv}</b>
⏱️ <b>Duración Solicitada:</b> <b>${dur}</b>
${notas ? `📝 <b>Notas:</b> ${notas}\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin/demos">Aprobar y entregar Demo en Panel Admin</a>`;
      break;
    }

    default: {
      plainMsg = `🔔 Aviso: ${JSON.stringify(data).slice(0, 200)}`;
      htmlMsg = `🔔 <b>AVISO DEL SISTEMA</b><br><code>${escHtml(JSON.stringify(data, null, 2))}</code>`;
      break;
    }
  }

  try {
    const botKey = 'milos';
    const tagKey = EVENT_TAGS[type] ? type : 'aviso';
    htmlMsg = tagMessage(tagKey, htmlMsg, true);
    plainMsg = tagMessage(tagKey, plainMsg, false);
    const resNotify = await sendAll(kind, plainMsg, htmlMsg, null, botKey);
    return res.json({ ok: true, bot: botKey, ...resNotify });
  } catch (err) {
    console.error('Error enviando notificación Telegram/Push:', err);
    return res.status(500).json({ error: err.message });
  }
}
 + usd + ' USD\n' +
        '⏳ Saldo reservado. No se entregaron credenciales. Verifica el pedido y autoriza la entrega desde el panel.\n' +
        '<a href="' + siteUrl + '/#admin">Abrir Panel Admin</a>';
      break;
    }

    // Renovaciones de cualquier método: no extender hasta revisión y autorización.
    case 'renovacion_pendiente_autorizacion': {
      const prod = escHtml(data.producto || data.servicio || 'Servicio Digital');
      const nom = escHtml(data.cliente || 'Cliente');
      const metodo = escHtml(data.metodo || 'No indicado');
      const monto = Number(data.total_usd || 0).toFixed(2);
      const orderId = escHtml(data.order_id ? String(data.order_id).slice(0, 8) : 'N/D');
      const actual = escHtml(data.vence_actual || 'No indicado');
      const previsto = escHtml(data.nuevo_vencimiento_pendiente || 'Pendiente');
      plainMsg = 'RENOVACIÓN PENDIENTE DE AUTORIZACIÓN #' + orderId + ': ' + prod + ', ' + nom + ', 
      const operacion = escHtml(data.operacion || data.tipo_operacion || 'Compra Instantánea');
      const prod = escHtml(data.producto || data.servicio || 'Suscripción Digital');
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const correo = escHtml(data.correo || data.email || 'No especificado');
      const rol = data.es_revendedor ? 'Revendedor Oficial' : 'Cliente Directo';
      const usd = Number(data.total_usd || data.monto_usd || 0).toFixed(2);
      const saldoRestante = Number(data.saldo_restante != null ? data.saldo_restante : (data.zeny_balance || 0)).toFixed(2);
      const perfil = escHtml(data.perfil || data.nombre_perfil || '');
      const pin = escHtml(data.pin || '');
      const cuentaMadre = escHtml(data.cuenta_madre || data.correo_cuenta || '');
      const vencimiento = escHtml(data.nuevo_vencimiento || data.vence || '');
      const ordId = escHtml(data.order_id ? String(data.order_id).slice(0, 8) : 'OK');
      const datosAct = escHtml(data.datos_activacion || '');

      plainMsg = `⚡ ¡DESPACHO AUTOMÁTICO ZENY! [${operacion}] ${prod} - $${usd} USD. Destinatario: ${nom} (${rol}). Saldo rest: $${saldoRestante} ZP.`;
      htmlMsg = `⚡ <b>¡DESPACHO AUTOMÁTICO CON BILLETERA ZENY!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🏷️ <b>Operación:</b> <b>${operacion}</b>
👤 <b>Destinatario:</b> <b>${nom}</b> (<b>${rol}</b>)
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
✉️ <b>Correo:</b> <code>${correo}</code>
📺 <b>Servicio / Producto:</b> <b>${prod}</b>
${perfil ? `👤 <b>Perfil:</b> <code>${perfil}</code>\n` : ''}${pin ? `🔒 <b>PIN:</b> <code>${pin}</code>\n` : ''}${cuentaMadre ? `📧 <b>Cuenta:</b> <code>${cuentaMadre}</code>\n` : ''}${vencimiento ? `📅 <b>Vencimiento (+30d):</b> <code>${vencimiento}</code>\n` : ''}${datosAct ? `📝 <b>Datos:</b> <code>${datosAct}</code>\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
💰 <b>Monto Descontado:</b> <b>$${usd} ZP (USD)</b>
💳 <b>Saldo Zeny Restante:</b> <b>$${saldoRestante} ZP</b>
🆔 <b>Pedido ID:</b> <code>#${ordId}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ <i>Despachado y entregado automáticamente. 0 segundos sin conciliación manual.</i>
👉 <a href="${siteUrl}/#admin">Ver en Panel Admin</a>`;
      break;
    }

    // 10. SOLICITUD DE DEMO (APK / PERFIL) POR REVENDEDOR
    case 'solicitud_demo': {
      const rvdNom = escHtml(data.vendedor_nombre || 'Revendedor');
      const cliNom = escHtml(data.cliente_nombre || 'Cliente');
      const srv = escHtml(data.servicio_nombre || 'Servicio');
      const tipoLabel = data.tipo === 'apk' ? '📱 Aplicación APK' : '📺 Perfil / Pantalla';
      const dur = `${Number(data.duracion_valor || 24)} ${escHtml(data.duracion_unidad || 'horas')}`;
      const notas = escHtml(data.notas || '');

      plainMsg = `🎁 ¡SOLICITUD DE DEMO! ${rvdNom} pide ${srv} (${dur}) para ${cliNom}.`;
      htmlMsg = `🎁 <b>¡NUEVA SOLICITUD DE DEMO!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🤝 <b>Revendedor:</b> <b>${rvdNom}</b>
👤 <b>Cliente:</b> <b>${cliNom}</b>
📱 <b>WhatsApp Cliente:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
🏷️ <b>Tipo:</b> ${tipoLabel}
📦 <b>Servicio:</b> <b>${srv}</b>
⏱️ <b>Duración Solicitada:</b> <b>${dur}</b>
${notas ? `📝 <b>Notas:</b> ${notas}\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin/demos">Aprobar y entregar Demo en Panel Admin</a>`;
      break;
    }

    default: {
      plainMsg = `🔔 Aviso: ${JSON.stringify(data).slice(0, 200)}`;
      htmlMsg = `🔔 <b>AVISO DEL SISTEMA</b><br><code>${escHtml(JSON.stringify(data, null, 2))}</code>`;
      break;
    }
  }

  try {
    const botKey = 'milos';
    const tagKey = EVENT_TAGS[type] ? type : 'aviso';
    htmlMsg = tagMessage(tagKey, htmlMsg, true);
    plainMsg = tagMessage(tagKey, plainMsg, false);
    const resNotify = await sendAll(kind, plainMsg, htmlMsg, null, botKey);
    return res.json({ ok: true, bot: botKey, ...resNotify });
  } catch (err) {
    console.error('Error enviando notificación Telegram/Push:', err);
    return res.status(500).json({ error: err.message });
  }
}
 + monto + ' USD, método ' + metodo + '.';
      htmlMsg = '<b>🔄 RENOVACIÓN PENDIENTE DE AUTORIZACIÓN</b>\n' +
        '━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n' +
        '🆔 <b>Pedido:</b> <code>#' + orderId + '</code>\n' +
        '👤 <b>Cliente:</b> ' + nom + '\n' +
        '📺 <b>Servicio:</b> ' + prod + '\n' +
        '💳 <b>Método:</b> ' + metodo + '\n' +
        '💵 <b>Monto:</b> 
      const operacion = escHtml(data.operacion || data.tipo_operacion || 'Compra Instantánea');
      const prod = escHtml(data.producto || data.servicio || 'Suscripción Digital');
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const correo = escHtml(data.correo || data.email || 'No especificado');
      const rol = data.es_revendedor ? 'Revendedor Oficial' : 'Cliente Directo';
      const usd = Number(data.total_usd || data.monto_usd || 0).toFixed(2);
      const saldoRestante = Number(data.saldo_restante != null ? data.saldo_restante : (data.zeny_balance || 0)).toFixed(2);
      const perfil = escHtml(data.perfil || data.nombre_perfil || '');
      const pin = escHtml(data.pin || '');
      const cuentaMadre = escHtml(data.cuenta_madre || data.correo_cuenta || '');
      const vencimiento = escHtml(data.nuevo_vencimiento || data.vence || '');
      const ordId = escHtml(data.order_id ? String(data.order_id).slice(0, 8) : 'OK');
      const datosAct = escHtml(data.datos_activacion || '');

      plainMsg = `⚡ ¡DESPACHO AUTOMÁTICO ZENY! [${operacion}] ${prod} - $${usd} USD. Destinatario: ${nom} (${rol}). Saldo rest: $${saldoRestante} ZP.`;
      htmlMsg = `⚡ <b>¡DESPACHO AUTOMÁTICO CON BILLETERA ZENY!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🏷️ <b>Operación:</b> <b>${operacion}</b>
👤 <b>Destinatario:</b> <b>${nom}</b> (<b>${rol}</b>)
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
✉️ <b>Correo:</b> <code>${correo}</code>
📺 <b>Servicio / Producto:</b> <b>${prod}</b>
${perfil ? `👤 <b>Perfil:</b> <code>${perfil}</code>\n` : ''}${pin ? `🔒 <b>PIN:</b> <code>${pin}</code>\n` : ''}${cuentaMadre ? `📧 <b>Cuenta:</b> <code>${cuentaMadre}</code>\n` : ''}${vencimiento ? `📅 <b>Vencimiento (+30d):</b> <code>${vencimiento}</code>\n` : ''}${datosAct ? `📝 <b>Datos:</b> <code>${datosAct}</code>\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
💰 <b>Monto Descontado:</b> <b>$${usd} ZP (USD)</b>
💳 <b>Saldo Zeny Restante:</b> <b>$${saldoRestante} ZP</b>
🆔 <b>Pedido ID:</b> <code>#${ordId}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ <i>Despachado y entregado automáticamente. 0 segundos sin conciliación manual.</i>
👉 <a href="${siteUrl}/#admin">Ver en Panel Admin</a>`;
      break;
    }

    // 10. SOLICITUD DE DEMO (APK / PERFIL) POR REVENDEDOR
    case 'solicitud_demo': {
      const rvdNom = escHtml(data.vendedor_nombre || 'Revendedor');
      const cliNom = escHtml(data.cliente_nombre || 'Cliente');
      const srv = escHtml(data.servicio_nombre || 'Servicio');
      const tipoLabel = data.tipo === 'apk' ? '📱 Aplicación APK' : '📺 Perfil / Pantalla';
      const dur = `${Number(data.duracion_valor || 24)} ${escHtml(data.duracion_unidad || 'horas')}`;
      const notas = escHtml(data.notas || '');

      plainMsg = `🎁 ¡SOLICITUD DE DEMO! ${rvdNom} pide ${srv} (${dur}) para ${cliNom}.`;
      htmlMsg = `🎁 <b>¡NUEVA SOLICITUD DE DEMO!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🤝 <b>Revendedor:</b> <b>${rvdNom}</b>
👤 <b>Cliente:</b> <b>${cliNom}</b>
📱 <b>WhatsApp Cliente:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
🏷️ <b>Tipo:</b> ${tipoLabel}
📦 <b>Servicio:</b> <b>${srv}</b>
⏱️ <b>Duración Solicitada:</b> <b>${dur}</b>
${notas ? `📝 <b>Notas:</b> ${notas}\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin/demos">Aprobar y entregar Demo en Panel Admin</a>`;
      break;
    }

    default: {
      plainMsg = `🔔 Aviso: ${JSON.stringify(data).slice(0, 200)}`;
      htmlMsg = `🔔 <b>AVISO DEL SISTEMA</b><br><code>${escHtml(JSON.stringify(data, null, 2))}</code>`;
      break;
    }
  }

  try {
    const botKey = 'milos';
    const tagKey = EVENT_TAGS[type] ? type : 'aviso';
    htmlMsg = tagMessage(tagKey, htmlMsg, true);
    plainMsg = tagMessage(tagKey, plainMsg, false);
    const resNotify = await sendAll(kind, plainMsg, htmlMsg, null, botKey);
    return res.json({ ok: true, bot: botKey, ...resNotify });
  } catch (err) {
    console.error('Error enviando notificación Telegram/Push:', err);
    return res.status(500).json({ error: err.message });
  }
}
 + monto + ' USD\n' +
        '📅 <b>Vencimiento actual:</b> ' + actual + '\n' +
        '🕓 <b>Vencimiento previsto:</b> ' + previsto + '\n' +
        '⏳ El perfil no se ha extendido. Verifica el pago y autoriza la renovación desde el panel.\n' +
        '<a href="' + siteUrl + '/#admin">Abrir Panel Admin</a>';
      break;
    }

      const operacion = escHtml(data.operacion || data.tipo_operacion || 'Compra Instantánea');
      const prod = escHtml(data.producto || data.servicio || 'Suscripción Digital');
      const nom = escHtml(data.cliente || data.nombre || 'Cliente');
      const correo = escHtml(data.correo || data.email || 'No especificado');
      const rol = data.es_revendedor ? 'Revendedor Oficial' : 'Cliente Directo';
      const usd = Number(data.total_usd || data.monto_usd || 0).toFixed(2);
      const saldoRestante = Number(data.saldo_restante != null ? data.saldo_restante : (data.zeny_balance || 0)).toFixed(2);
      const perfil = escHtml(data.perfil || data.nombre_perfil || '');
      const pin = escHtml(data.pin || '');
      const cuentaMadre = escHtml(data.cuenta_madre || data.correo_cuenta || '');
      const vencimiento = escHtml(data.nuevo_vencimiento || data.vence || '');
      const ordId = escHtml(data.order_id ? String(data.order_id).slice(0, 8) : 'OK');
      const datosAct = escHtml(data.datos_activacion || '');

      plainMsg = `⚡ ¡DESPACHO AUTOMÁTICO ZENY! [${operacion}] ${prod} - $${usd} USD. Destinatario: ${nom} (${rol}). Saldo rest: $${saldoRestante} ZP.`;
      htmlMsg = `⚡ <b>¡DESPACHO AUTOMÁTICO CON BILLETERA ZENY!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🏷️ <b>Operación:</b> <b>${operacion}</b>
👤 <b>Destinatario:</b> <b>${nom}</b> (<b>${rol}</b>)
📱 <b>WhatsApp:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
✉️ <b>Correo:</b> <code>${correo}</code>
📺 <b>Servicio / Producto:</b> <b>${prod}</b>
${perfil ? `👤 <b>Perfil:</b> <code>${perfil}</code>\n` : ''}${pin ? `🔒 <b>PIN:</b> <code>${pin}</code>\n` : ''}${cuentaMadre ? `📧 <b>Cuenta:</b> <code>${cuentaMadre}</code>\n` : ''}${vencimiento ? `📅 <b>Vencimiento (+30d):</b> <code>${vencimiento}</code>\n` : ''}${datosAct ? `📝 <b>Datos:</b> <code>${datosAct}</code>\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
💰 <b>Monto Descontado:</b> <b>$${usd} ZP (USD)</b>
💳 <b>Saldo Zeny Restante:</b> <b>$${saldoRestante} ZP</b>
🆔 <b>Pedido ID:</b> <code>#${ordId}</code>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
✅ <i>Despachado y entregado automáticamente. 0 segundos sin conciliación manual.</i>
👉 <a href="${siteUrl}/#admin">Ver en Panel Admin</a>`;
      break;
    }

    // 10. SOLICITUD DE DEMO (APK / PERFIL) POR REVENDEDOR
    case 'solicitud_demo': {
      const rvdNom = escHtml(data.vendedor_nombre || 'Revendedor');
      const cliNom = escHtml(data.cliente_nombre || 'Cliente');
      const srv = escHtml(data.servicio_nombre || 'Servicio');
      const tipoLabel = data.tipo === 'apk' ? '📱 Aplicación APK' : '📺 Perfil / Pantalla';
      const dur = `${Number(data.duracion_valor || 24)} ${escHtml(data.duracion_unidad || 'horas')}`;
      const notas = escHtml(data.notas || '');

      plainMsg = `🎁 ¡SOLICITUD DE DEMO! ${rvdNom} pide ${srv} (${dur}) para ${cliNom}.`;
      htmlMsg = `🎁 <b>¡NUEVA SOLICITUD DE DEMO!</b>
━━━━━━━━━━━━━━━━━━━━━━━━━━━━
🤝 <b>Revendedor:</b> <b>${rvdNom}</b>
👤 <b>Cliente:</b> <b>${cliNom}</b>
📱 <b>WhatsApp Cliente:</b> ${waLink ? `<a href="${waLink}">+${cleanPhone}</a>` : 'No registrado'}
🏷️ <b>Tipo:</b> ${tipoLabel}
📦 <b>Servicio:</b> <b>${srv}</b>
⏱️ <b>Duración Solicitada:</b> <b>${dur}</b>
${notas ? `📝 <b>Notas:</b> ${notas}\n` : ''}━━━━━━━━━━━━━━━━━━━━━━━━━━━━
👉 <a href="${siteUrl}/#admin/demos">Aprobar y entregar Demo en Panel Admin</a>`;
      break;
    }

    default: {
      plainMsg = `🔔 Aviso: ${JSON.stringify(data).slice(0, 200)}`;
      htmlMsg = `🔔 <b>AVISO DEL SISTEMA</b><br><code>${escHtml(JSON.stringify(data, null, 2))}</code>`;
      break;
    }
  }

  try {
    const botKey = 'milos';
    const tagKey = EVENT_TAGS[type] ? type : 'aviso';
    htmlMsg = tagMessage(tagKey, htmlMsg, true);
    plainMsg = tagMessage(tagKey, plainMsg, false);
    const resNotify = await sendAll(kind, plainMsg, htmlMsg, null, botKey);
    return res.json({ ok: true, bot: botKey, ...resNotify });
  } catch (err) {
    console.error('Error enviando notificación Telegram/Push:', err);
    return res.status(500).json({ error: err.message });
  }
}
