// Endpoint para conciliación y liberación automática de pedidos por Pago Móvil (BDV + BNC + Genérico)
// ==============================================================================================
// SEPARACIÓN ESTRICTA DE BOTS DE TELEGRAM:
// 1. Bot Diego (Canal Oficial para Clientes y Revendedores):
//    - Único bot que habla con clientes y revendedores, y les entrega credenciales.
// 2. Bot Julián (@Julian4asistente_bot - Privado de Gregory):
//    - Meramente administrativo, exclusivo para Gregory.
//    - Recibe las notificaciones de Pago Móvil desde MacroDroid y le reporta solo a Gregory.
// ==============================================================================================
import { U, K, sbRest, getSecret, requireUser } from './_lib.js';

const GREGORY_CHAT_ID = '1252102820';

// Bot Julián: Notifica a Gregory en su chat personal
async function notifyGregoryTelegram(text) {
  try {
    const token = (await getSecret('telegram_bdv_bot_token')) || process.env.TELEGRAM_BDV_BOT_TOKEN;
    if (!token) { console.error('TELEGRAM_BDV_BOT_TOKEN no configurado'); return; }
    await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        chat_id: GREGORY_CHAT_ID,
        text: `<b>💳 PAGO / CONCILIACIÓN</b>\n━━━━━━━━━━━━\n${text}`,
        parse_mode: 'HTML'
      })
    });
  } catch (err) {
    console.error('Error enviando notificación a Gregory por Bot Julián:', err);
  }
}

// Bot Milos: Entrega credenciales y avisos oficiales a clientes y revendedores
async function notifyCustomerTelegram(chatId, text) {
  if (!chatId) return;
  try {
    const token = (await getSecret('telegram_milos_bot_token')) || (await getSecret('telegram_token')) || process.env.TELEGRAM_MILOS_BOT_TOKEN || process.env.TELEGRAM_BOT_TOKEN;
    if (!token) { console.error('TELEGRAM_BOT_TOKEN no configurado'); return; }
    await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({
        chat_id: String(chatId),
        text,
        parse_mode: 'HTML'
      })
    });
  } catch (err) {
    console.error('Error enviando credenciales a cliente por Bot Diego:', err);
  }
}

// Emite el comprobante estructurado a Gregory y las credenciales al cliente
async function sendDeliveryReceipt(result, monto, banco, cleanRef, cleanTel, fechaHoraBanco) {
  try {
    const nowStr = new Date().toLocaleString('es-VE', { timeZone: 'America/Caracas' });
    const orderShort = result.order_id ? String(result.order_id).slice(0, 8) : 'OK';
    const cliNom = result.cliente || 'Cliente';
    const cliTel = result.telefono || cleanTel || '';
    const cliRol = result.cliente_rol || (result.es_revendedor ? 'Revendedor Oficial' : 'Cliente Directo');
    const prodNom = result.producto || 'Suscripción Digital';
    const usdVal = Number(result.total_usd || 0).toFixed(2);
    const bsVal = Number(monto || result.monto_bs || 0).toFixed(2);
    const cEmail = result.correo_cuenta || '';
    const cPass = result.clave_cuenta || '';
    const cProf = result.nombre_perfil || '';
    const cPin = result.pin_perfil || '';
    const bancoNombre = banco === 'BNC' ? 'Banco Nacional de Crédito (0191)' : (banco === 'BANESCO' ? 'Banesco (0134)' : (banco === 'MERCANTIL' ? 'Mercantil (0105)' : (banco === 'BANCAMIGA' ? 'Bancamiga (0172)' : 'Banco de Venezuela (0102)')));
    const fhBanco = fechaHoraBanco || nowStr;

    const confirmText = `¡Hola ${cliNom}! 🎉 Confirmamos tu pago de ${prodNom} (${banco} Ref: ${cleanRef}).\n` +
      `Tus credenciales ya están activas:\n` +
      (cEmail ? `📧 Correo: ${cEmail}\n` : '') +
      (cPass ? `🔑 Clave: ${cPass}\n` : '') +
      (cProf ? `👤 Perfil: ${cProf}\n` : '') +
      (cPin ? `🔒 PIN: ${cPin}\n` : '') +
      `¡Que disfrutes tu servicio! ⭐`;

    const msg = `🧾 <b>COMPROBANTE DE CONCILIACIÓN AUTOMÁTICA</b>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `🆔 <b>Nro. de Orden:</b> <code>#${orderShort}</code>\n` +
      `🏦 <b>Banco Involucrado:</b> <b>${bancoNombre}</b>\n` +
      `🔢 <b>Nro. de Referencia:</b> <code>${cleanRef}</code>\n` +
      `💵 <b>Monto Recibido:</b> <b>Bs. ${bsVal}</b> (<b>$${usdVal} USD</b>)\n` +
      `⏰ <b>Fecha y Hora (Banco):</b> ${fhBanco}\n` +
      `🛒 <b>Producto / Servicio:</b> <b>${prodNom}</b>\n` +
      `👤 <b>Usuario Involucrado:</b> <b>${cliNom}</b> [<b>${cliRol}</b>]\n` +
      `📱 <b>Teléfono de Origen:</b> <code>${cleanTel || (cliTel ? String(cliTel).replace(/\D/g, '') : 'No detectado')}</code>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `🔑 <b>Credenciales Entregadas:</b>\n` +
      (cEmail ? `📧 <b>Correo:</b> <code>${cEmail}</code>\n` : '') +
      (cPass ? `🔑 <b>Clave:</b> <code>${cPass}</code>\n` : '') +
      (cProf ? `👤 <b>Perfil:</b> <code>${cProf}</code>\n` : '') +
      (cPin ? `🔒 <b>PIN:</b> <code>${cPin}</code>\n` : '') +
      `\n📝 <b>Mensaje listo para copiar:</b>\n` +
      `<code>${confirmText}</code>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `⚡ <i>Pago validado por coincidencia (margen 24h) y liberado de forma automática en la tienda.</i>`;

    // Si el cliente tiene vinculado su Telegram, entregarle sus credenciales de inmediato por Bot Diego
    if (result.telegram_chat_id) {
      const clientMsg = `🎉 <b>¡PAGO VERIFICADO CON ÉXITO (${banco})!</b>\n\n` +
        `Tu compra de <b>${prodNom}</b> ha sido validada y entregada al instante.\n\n` +
        `📱 <b>Datos de acceso activados:</b>\n` +
        (cEmail ? `📧 <b>Correo:</b> <code>${cEmail}</code>\n` : '') +
        (cPass ? `🔑 <b>Clave:</b> <code>${cPass}</code>\n` : '') +
        (cProf ? `👤 <b>Perfil:</b> <code>${cProf}</code>\n` : '') +
        (cPin ? `🔒 <b>PIN:</b> <code>${cPin}</code>\n` : '') +
        `\n✅ Tus credenciales también quedan respaldadas en <b>Mi Portal</b> en nuestra tienda web.\n\n¡Gracias por preferirnos!`;

      await notifyCustomerTelegram(result.telegram_chat_id, clientMsg);
    }

    await notifyGregoryTelegram(msg);
  } catch (err) {
    console.error('Error generando comprobante de conciliación:', err);
  }
}

// Detecta si una cadena es una variable literal sin expandir de MacroDroid o similar
function isMacroTag(val) {
  if (!val || typeof val !== 'string') return true;
  const s = val.trim();
  if (!s) return true;
  if (/^\[(not|sms)_[a-z0-9_]+\]$/i.test(s)) return true; // e.g. [not_text], [sms_body], [not_title], [not_big_text]
  if (/^\{(notification|sms_body|sms_number|not_text|title|not_title)\}$/i.test(s)) return true;
  return false;
}

// Extrae el mejor texto disponible ignorando etiquetas vacías de automatización
function extractBestText(body = {}, query = {}) {
  const merged = { ...query, ...body };
  const candidates = [
    merged.sms_body,
    merged.sms,
    merged.sms_message,
    merged.sms_text,
    merged.sms_content,
    merged.not_big_text,
    merged.not_text,
    merged.notificacion,
    merged.notification,
    merged.texto,
    merged.text,
    merged.mensaje,
    merged.message,
    merged.cuerpo,
    merged.raw
  ];

  let best = null;
  let hadTags = false;

  for (const c of candidates) {
    if (c != null && typeof c === 'string' && c.trim()) {
      if (isMacroTag(c)) {
        hadTags = true;
      } else if (!best) {
        best = c.trim();
      }
    }
  }

  // Si no se encontró en cuerpo pero hay título con datos bancarios
  if (!best && merged.not_title && !isMacroTag(merged.not_title)) {
    best = String(merged.not_title).trim();
  } else if (best && merged.not_title && !isMacroTag(merged.not_title)) {
    const t = String(merged.not_title).trim();
    if (!best.toLowerCase().includes(t.toLowerCase())) {
      best = `${t}: ${best}`;
    }
  }

  return { text: best, hadTags };
}

// Conversor numérico universal para montos bancarios en Venezuela
function parseAmount(str) {
  if (!str) return null;
  let s = str.trim().replace(/\s/g, '');
  if (s.includes('.') && s.includes(',')) {
    if (s.lastIndexOf(',') > s.lastIndexOf('.')) {
      s = s.replace(/\./g, '').replace(',', '.');
    } else {
      s = s.replace(/,/g, '');
    }
  } else if (s.includes(',')) {
    s = s.replace(',', '.');
  }
  const v = parseFloat(s);
  return !isNaN(v) && v > 0 ? Math.round(v * 100) / 100 : null;
}

// Analizador inteligente de texto de notificación bancaria DUAL (BDV + BNC + Genérico)
function parseBankNotificationText(raw) {
  if (!raw || typeof raw !== 'string') return null;
  const clean = raw.replace(/\r?\n/g, ' ').trim();

  // ==========================================
  // CASO 1: BANCO DE VENEZUELA (BDV)
  // Ejemplo: "Recibiste un PagomovilBDV por Bs. 10,00 del 0424-2809333 Ref: 063082497655 en fecha 04-11-26 hora: 10:17."
  // ==========================================
  if (/Recibiste un PagomovilBDV|PagomovilBDV|Pago\s*m[oó]vil\s*BDV|BDV.*Pago\s*m[oó]vil|Banco\s*de\s*Venezuela|BDVApp/i.test(clean)) {
    const matchMonto = clean.match(/(?:por|monto|de)\s+Bs\.?\s*([\d.,]+)/i) ||
                       clean.match(/Bs\.?\s*([\d.]+,\d{2})/i) ||
                       clean.match(/Bs\.?\s*([\d.]+)/i) ||
                       clean.match(/(?:bs\.?s?|bol[ií]vares)\.?\s*[:$]?\s*([0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{1,2}))/i);
    const matchRef = clean.match(/Ref:?\s*(\d+)/i) ||
                     clean.match(/(?:ref|referencia|operaci[oó]n)\.?\s*[:#-]?\s*(\d{4,14})\b/i) ||
                     clean.match(/\b(\d{6,14})\b/);
    const matchTel = clean.match(/(?:del|de|telf|telefono)\s*(04\d{2}[-.\s]?\d{7})/i) ||
                     clean.match(/\b(04\d{9})\b/);
    const matchFecha = clean.match(/fecha\s+(\d{2}[-/]\d{2}[-/]\d{2,4})/i);
    const matchHora = clean.match(/hora:?\s*(\d{2}:\d{2})/i);

    const monto = matchMonto ? parseAmount(matchMonto[1]) : null;
    const ref = matchRef ? matchRef[1].trim() : null;
    const telefono = matchTel ? matchTel[1].replace(/[^0-9]/g, '') : null;

    if (monto && ref) {
      return {
        banco: 'BDV',
        ref,
        monto,
        telefono,
        fechaBanco: matchFecha ? matchFecha[1] : null,
        horaBanco: matchHora ? matchHora[1] : null,
        esPagoMovil: true,
        raw: clean
      };
    }
  }

  // ==========================================
  // CASO 2: BANCO NACIONAL DE CRÉDITO (BNC)
  // Ejemplo: "BNC Pago Movil Recibido Bs.1000,00 Telf.0424***9333 Dia:04/11/26-10:26 Ref:906956804 Llamar al..."
  // ==========================================
  if (/BNC\s*Pago\s*M[oó]vil|BNC.*PAGO\s*MOVIL|Banco\s*Nacional\s*de\s*Cr[eé]dito/i.test(clean)) {
    const matchMonto = clean.match(/Recibido\s+Bs\.?\s*([\d.,]+)/i) ||
                       clean.match(/Bs\.?\s*([\d.]+,\d{2})/i) ||
                       clean.match(/Bs\.?\s*([\d.]+)/i);
    const matchRef = clean.match(/Ref:?\s*(\d+)/i) ||
                     clean.match(/\b(\d{6,14})\b/);
    const matchTel = clean.match(/Telf\.?\s*(04\d{2}[*\d]{7,9})/i) ||
                     clean.match(/\b(04\d{2}[*\d]{7,9})\b/);
    const matchFechaHora = clean.match(/Dia:\s*(\d{2}\/\d{2}\/\d{2})-(\d{2}:\d{2})/i);

    const monto = matchMonto ? parseAmount(matchMonto[1]) : null;
    const ref = matchRef ? matchRef[1].trim() : null;
    const telefono = matchTel ? matchTel[1] : null;

    if (monto && ref) {
      return {
        banco: 'BNC',
        ref,
        monto,
        telefono,
        fechaBanco: matchFechaHora ? matchFechaHora[1].replace(/\//g, '-') : null,
        horaBanco: matchFechaHora ? matchFechaHora[2] : null,
        esPagoMovil: true,
        raw: clean
      };
    }
  }

  // ==========================================
  // CASO 3: OTROS BANCOS / GENÉRICO
  // ==========================================
  let detectBanco = 'PAGO_MOVIL';
  if (/banesco/i.test(clean)) detectBanco = 'BANESCO';
  else if (/mercantil/i.test(clean)) detectBanco = 'MERCANTIL';
  else if (/bancamiga/i.test(clean)) detectBanco = 'BANCAMIGA';
  else if (/provincial|bbva/i.test(clean)) detectBanco = 'PROVINCIAL';

  const matchMontoGen = clean.match(/(?:bs\.?s?|bol[ií]vares|monto)\.?\s*[:$]?\s*([0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{1,2}))/i) ||
                        clean.match(/([0-9]{1,3}(?:[.,][0-9]{3})*(?:[.,][0-9]{1,2}))\s*(?:bs\.?s?|bol[ií]vares)/i) ||
                        clean.match(/Bs\.?\s*([\d.,]+)/i);
  const matchRefGen = clean.match(/Ref:?\s*(\d+)/i) ||
                      clean.match(/(?:ref|referencia|operaci[oó]n|op|nro)\.?\s*[:#-]?\s*(\d{4,14})\b/i) ||
                      clean.match(/\b(\d{6,14})\b/);

  const monto = matchMontoGen ? parseAmount(matchMontoGen[1]) : null;
  const ref = matchRefGen ? matchRefGen[1].trim() : null;

  return {
    banco: detectBanco,
    ref,
    monto,
    telefono: null,
    fechaBanco: null,
    horaBanco: null,
    esPagoMovil: !!(ref && monto),
    raw: clean
  };
}

export default async function handler(req, res) {
  // Configuración de CORS
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');
  if (req.method === 'OPTIONS') return res.status(200).end();

  if (req.method === 'GET') {
    return res.status(200).json({
      status: 'active',
      service: 'Pago Móvil Auto-Conciliación (BDV + BNC + Genérico)',
      timestamp: new Date().toISOString()
    });
  }

  if (req.method !== 'POST') {
    return res.status(405).json({ error: 'Método no permitido' });
  }

  try {
    const body = req.body || {};

    // La tienda solo puede solicitar la verificación de su propia orden.
    // El backend obtiene el resultado confiable; nunca acepta credenciales desde body.data.
    if (body.action === 'notify_buffer_match') {
      const session = await requireUser(req, res);
      if (!session) return;
      const orderId = String(body.order_id || '');
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(orderId)) {
        return res.status(400).json({ error: 'Orden inválida' });
      }
      const owned = await sbRest(`orders?id=eq.${encodeURIComponent(orderId)}&select=id,customer_id&limit=1`);
      if (!owned?.length || owned[0].customer_id !== session.user.id) {
        return res.status(404).json({ error: 'Orden no encontrada' });
      }
      const match = await sbRest('rpc/verificar_orden_bdv_buffer', {
        method: 'POST',
        headers: { Authorization: `Bearer ${session.token}` },
        body: JSON.stringify({ p_order_id: orderId })
      });
      if (!match?.matched) return res.status(200).json({ ok: true, matched: false, result: match || null });
      await sendDeliveryReceipt(match, match.monto_bs, match.banco || 'BDV', match.referencia, match.telefono, null);
      return res.status(200).json({ ok: true, matched: true, message: 'Comprobante de conciliación despachado.' });
    }

    // ACCIÓN ADMINISTRATIVA: Liberar perfiles específicos solicitados por Gregory
    if (body.action === 'liberar_perfiles_especificos') {
      const incomingToken = body.secret_token || body.token || (req.headers.authorization || '').replace('Bearer ', '').trim() || req.query?.secret_token;
      const expectedSecret = await getSecret('bdv_webhook_secret');
      if (!expectedSecret || incomingToken !== expectedSecret) {
        return res.status(403).json({ error: 'Acceso no autorizado' });
      }

      const resultados = [];

      // 1. Obtener todas las cuentas madre para filtrar con seguridad en memoria
      const allMothers = await sbRest('mother_accounts?select=id,plataforma,correo&limit=300') || [];
      const mSafardList = allMothers.filter(m => /safard|paramount/i.test(m.correo || '') || /paramount/i.test(m.plataforma || ''));
      const mBirgulList = allMothers.filter(m => /birgul/i.test(m.correo || ''));

      // Buscar perfiles de Paramount específicamente (safard334@mirai.re o por nombre de cliente)
      const targetMotherIds = mSafardList.map(m => m.id);
      let candidateProfiles = [];

      if (targetMotherIds.length) {
        const pList = await sbRest(`profiles_inventory?mother_id=in.(${targetMotherIds.join(',')})&select=id,mother_id,nombre_perfil,pin,estado,inicia,vence,cliente_final,vendedor`) || [];
        candidateProfiles.push(...pList);
      }

      // Si por alguna razón la cuenta madre no coincidió, buscar también por nombre de cliente
      const fallbackProfiles = await sbRest('profiles_inventory?select=id,mother_id,nombre_perfil,pin,estado,inicia,vence,cliente_final,vendedor&limit=1000') || [];
      for (const fp of fallbackProfiles) {
        const cli = (fp.cliente_final || '').toLowerCase();
        const nom = (fp.nombre_perfil || '').toLowerCase();
        if ((cli.includes('carlos') && cli.includes('leon')) || cli.includes('gepe') || nom.includes('gepe')) {
          if (!candidateProfiles.some(cp => cp.id === fp.id)) {
            candidateProfiles.push(fp);
          }
        }
      }

      for (const p of candidateProfiles) {
        const nom = (p.nombre_perfil || '').toLowerCase();
        const cli = (p.cliente_final || '').toLowerCase();
        const motherAcc = allMothers.find(m => m.id === p.mother_id);

        let liberar = false;
        let motivo = '';

        if (nom.includes('5') || (cli.includes('carlos') && cli.includes('leon'))) {
          liberar = true;
          motivo = 'Paramount+ Perfil 5 (Carlos León) - No renueva, liberado para venta';
        } else if (nom.includes('4')) {
          liberar = true;
          motivo = 'Paramount+ Perfil 4 (Gepeto) - No continúa con el servicio, liberado para venta';
        }

        if (liberar) {
          // Liberar perfil en profiles_inventory
          await sbRest(`profiles_inventory?id=eq.${p.id}`, {
            method: 'PATCH',
            body: JSON.stringify({
              estado: 'disponible',
              inicia: null,
              vence: null,
              assigned_customer_id: null,
              cliente_final: null,
              cliente_telefono: null,
              vendedor_id: null,
              vendedor: null,
              no_renueva: false,
              no_renueva_reportado_at: null,
              no_renueva_motivo: null,
              no_renueva_por: null
            })
          });

          // Actualizar órdenes activas vinculadas para cerrarlas
          await sbRest(`orders?profile_id=eq.${p.id}&estado=in.(entregado,pagado)`, {
            method: 'PATCH',
            body: JSON.stringify({
              estado: 'vencido',
              no_renueva: true,
              no_renueva_motivo: motivo
            })
          }).catch(() => {});

          resultados.push({
            profile_id: p.id,
            perfil: p.nombre_perfil,
            cuenta_madre: motherAcc ? `${motherAcc.correo} (${motherAcc.plataforma})` : 'Paramount+',
            cliente_anterior: p.cliente_final || 'Sin nombre',
            motivo,
            estado_nuevo: 'disponible'
          });
        }
      }

      // Notificar a Gregory por Telegram
      if (resultados.length) {
        const resumenTg = `🔓 <b>PERFILES LIBERADOS PARA VENTA INMEDIATA</b>\n` +
          `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
          resultados.map((r, i) => `${i + 1}. <b>${r.perfil}</b> (${r.cuenta_madre})\n   • <i>${r.motivo}</i>\n   • Estado: 🟢 <b>Disponible</b>`).join('\n\n') +
          `\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n✅ <i>Actualizado en inventario y disponible en catálogo.</i>`;
        await notifyGregoryTelegram(resumenTg);
      }

      return res.status(200).json({
        ok: true,
        mothers_paramount: mSafardList,
        mothers_netflix: mBirgulList,
        liberados: resultados.length,
        perfiles: resultados
      });
    }

    // ACCIÓN ADMINISTRATIVA: Restaurar Perfil 1 de Paramount (Gepeto) que no debía liberarse
    if (body.action === 'restaurar_perfil_gepeto_1') {
      const incomingToken = body.secret_token || body.token || (req.headers.authorization || '').replace('Bearer ', '').trim() || req.query?.secret_token;
      const expectedSecret = await getSecret('bdv_webhook_secret');
      if (!expectedSecret || incomingToken !== expectedSecret) {
        return res.status(403).json({ error: 'Acceso no autorizado' });
      }

      const profId = 'db72b0b3-2aa9-40b4-9ae0-1afcf13387a7';
      // Buscar la última orden asociada a este perfil
      const orders = await sbRest(`orders?profile_id=eq.${profId}&order=created_at.desc&limit=5&select=id,customer_id,inicia,vence,estado,vendedor_id,customers(id,nombre,telefono)`) || [];
      const lastOrder = orders[0];

      let vendedorNombre = null;
      if (lastOrder?.vendedor_id) {
        const vendCust = await sbRest(`customers?id=eq.${lastOrder.vendedor_id}&select=nombre`);
        vendedorNombre = vendCust?.[0]?.nombre || null;
      }

      // Restaurar orden a 'entregado'
      if (lastOrder) {
        await sbRest(`orders?id=eq.${lastOrder.id}`, {
          method: 'PATCH',
          body: JSON.stringify({
            estado: 'entregado',
            no_renueva: false,
            no_renueva_motivo: null
          })
        });
      }

      // Restaurar perfil en profiles_inventory
      const restoredData = {
        estado: 'vendido',
        inicia: lastOrder?.inicia || null,
        vence: lastOrder?.vence || null,
        assigned_customer_id: lastOrder?.customer_id || null,
        cliente_final: lastOrder?.customers?.nombre || 'GEPETO',
        cliente_telefono: lastOrder?.customers?.telefono || null,
        vendedor_id: lastOrder?.vendedor_id || null,
        vendedor: vendedorNombre,
        no_renueva: false,
        no_renueva_reportado_at: null,
        no_renueva_motivo: null,
        no_renueva_por: null
      };

      await sbRest(`profiles_inventory?id=eq.${profId}`, {
        method: 'PATCH',
        body: JSON.stringify(restoredData)
      });

      const updatedProfile = await sbRest(`profiles_inventory?id=eq.${profId}&select=*`);

      // Notificar a Gregory por Telegram
      await notifyGregoryTelegram(
        `🛡️ <b>PERFIL 1 PARAMOUNT RESTAURADO</b>\n` +
        `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
        `El Perfil 1 de Gepeto no estaba vencido y ha sido restaurado exitosamente a su cliente.\n` +
        `• <b>Cliente:</b> ${restoredData.cliente_final}\n` +
        `• <b>Vence:</b> ${restoredData.vence || 'Activo'}\n` +
        `• <b>Estado:</b> 🟢 <b>Vendido (Activo)</b>\n` +
        `━━━━━━━━━━━━━━━━━━━━━━━━━━━━`
      );

      return res.status(200).json({
        ok: true,
        restored: true,
        profile: updatedProfile?.[0],
        order: lastOrder
      });
    }

    // ACCIÓN ADMINISTRATIVA: Verificar renovación de Armando / Nelson Bustamante
    if (body.action === 'verificar_armando_nelson') {
      const incomingToken = body.secret_token || body.token || (req.headers.authorization || '').replace('Bearer ', '').trim() || req.query?.secret_token;
      const expectedSecret = await getSecret('bdv_webhook_secret');
      if (!expectedSecret || incomingToken !== expectedSecret) {
        return res.status(403).json({ error: 'Acceso no autorizado' });
      }

      // 1. Buscar a Nelson Bustamante
      const nelson = await sbRest('customers?nombre=ilike.*Nelson*Bustamante*&select=id,nombre,telefono,email,zeny_balance') || [];
      const nelsonId = nelson[0]?.id;

      // 2. Buscar movimientos Zeny de Nelson o de hoy
      const zenyMovs = await sbRest('zeny_ledger?order=created_at.desc&limit=10&select=id,customer_id,tipo,monto,referencia,estado,created_at,customers(nombre)') || [];

      // 3. Buscar perfil de Armando en Disney (gotimotthy675@sclubint.com)
      const disneyMothers = await sbRest('mother_accounts?correo=ilike.*gotimotthy*&select=id,correo,plataforma') || [];
      const dMothId = disneyMothers[0]?.id;
      let armandoProfile = null;
      if (dMothId) {
        const pList = await sbRest(`profiles_inventory?mother_id=eq.${dMothId}&select=id,nombre_perfil,pin,estado,inicia,vence,cliente_final,assigned_customer_id,vendedor`) || [];
        armandoProfile = pList.find(p => (p.cliente_final || '').toLowerCase().includes('armando') || (p.nombre_perfil || '').toLowerCase().includes('armando'));
      }

      // 4. Buscar órdenes recientes de Nelson o de Armando
      let ordersNelson = [];
      if (nelsonId) {
        ordersNelson = await sbRest(`orders?customer_id=eq.${nelsonId}&order=created_at.desc&limit=5&select=id,referencia,total_usd,zeny_aplicado,estado,created_at,vence,products(nombre),profiles_inventory(nombre_perfil,cliente_final)`) || [];
      }

      return res.status(200).json({
        ok: true,
        nelson: nelson[0] || null,
        disney_mother: disneyMothers[0] || null,
        armando_profile: armandoProfile,
        orders_nelson: ordersNelson,
        recent_zeny: zenyMovs
      });
    }

    // 1. Validación de Token Secreto (si la petición no viene del webhook oficial de Telegram)
    const expectedSecret = await getSecret('bdv_webhook_secret');
    const incomingToken = body.secret_token || body.token || (req.headers.authorization || '').replace('Bearer ', '').trim() || req.query?.secret_token;
    const isTelegramWebhook = !!(body.update_id || body.message);

    if (!isTelegramWebhook) {
      if (!expectedSecret) return res.status(503).json({ error: 'Webhook no configurado: falta bdv_webhook_secret' });
      if (incomingToken !== expectedSecret) {
        return res.status(403).json({ error: 'Acceso no autorizado: secret_token inválido' });
      }
    } else {
      const telegramSecret = (await getSecret('telegram_webhook_secret')) || process.env.TELEGRAM_WEBHOOK_SECRET;
      const incomingTelegramSecret = req.headers['x-telegram-bot-api-secret-token'];
      if (!telegramSecret) return res.status(503).json({ error: 'Webhook de Telegram no configurado' });
      if (incomingTelegramSecret !== telegramSecret) return res.status(403).json({ error: 'Webhook de Telegram no autorizado' });
    }

    let ref = body.referenciaBanco || body.referencia || body.ref || null;
    let rawMonto = body.montoBanco != null ? body.montoBanco : body.monto;
    let monto = rawMonto ? parseAmount(String(rawMonto)) : null;
    let telefono = body.telefono || body.telefonoOrigen || null;
    let banco = body.banco || null;
    let parsedInfo = null;

    // 2. Extracción robusta de texto ignorando etiquetas literales [not_text] o [sms_body]
    let { text: rawText, hadTags } = extractBestText(body, req.query);

    // Caso A: Mensaje recibido desde Telegram Webhook (@Julian4asistente_bot)
    if (body.message && body.message.text) {
      rawText = body.message.text;
    }

    // Si no se encontró texto real pero sí etiquetas no expandidas como [not_text]
    if (!rawText && hadTags) {
      const warningHelp = `⚠️ <b>Atención Gregory: Tu teléfono envió la etiqueta vacía <code>[not_text]</code></b>\n\n` +
        `MacroDroid se disparó pero <b>no transmitió el contenido real</b> del mensaje o notificación.\n\n` +
        `🔍 <b>¿Por qué ocurre esto?</b>\n` +
        `1. <b>Si el pago llega por SMS (2661 BDV o BNC):</b> En MacroDroid debes usar <code>[sms_body]</code> (Cuerpo del SMS), ya que <code>[not_text]</code> solo sirve para notificaciones de aplicaciones.\n` +
        `2. <b>Si llega por notificación de la App BDV/BNC:</b> En Android ve a: <i>Ajustes ➔ Aplicaciones ➔ Acceso especial ➔ Acceso a notificaciones</i> y activa <b>MacroDroid</b>.\n` +
        `3. <b>Si pulsaste "Probar acción" en MacroDroid:</b> El botón de prueba manual no contiene texto real. Debe recibirse un SMS o notificación real del banco.\n\n` +
        `💡 <b>Configuración Universal recomendada en MacroDroid (Cuerpo JSON):</b>\n` +
        `<code>{"sms_body": "[sms_body]", "not_text": "[not_text]", "not_big_text": "[not_big_text]"}</code>\n\n` +
        `<i>(Con este JSON el sistema funcionará automáticamente tanto por SMS como por notificación de la App).</i>`;

      await notifyGregoryTelegram(warningHelp);

      return res.status(200).json({
        ok: false,
        error: 'Etiqueta de automatización sin expandir [not_text]',
        solucion: 'Usar [sms_body] para SMS o activar Acceso a Notificaciones en Android para Apps'
      });
    }

    // Analizar el texto bancario si no se enviaron ref o monto estructurados
    if (rawText && (!ref || !monto)) {
      parsedInfo = parseBankNotificationText(rawText);
      if (parsedInfo) {
        if (!ref && parsedInfo.ref) ref = parsedInfo.ref;
        if (!monto && parsedInfo.monto) monto = parsedInfo.monto;
        if (!telefono && parsedInfo.telefono) telefono = parsedInfo.telefono;
        if (parsedInfo.banco) banco = parsedInfo.banco;
      }
    }

    if (!banco) banco = 'BDV';

    // MODO CAPTURA: Envía el texto real capturado al Telegram personal de Gregory para auditoría
    if (rawText && !body.message) {
      await notifyGregoryTelegram(`📲 <b>Notificación ${banco} recibida desde teléfono:</b>\n<code>${rawText}</code>`);
    }

    if (!ref || !monto || isNaN(monto) || monto <= 0) {
      return res.status(200).json({
        ok: true,
        aviso: 'Notificación registrada, pero no contiene referencia o monto de Pago Móvil válido.',
        parsed: { banco, ref, monto, telefono, rawText }
      });
    }

    // Limpiar referencia (solo dígitos)
    const cleanRef = String(ref).replace(/[^0-9]/g, '');
    const cleanTel = telefono ? String(telefono).replace(/[^0-9*]/g, '') : null;

    // 3. Llamar a la función RPC de Supabase para hacer match o buffer
    const result = await sbRest('rpc/conciliar_pedido_bdv', {
      method: 'POST',
      body: JSON.stringify({
        p_ref: cleanRef,
        p_monto: monto,
        p_raw: rawText,
        p_telefono: cleanTel,
        p_banco: banco
      })
    });

    if (result?.matched) {
      // MATCH Y LIBERACIÓN INMEDIATA
      const fechaHoraBanco = (parsedInfo?.fechaBanco || parsedInfo?.horaBanco)
        ? `${parsedInfo?.fechaBanco || 'Hoy'} ${parsedInfo?.horaBanco || ''}`.trim()
        : null;

      await sendDeliveryReceipt(result, monto, banco, cleanRef, cleanTel, fechaHoraBanco);

      return res.status(200).json({
        ok: true,
        action: 'delivered',
        banco,
        message: 'Pedido conciliado y entregado automáticamente.',
        data: result
      });
    } else {
      // REGISTRADO EN BUFFER A LA ESPERA DEL CLIENTE
      const bancoNombre = banco === 'BNC' ? 'Banco Nacional de Crédito (0191)' : (banco === 'BANESCO' ? 'Banesco (0134)' : (banco === 'MERCANTIL' ? 'Mercantil (0105)' : (banco === 'BANCAMIGA' ? 'Bancamiga (0172)' : 'Banco de Venezuela (0102)')));
      const fechaHoraBanco = (parsedInfo?.fechaBanco || parsedInfo?.horaBanco)
        ? `${parsedInfo?.fechaBanco || 'Hoy'} ${parsedInfo?.horaBanco || ''}`.trim()
        : 'Recibido ahora';

      const msg = `📥 <b>PAGO MÓVIL RECIBIDO EN BUFFER (${banco})</b>\n` +
        `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
        `🏦 <b>Banco Receptor:</b> <b>${bancoNombre}</b>\n` +
        `💵 <b>Monto Recibido:</b> <b>Bs. ${monto.toFixed(2)}</b>\n` +
        `🔢 <b>Referencia:</b> <code>${cleanRef}</code>\n` +
        (cleanTel ? `📱 <b>Teléfono Origen:</b> <code>${cleanTel}</code>\n` : '') +
        `⏰ <b>Fecha/Hora Banco:</b> ${fechaHoraBanco}\n` +
        `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
        `⏳ <i>Guardado en el sistema (vigencia 24h). En cuanto el cliente confirme su compra con esta referencia, se liberará al instante.</i>`;

      await notifyGregoryTelegram(msg);

      return res.status(200).json({
        ok: true,
        action: 'buffered',
        banco,
        message: 'Pago guardado en buffer. Se liberará en cuanto el cliente reporte la referencia.',
        referencia: cleanRef,
        telefono_origen: cleanTel,
        monto_bs: monto
      });
    }

  } catch (err) {
    console.error('Error en conciliar-bdv:', err);
    return res.status(500).json({
      ok: false,
      error: err.message || 'Error interno del servidor'
    });
  }
}
