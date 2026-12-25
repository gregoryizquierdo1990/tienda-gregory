// Webhook de Telegram interactivo y automatizado para @agentemilos_bot
// Vinculado a la tienda de Emprendimiento Gregory Izquierdo
import { sbRest, getSecret, U, K, formatearFecha } from './_lib.js';
import { askGemini } from './_gemini.js';

const GREETING_BASE = 'Hola Mi nombre es Milos Asistente y Orquestador de Emprendimiento Gregory Izquierdo, ¿en qué puedo ayudarte?';


// Teclado interactivo exclusivo para Gregory (Dueño & Administrador General)
const ADMIN_KEYBOARD = [
  [{ text: '📊 Resumen General' }, { text: '💱 Tasa BCV Actual' }],
  [{ text: '📦 Stock en Inventario' }, { text: '👥 Deudas Revendedores' }],
  [{ text: '📋 Vencimientos Próximos' }, { text: '💰 Retiro Seguro & Ganancias' }],
  [{ text: '💬 Charlar con Milos (IA)' }]
];

// Teclado interactivo para Clientes finales (Bot Público)
const CLIENT_KEYBOARD = [
  [{ text: '🛍️ Catálogo Tienda' }, { text: '💱 Tasa BCV Actual' }],
  [{ text: '💳 Métodos de Pago' }, { text: '📊 Cuotas & Financiamiento' }],
  [{ text: '📅 Calendario Vencimientos' }, { text: '📦 Historial de Compras' }],
  [{ text: '💰 Mi Saldo Zeny' }, { text: '📞 Soporte Técnico' }],
  [{ text: '🚪 Cerrar Sesión' }]
];

// Teclado interactivo para Revendedores Autorizados (B2B)
const RESELLER_KEYBOARD = [
  [{ text: '📦 Catálogo Mayorista' }, { text: '💱 Tasa BCV & Pagos' }],
  [{ text: '📈 Cuotas & Línea Crédito' }, { text: '📅 Vencimientos Clientes' }],
  [{ text: '👥 Mi Red de Clientes' }, { text: '📦 Historial de Pedidos' }],
  [{ text: '💰 Mi Saldo Zeny' }, { text: '📞 Soporte Prioritario' }],
  [{ text: '🚪 Cerrar Sesión' }]
];

function getCustomerKeyboard(cust, isAdmin = false) {
  if (isAdmin) return ADMIN_KEYBOARD;
  return cust?.es_revendedor === true ? RESELLER_KEYBOARD : CLIENT_KEYBOARD;
}

function escHtml(str) {
  return String(str ?? '')
    .replaceAll('&', '&amp;')
    .replaceAll('<', '&lt;')
    .replaceAll('>', '&gt;')
    .replaceAll('"', '&quot;');
}

async function sendTelegram(token, chatId, text, keyboard = null, removeKeyboard = false) {
  const payload = {
    chat_id: chatId,
    text: text,
    parse_mode: 'HTML',
    disable_web_page_preview: true
  };
  if (keyboard) {
    payload.reply_markup = {
      keyboard: keyboard,
      resize_keyboard: true,
      is_persistent: true
    };
  } else if (removeKeyboard) {
    payload.reply_markup = {
      remove_keyboard: true
    };
  }
  const r = await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify(payload)
  });
  if (!r.ok) {
    // Si Telegram rechaza el formato HTML, enviar como texto plano limpio
    const fallbackText = text.replace(/<[^>]+>/g, '');
    delete payload.parse_mode;
    payload.text = fallbackText;
    await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload)
    }).catch(() => {});
  }
}

async function deleteTelegramMessage(token, chatId, messageId) {
  if (!messageId) return;
  await fetch(`https://api.telegram.org/bot${token}/deleteMessage`, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({ chat_id: chatId, message_id: messageId })
  }).catch(() => {});
}

async function getBcvRate() {
  const rate = await sbRest('exchange_rates?select=bs_por_usd,fecha&order=fecha.desc&limit=1');
  return {
    rate: Number(rate?.[0]?.bs_por_usd || 0),
    fecha: rate?.[0]?.fecha || 'Hoy'
  };
}

async function findCustomerByIdentifier(raw) {
  const clean = (raw || '').trim();
  if (!clean) return null;

  // 1. Búsqueda por Email exacto (insensible a mayúsculas)
  const byEmail = await sbRest(`customers?email=ilike.${encodeURIComponent(clean)}&limit=1`);
  if (byEmail?.[0]) return byEmail[0];

  // 2. Búsqueda por Código de Identificación (ej: CLT-008, RVD:1001, etc.)
  const byCode = await sbRest(`customers?codigo_identificacion=ilike.${encodeURIComponent(clean)}&limit=1`);
  if (byCode?.[0]) return byCode[0];

  const altCode = clean.includes('-') ? clean.replace(/-/g, ':') : (clean.includes(':') ? clean.replace(/:/g, '-') : null);
  if (altCode) {
    const byAltCode = await sbRest(`customers?codigo_identificacion=ilike.${encodeURIComponent(altCode)}&limit=1`);
    if (byAltCode?.[0]) return byAltCode[0];
  }

  // 3. Búsqueda por Teléfono o cuenta virtual telefónica
  const digits = clean.replace(/\D/g, '');
  if (digits.length >= 7) {
    const byPhone = await sbRest(`customers?telefono=ilike.%25${digits.slice(-7)}%25&limit=1`);
    if (byPhone?.[0]) return byPhone[0];

    const virtualEmail = `${digits}@cliente.gregoryizquierdo.xyz`;
    const byVE = await sbRest(`customers?email=eq.${encodeURIComponent(virtualEmail)}&limit=1`);
    if (byVE?.[0]) return byVE[0];
  }

  return null;
}

export default async function handler(req, res) {
  if (req.method !== 'POST') return res.status(200).send('ok');

  const sec = await getSecret('telegram_webhook_secret');
  if (!sec) return res.status(503).json({ error: 'Webhook de Telegram no configurado' });
  if (req.headers['x-telegram-bot-api-secret-token'] !== sec) return res.status(401).end();

  const isCallback = !!req.body?.callback_query;
  const cb = req.body?.callback_query;
  const msg = cb ? cb.message : req.body?.message;
  if (!msg?.chat?.id) return res.status(200).end();

  const chatId = msg.chat.id;
  const fromId = (cb ? cb.from?.id : msg.from?.id) || chatId;
  const username = (cb ? cb.from?.username : msg.from?.username) ? `@${cb ? cb.from.username : msg.from.username}` : null;
  const rawText = (cb ? (cb.data || '') : (msg.text || '')).trim();
  const lowerText = rawText.toLowerCase();

  const token = (await getSecret('telegram_milos_bot_token')) || (await getSecret('telegram_token')) || process.env.TELEGRAM_MILOS_BOT_TOKEN || process.env.TELEGRAM_BOT_TOKEN;
  if (!token) return res.status(503).json({ error: 'Bot de Telegram no configurado' });

  if (isCallback && cb?.id) {
    await fetch(`https://api.telegram.org/bot${token}/answerCallbackQuery`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ callback_query_id: cb.id })
    }).catch(() => {});
  }

  try {

  const isAdmin = String(chatId) === '1252102820';

  // 1. Obtener o resolver la sesión actual del chat
  let sessions = await sbRest(`telegram_sessions?chat_id=eq.${chatId}&limit=1`);
  let session = sessions?.[0] || null;

  if (isAdmin) {
    if (!session || session.step !== 'authenticated') {
      const adminSession = {
        chat_id: chatId,
        telegram_user_id: fromId,
        telegram_username: username,
        customer_id: null,
        step: 'authenticated',
        ai_history: session?.ai_history || [],
        updated_at: new Date().toISOString()
      };
      await sbRest('telegram_sessions', {
        method: 'POST',
        headers: { Prefer: 'resolution=merge-duplicates' },
        body: JSON.stringify(adminSession)
      }).catch(() => {});
      session = adminSession;
    }
  } else if (!session) {
    const custByChat = await sbRest(`customers?telegram_chat_id=eq.${chatId}&limit=1`);
    if (custByChat?.[0]) {
      const newSession = {
        chat_id: chatId,
        telegram_user_id: fromId,
        telegram_username: username,
        customer_id: custByChat[0].id,
        step: 'authenticated',
        ai_history: [],
        updated_at: new Date().toISOString()
      };
      await sbRest('telegram_sessions', {
        method: 'POST',
        headers: { Prefer: 'resolution=merge-duplicates' },
        body: JSON.stringify(newSession)
      });
      session = newSession;
    }
  }

  // 2. Manejo de Deep Link de 1 Clic desde el Portal: /start auth_<token>
  if (lowerText.startsWith('/start auth_') || lowerText.startsWith('/start link_')) {
    const authToken = rawText.replace(/^\/start\s+/i, '').trim();
    const tokenSession = await sbRest(`telegram_sessions?auth_token=eq.${encodeURIComponent(authToken)}&limit=1`);
    if (tokenSession?.[0] && tokenSession[0].customer_id) {
      const cust = (await sbRest(`customers?id=eq.${tokenSession[0].customer_id}&limit=1`))?.[0];
      if (cust) {
        // Asociar este chat_id a la sesión y al cliente
        await sbRest(`telegram_sessions?auth_token=eq.${encodeURIComponent(authToken)}`, {
          method: 'PATCH',
          body: JSON.stringify({
            chat_id: chatId,
            telegram_user_id: fromId,
            telegram_username: username,
            step: 'authenticated',
            auth_token: null,
            updated_at: new Date().toISOString()
          })
        });
        await sbRest(`customers?id=eq.${cust.id}`, {
          method: 'PATCH',
          body: JSON.stringify({
            telegram_chat_id: chatId,
            telegram_username: username
          })
        });

        const isRev = cust.es_revendedor === true;
        const keyboard = getCustomerKeyboard(cust);
        const welcomeLinked = `${GREETING_BASE}\n\n` +
          `✅ <b>¡Tu cuenta ha sido vinculada exitosamente!</b>\n` +
          `Bienvenido/a <b>${escHtml(cust.nombre)}</b> (ID: <code>${escHtml(cust.codigo_identificacion || (isRev ? 'RVD:1001' : 'CLT'))}</code>).\n\n` +
          (isRev
            ? `🏢 <b>Panel Oficial de Revendedor Activo:</b> Tienes acceso a precios mayoristas, calendario de clientes y línea de crédito comercial.`
            : `Ahora tienes acceso instantáneo a tus membresías activas, PINs, saldos en Wallet Zeny y cuotas pendientes desde este chat.`
          );
        await sendTelegram(token, chatId, welcomeLinked, keyboard);
        return res.status(200).end();
      }
    }
  }

  // 3. Manejo del comando /start
  if (lowerText === '/start' || lowerText.startsWith('/start ')) {
    if (isAdmin) {
      const welcomeAdmin = `👑 <b>¡Hola Gregory!</b>\n` +
        `Soy <b>Milos</b>, tu Asistente Ejecutivo e Inteligencia de Negocio en tiempo real.\n\n` +
        `Estoy conectado a la base de datos de tu tienda. Puedes usar los botones de acceso rápido o <b>escribirme cualquier pregunta o instrucción en lenguaje normal</b> (sobre stock disponible, precios, cuentas madre, deudas de revendedores o pedirme redactar mensajes).\n\n` +
        `¿En qué te colaboro hoy?`;
      await sendTelegram(token, chatId, welcomeAdmin, ADMIN_KEYBOARD);
      return res.status(200).end();
    }
    if (session?.customer_id && session?.step === 'authenticated') {
      const cust = (await sbRest(`customers?id=eq.${session.customer_id}&limit=1`))?.[0];
      if (cust) {
        const isRev = cust.es_revendedor === true;
        const keyboard = getCustomerKeyboard(cust);
        const welcomeBack = `${GREETING_BASE}\n\n` +
          `👋 ¡Hola de nuevo, <b>${escHtml(cust.nombre)}</b>!\n` +
          (isRev
            ? `🏢 <b>Panel Oficial de Revendedor</b> (ID: <code>${escHtml(cust.codigo_identificacion || 'RVD')}</code>).\n` +
              `Tienes activo tu catálogo de mayorista, control de cartera de clientes y línea de crédito.`
            : `Tu cuenta de cliente está conectada y sincronizada con la tienda.`
          ) +
          `\n\n¿Qué deseas consultar hoy? Elige una opción del menú 👇`;
        await sendTelegram(token, chatId, welcomeBack, keyboard);
        return res.status(200).end();
      }
    }

    // Cliente NO autenticado: Solicitar identificación
    await sbRest('telegram_sessions', {
      method: 'POST',
      headers: { Prefer: 'resolution=merge-duplicates' },
      body: JSON.stringify({
        chat_id: chatId,
        telegram_user_id: fromId,
        telegram_username: username,
        step: 'waiting_identifier',
        temp_identifier: null,
        updated_at: new Date().toISOString()
      })
    });

    const askIdentifier = `${GREETING_BASE}\n\n` +
      `🔐 <b>Para acceder a tus servicios, saldos y catálogo personalizado:</b>\n` +
      `Por favor escribe tu <b>Correo electrónico</b>, <b>Código ID</b> (ej: <code>CLT-008</code> o <code>RVD:1001</code>) o tu <b>Número de WhatsApp</b> registrado en la tienda:`;
    await sendTelegram(token, chatId, askIdentifier, null, true);
    return res.status(200).end();
  }

  // 4. Cancelar operación en curso
  if (lowerText === '/cancelar' || lowerText === '/cancel') {
    if (session && session.step !== 'authenticated') {
      await sbRest(`telegram_sessions?chat_id=eq.${chatId}`, {
        method: 'PATCH',
        body: JSON.stringify({ step: 'unauthenticated', temp_identifier: null, updated_at: new Date().toISOString() })
      });
      await sendTelegram(token, chatId, 'Operación cancelada. Puedes presionar /start cuando desees identificarte.', null, true);
      return res.status(200).end();
    }
  }

  // 5. Flujo de Login - Paso: Esperando Identificador (Email, Código ID o Teléfono)
  if (session?.step === 'waiting_identifier') {
    const cust = await findCustomerByIdentifier(rawText);
    if (!cust) {
      const notFound = `❌ No encontramos ninguna cuenta registrada con: <b>${escHtml(rawText)}</b>\n\n` +
        `Por favor verifica tu correo, código ID o WhatsApp e inténtalo nuevamente.\n` +
        `<i>(También puedes escribir /cancelar para salir)</i>`;
      await sendTelegram(token, chatId, notFound);
      return res.status(200).end();
    }

    await sbRest(`telegram_sessions?chat_id=eq.${chatId}`, {
      method: 'PATCH',
      body: JSON.stringify({
        customer_id: cust.id,
        temp_identifier: cust.email || rawText,
        step: 'waiting_password',
        updated_at: new Date().toISOString()
      })
    });

    const askPassword = `👤 Cuenta localizada: <b>${escHtml(cust.nombre)}</b> (ID: <code>${escHtml(cust.codigo_identificacion || 'CLT')}</code>)\n\n` +
      `🔑 <b>Por favor ingresa tu contraseña de acceso a la tienda:</b>\n\n` +
      `🛡️ <i>(Por tu seguridad, tu mensaje con la clave se borrará de inmediato de este chat de Telegram)</i>`;
    await sendTelegram(token, chatId, askPassword);
    return res.status(200).end();
  }

  // 6. Flujo de Login - Paso: Esperando Contraseña
  if (session?.step === 'waiting_password') {
    // Borrado inmediato del mensaje que contiene la clave
    await deleteTelegramMessage(token, chatId, msg.message_id);

    const cust = (await sbRest(`customers?id=eq.${session.customer_id}&limit=1`))?.[0];
    if (!cust) {
      await sbRest(`telegram_sessions?chat_id=eq.${chatId}`, {
        method: 'PATCH',
        body: JSON.stringify({ step: 'waiting_identifier', temp_identifier: null })
      });
      await sendTelegram(token, chatId, '⚠️ No se pudo cargar tu cuenta. Por favor escribe /start nuevamente.');
      return res.status(200).end();
    }

    const enteredPassword = rawText;
    let authSuccess = false;

    // Probar login con Supabase Auth usando el correo registrado
    if (cust.email) {
      try {
        const authRes = await fetch(`${U}/auth/v1/token?grant_type=password`, {
          method: 'POST',
          headers: { apikey: K, 'Content-Type': 'application/json' },
          body: JSON.stringify({ email: cust.email.toLowerCase(), password: enteredPassword })
        });
        if (authRes.ok) authSuccess = true;
      } catch (err) {
        console.error('Error al autenticar en Supabase:', err);
      }
    }

    // Si falló y tiene teléfono, probar con las variantes de correo virtual
    if (!authSuccess && cust.telefono) {
      const cleanDigits = cust.telefono.replace(/\D/g, '');
      const candidates = [
        `${cleanDigits}@cliente.gregoryizquierdo.xyz`,
        cleanDigits.startsWith('58') ? `0${cleanDigits.slice(2)}@cliente.gregoryizquierdo.xyz` : `58${cleanDigits}@cliente.gregoryizquierdo.xyz`
      ];
      for (const altEmail of candidates) {
        try {
          const authRes = await fetch(`${U}/auth/v1/token?grant_type=password`, {
            method: 'POST',
            headers: { apikey: K, 'Content-Type': 'application/json' },
            body: JSON.stringify({ email: altEmail, password: enteredPassword })
          });
          if (authRes.ok) {
            authSuccess = true;
            break;
          }
        } catch {}
      }
    }

    if (authSuccess) {
      // Guardar sesión activa y vincular chat_id en customers
      await sbRest(`telegram_sessions?chat_id=eq.${chatId}`, {
        method: 'PATCH',
        body: JSON.stringify({
          step: 'authenticated',
          temp_identifier: null,
          updated_at: new Date().toISOString()
        })
      });
      await sbRest(`customers?id=eq.${cust.id}`, {
        method: 'PATCH',
        body: JSON.stringify({
          telegram_chat_id: chatId,
          telegram_username: username
        })
      });

      const isRev = cust.es_revendedor === true;
      const isDemo = cust.es_demo === true;
      const keyboard = getCustomerKeyboard(cust);

      const successMsg = `✅ <b>¡Inicio de sesión exitoso!</b>\n` +
        `Bienvenido/a <b>${escHtml(cust.nombre)}</b> al Asistente Interactivo Bot Milos.` +
        (isRev ? `\n\n🏢 <b>Acceso de Revendedor Autorizado:</b> Dispones de catálogo mayorista, gestión de tus clientes y línea de crédito aprobada.` : '') +
        (isDemo ? `\n\n🔒 <b>Modo Demostración Activo:</b> Cuenta habilitada para pruebas y visualización.` : '') +
        `\n\n¿Qué deseas consultar? Elige una opción abajo 👇`;
      await sendTelegram(token, chatId, successMsg, keyboard);
      return res.status(200).end();
    } else {
      const failMsg = `❌ <b>Contraseña incorrecta para ${escHtml(cust.nombre)}.</b>\n\n` +
        `Por favor, escribe tu contraseña nuevamente o escribe /cancelar para reiniciar el proceso.\n` +
        `<i>(Tu mensaje anterior fue borrado por seguridad)</i>`;
      await sendTelegram(token, chatId, failMsg);
      return res.status(200).end();
    }
  }

  // 7. Acciones de Botones Públicos
  const isTasa = lowerText === '💱 tasa bcv actual' || lowerText === '💱 tasa bcv & pagos' || lowerText === '/tasa' || lowerText === 'tasa bcv' || lowerText === 'tasas' || lowerText === '/tasas';
  if (isTasa) {
    const { rate, fecha } = await getBcvRate();
    const mcRows = await sbRest('settings?key=eq.mesa_cambio_config&select=value').catch(() => []);
    const tasaUsdt = Number(mcRows?.[0]?.value?.tasa_usdt_bs || 0);
    const spreadPct = rate > 0 && tasaUsdt > 0 ? (((tasaUsdt / rate) - 1) * 100).toFixed(1) : '0';

    const rateText = `💱 <b>Tasas en Tiempo Real de la Tienda:</b>\n\n` +
      `💵 <b>Tasa Oficial BCV:</b> <code>${rate.toFixed(4)} Bs/USD</code>\n` +
      (tasaUsdt > 0 ? `₮ <b>Tasa USDT (Mesa de Cambio / Binance):</b> <code>${tasaUsdt.toFixed(2)} Bs/USDT</code>\n` : '') +
      (tasaUsdt > 0 ? `📊 <b>Spread Cambiario:</b> <code>+${spreadPct}%</code>\n` : '') +
      `📅 <i>Fecha BCV: ${escHtml(fecha)}</i>\n\n` +
      `<i>Ambas tasas se actualizan automáticamente en tiempo real todos los días en la tienda.</i>`;
    const cust = session?.customer_id ? (await sbRest(`customers?id=eq.${session.customer_id}&limit=1`))?.[0] : null;
    await sendTelegram(token, chatId, rateText, session?.step === 'authenticated' ? getCustomerKeyboard(cust, isAdmin) : null);
    return res.status(200).end();
  }

  const isTienda = lowerText === '🛍️ catálogo tienda' || lowerText === '/tienda';
  if (isTienda) {
    const storeText = `🛒 <b>Catálogo Oficial de la Tienda Gregory Izquierdo:</b>\n\n` +
      `Explora nuestras membresías de streaming, combos en promoción, servicios bajo pedido y gaming:\n\n` +
      `🌐 <b>Tienda Online:</b> <a href="https://www.gregoryizquierdo.xyz">https://www.gregoryizquierdo.xyz</a>\n` +
      `⚡ Entregas automatizadas e inmediatas 24/7 con Pago Móvil BDV y BNC.`;
    const cust = session?.customer_id ? (await sbRest(`customers?id=eq.${session.customer_id}&limit=1`))?.[0] : null;
    await sendTelegram(token, chatId, storeText, session?.step === 'authenticated' ? getCustomerKeyboard(cust, isAdmin) : null);
    return res.status(200).end();
  }

  // Métodos de Pago Oficiales (BDV, BNC, Binance)
  const isMetodosPago = lowerText === '💳 métodos de pago' || lowerText === '/pagos';
  if (isMetodosPago) {
    const pagosText = `💳 <b>MÉTODOS OFICIALES DE PAGO:</b>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `⚡ <b>1. Pago Móvil BDV (0102) [Auto-Conciliación 24/7]</b>\n` +
      `• Banco: <b>Banco de Venezuela (0102)</b>\n` +
      `• Teléfono: <code>04242809333</code>\n` +
      `• Cédula: <code>V-18931731</code>\n` +
      `• Titular: Gregory Izquierdo\n\n` +
      `⚡ <b>2. Pago Móvil BNC (0191) [Auto-Conciliación 24/7]</b>\n` +
      `• Banco: <b>Banco Nacional de Crédito (0191)</b>\n` +
      `• Teléfono: <code>04242809333</code>\n` +
      `• Cédula: <code>V-18931731</code>\n` +
      `• Titular: Gregory Izquierdo\n\n` +
      `🟡 <b>3. Binance Pay (USDT)</b>\n` +
      `• Pay ID: <code>393089335</code>\n` +
      `• Correo: <code>gregoryrodriguez2021@gmail.com</code>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `💡 <i>Toca sobre cualquier dato para copiarlo en tu portapapeles. Al pagar por BDV o BNC, el sistema concilia tu referencia y entrega tus credenciales de forma 100% automatizada.</i>`;
    const cust = session?.customer_id ? (await sbRest(`customers?id=eq.${session.customer_id}&limit=1`))?.[0] : null;
    await sendTelegram(token, chatId, pagosText, session?.step === 'authenticated' ? getCustomerKeyboard(cust, isAdmin) : null);
    return res.status(200).end();
  }

  const isSoporte = lowerText === '📞 soporte técnico' || lowerText === '📞 soporte prioritario' || lowerText === '/soporte';
  if (isSoporte) {
    const neg = (await sbRest('settings?key=eq.negocio&select=value'))?.[0]?.value || {};
    const tel = (neg.telefono || '+584242809333').replace(/\D/g, '');
    const sopText = `💬 <b>Atención Directa y Soporte con Gregory:</b>\n\n` +
      `¿Tienes consultas con una membresía, recarga o gestión comercial?\n\n` +
      `📲 <b>WhatsApp Directo:</b> <a href="https://wa.me/${tel}">Escribir por WhatsApp a Gregory</a>\n` +
      `📧 <b>Correo:</b> ${escHtml(neg.correo || 'emprendimientogregoryizquierdo@gmail.com')}\n\n` +
      `¡Estamos siempre a tu orden para ayudarte!`;
    const cust = session?.customer_id ? (await sbRest(`customers?id=eq.${session.customer_id}&limit=1`))?.[0] : null;
    await sendTelegram(token, chatId, sopText, session?.step === 'authenticated' ? getCustomerKeyboard(cust, isAdmin) : null);
    return res.status(200).end();
  }

  // 8. Si no está autenticado y no es administrador:
  if (!isAdmin && (session?.step !== 'authenticated' || !session?.customer_id)) {
    const isExplicitPrivateButton = lowerText.startsWith('/servicios') || lowerText.startsWith('/saldo') ||
      lowerText.startsWith('/cuotas') || lowerText.startsWith('/historial') || lowerText.startsWith('/clientes');

    if (isExplicitPrivateButton) {
      const reqLoginMsg = `🔐 <b>Acceso a Información Personal</b>\n\n` +
        `Para consultar tus membresías activas, PINs o saldos personales, primero debes identificarte.\n\n` +
        `Escribe <b>/start</b> para iniciar sesión con tu correo, teléfono o ID de cliente/revendedor.`;
      await sendTelegram(token, chatId, reqLoginMsg);
      return res.status(200).end();
    }

    // Verificar si coincide con algún bot_command personalizado del admin
    const cmds = await sbRest('bot_commands?activo=eq.true&order=orden');
    const hit = cmds?.find(c => c.trigger.toLowerCase() === lowerText.split('@')[0]) ||
                cmds?.find(c => !c.trigger.startsWith('/') && c.trigger !== '*' && lowerText === c.trigger.toLowerCase());
    if (hit) {
      const { rate } = await getBcvRate();
      const neg = (await sbRest('settings?key=eq.negocio&select=value'))?.[0]?.value || {};
      const reply = hit.response
        .replaceAll('{tasa}', rate.toFixed(4))
        .replaceAll('{telefono}', neg.telefono || '')
        .replaceAll('{correo}', neg.correo || '');
      await sendTelegram(token, chatId, escHtml(reply));
      return res.status(200).end();
    }

    // Si es un visitante libre preguntando cualquier cosa: ¡Responder con Inteligencia Artificial Gemini!
    try {
      await fetch(`https://api.telegram.org/bot${token}/sendChatAction`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ chat_id: chatId, action: 'typing' })
      }).catch(() => {});

      const replyAi = await askGemini({
        prompt: rawText,
        history: session?.ai_history || [],
        userType: 'customer',
        userName: 'Visitante'
      });

      if (replyAi && replyAi.trim()) {
        const newHistory = [
          ...(session?.ai_history || []).slice(-6),
          { role: 'user', parts: [{ text: rawText }] },
          { role: 'model', parts: [{ text: replyAi }] }
        ];

        await sbRest(`telegram_sessions?chat_id=eq.${chatId}`, {
          method: 'PATCH',
          body: JSON.stringify({ ai_history: newHistory, updated_at: new Date().toISOString() })
        }).catch(() => {});

        await sendTelegram(token, chatId, replyAi);
        return res.status(200).end();
      }
    } catch (errAi) {
      console.error('Error al responder con Gemini a visitante en Telegram:', errAi);
    }

    await sendTelegram(token, chatId, `${GREETING_BASE}\n\nEscribe <b>/start</b> para iniciar sesión con tu cuenta de la tienda o <b>/soporte</b> si requieres asistencia.`);
    return res.status(200).end();
  }

  // 9. CLIENTE / REVENDEDOR AUTENTICADO O ADMINISTRADOR GENERAL
  let cust = null;
  let isReseller = false;

  if (isAdmin) {
    cust = {
      nombre: 'Gregory Izquierdo',
      email: 'gregoryizquierdo1990@gmail.com',
      es_revendedor: false
    };
  } else {
    const customerId = session?.customer_id;
    cust = (await sbRest(`customers?id=eq.${customerId}&limit=1`))?.[0];
    if (!cust) {
      await sbRest(`telegram_sessions?chat_id=eq.${chatId}`, {
        method: 'PATCH',
        body: JSON.stringify({ step: 'unauthenticated', customer_id: null })
      });
      await sendTelegram(token, chatId, '⚠️ No se encontró la sesión del cliente. Por favor escribe /start para iniciar sesión.');
      return res.status(200).end();
    }
    isReseller = cust.es_revendedor === true;
  }

  const userKeyboard = getCustomerKeyboard(cust, isAdmin);

  // =========================================================================
  // SECCIÓN ADMINISTRADOR EXCLUSIVA (Gregory): 👑 Auditorías, Ganancias y Retiro Seguro
  // =========================================================================
  const isRetiro = lowerText.includes('retiro') || lowerText.includes('ganancia') ||
    lowerText === '/retiro' || lowerText === '/retiros' || lowerText === '/ganancias' ||
    lowerText.includes('cuando retirar') || lowerText.includes('cuanto retirar') ||
    lowerText.includes('cuándo retirar') || lowerText.includes('cuánto retirar');

  if (isAdmin && isRetiro) {
    const vzlaToday = new Date(Date.now() - 4 * 3600e3).toISOString().slice(0, 10);
    const in7Days = new Date(Date.now() + (7 * 864e5) - 4 * 3600e3).toISOString().slice(0, 10);
    const in14Days = new Date(Date.now() + (14 * 864e5) - 4 * 3600e3).toISOString().slice(0, 10);
    const hace7d = new Date(Date.now() - 7 * 864e5).toISOString();
    const hace7dFecha = new Date(Date.now() - 7 * 864e5 - 4 * 3600e3).toISOString().slice(0, 10);

    const [
      mothersRes,
      ordersVenceRes,
      profilesVenceRes,
      recentOrdersRes,
      recentPurchasesRes,
      recentExpensesRes,
      rateObj
    ] = await Promise.all([
      sbRest(`mother_accounts?activa=eq.true&vence=gte.${vzlaToday}&vence=lte.${in14Days}&order=vence.asc&select=id,plataforma,correo,vence,proveedor,costo_usd`).catch(() => []),
      sbRest(`orders?estado=in.(entregado,pagado)&vence=gte.${vzlaToday}&vence=lte.${in7Days}&select=id,total_usd,vence`).catch(() => []),
      sbRest(`profiles_inventory?estado=eq.vendido&vence=gte.${vzlaToday}&vence=lte.${in7Days}&select=id,vence`).catch(() => []),
      sbRest(`orders?estado=in.(entregado,pagado)&created_at=gte.${hace7d}&select=id,total_usd`).catch(() => []),
      sbRest(`purchases?fecha=gte.${hace7dFecha}&select=id,monto_usd,monto_usdt`).catch(() => []),
      sbRest(`expenses?fecha=gte.${hace7dFecha}&select=id,monto_usd`).catch(() => []),
      getBcvRate()
    ]);

    const mothers = mothersRes || [];
    const ordersVence = ordersVenceRes || [];
    const profilesVence = profilesVenceRes || [];
    const recentOrders = recentOrdersRes || [];
    const recentPurchases = recentPurchasesRes || [];
    const recentExpenses = recentExpensesRes || [];
    const tasa = rateObj?.rate || 1;

    // 1. Cuentas madre próximas (próximos 7 días vs 14 días)
    const mothers7d = mothers.filter(m => m.vence <= in7Days);
    const costoMadres7d = mothers7d.reduce((a, b) => a + Number(b.costo_usd || 0), 0);
    const costoMadres14d = mothers.reduce((a, b) => a + Number(b.costo_usd || 0), 0);

    // 2. Ventas y costos recientes (últimos 7 días)
    const totalVentas7d = recentOrders.reduce((a, b) => a + Number(b.total_usd || 0), 0);
    const totalCompras7d = recentPurchases.reduce((a, b) => a + Number(b.monto_usd || b.monto_usdt || 0), 0);
    const totalGastos7d = recentExpenses.reduce((a, b) => a + Number(b.monto_usd || 0), 0);
    const margenNeto7d = Math.max(0, totalVentas7d - totalCompras7d - totalGastos7d);

    // 3. Proyección de renovaciones de clientes en 7 días
    const clientesPorVencer7d = ordersVence.length + profilesVence.length;
    const ingresosEsperadosRenov7d = ordersVence.reduce((a, b) => a + Number(b.total_usd || 0), 0);

    // 4. Esquema Oficial Migración 77 (50% Gregory / 25% Caja / 25% Reserva)
    const cuotaGregory7d = Math.round(margenNeto7d * 0.50 * 100) / 100;
    const cuotaCajaNegocio = Math.round(margenNeto7d * 0.25 * 100) / 100;
    const cuotaReserva = Math.round((margenNeto7d - cuotaGregory7d - cuotaCajaNegocio) * 100) / 100;

    // 5. Análisis del Semáforo de Retiro
    let semaforo = '🟢';
    let estadoTitulo = 'RETIRO SEGURO HABILITADO';
    let consejoRetiro = '';
    let retiroParcialSugerido = 0;
    let retiroTotalSugerido = 0;

    if (costoMadres7d > totalVentas7d && totalVentas7d > 0) {
      semaforo = '🔴';
      estadoTitulo = 'RETIRO BLOQUEADO / ALERTA DE LIQUIDEZ';
      consejoRetiro = `⚠️ <b>NO RETIRAR AÚN:</b> Tienes ${mothers7d.length} cuentas madre por vencer en los próximos 7 días ($${costoMadres7d.toFixed(2)} USD). El flujo actual debe resguardarse para asegurar la renovación con los proveedores.`;
      retiroParcialSugerido = 0;
      retiroTotalSugerido = 0;
    } else if (costoMadres7d > 0 && cuotaGregory7d > 0) {
      semaforo = '🟡';
      estadoTitulo = 'RETIRO PARCIAL RECOMENDADO';
      retiroParcialSugerido = Math.round(cuotaGregory7d * 0.50 * 100) / 100;
      retiroTotalSugerido = cuotaGregory7d;
      consejoRetiro = `💡 <b>Retira solo parcialmente:</b> Sugerimos retirar el 50% de tu cuota ($${retiroParcialSugerido.toFixed(2)} USD) y dejar el resto en caja hasta que se renueven las ${mothers7d.length} cuentas madre próximas ($${costoMadres7d.toFixed(2)} USD).`;
    } else {
      semaforo = '🟢';
      estadoTitulo = 'RETIRO TOTAL O PARCIAL HABILITADO';
      retiroParcialSugerido = Math.round(cuotaGregory7d * 0.50 * 100) / 100;
      retiroTotalSugerido = cuotaGregory7d;
      consejoRetiro = `✅ <b>Liquidez holgada:</b> Tienes cubierto el capital operativo. Puedes retirar libremente desde $${retiroParcialSugerido.toFixed(2)} USD (retiro parcial) hasta $${retiroTotalSugerido.toFixed(2)} USD (retiro total de tu cuota).`;
    }

    // Listado de cuentas madre críticas (próximos 7 días)
    let mothersDetail = '';
    if (mothers7d.length > 0) {
      mothersDetail = '\n\n🔑 <b>Cuentas Madre por vencer en los próximos 7 días:</b>\n' +
        mothers7d.map((m, idx) => {
          const cUsd = Number(m.costo_usd || 0).toFixed(2);
          const fVence = formatearFecha(m.vence);
          return `${idx + 1}. <b>${escHtml(m.plataforma)}</b> (<code>${escHtml(m.correo)}</code>)\n` +
            `   📅 Vence: <b>${fVence}</b> · Costo Proveedor: <b>$${cUsd} USD</b> (${escHtml(m.proveedor || 'Proveedor')})`;
        }).join('\n');
    } else {
      mothersDetail = '\n\n✨ <i>No tienes cuentas madre por vencer en los próximos 7 días. ¡Excelente para retirar!</i>';
    }

    const msgRetiro = `${semaforo} <b>AUDITORÍA DE RETIRO SEGURO DE GANANCIAS</b>\n` +
      `🤖 <i>Copiloto Financiero Milos · Emprendimiento Gregory</i>\n` +
      `📅 <b>Evaluación:</b> ${formatearFecha(vzlaToday)} · <b>Tasa BCV:</b> ${tasa.toFixed(4)} Bs/USD\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `📌 <b>ESTADO ACTUAL: ${estadoTitulo}</b>\n\n` +
      `📊 <b>1. BALANCE OPERATIVO (ÚLTIMOS 7 DÍAS):</b>\n` +
      `• 🛒 Ventas cobradas: <b>$${totalVentas7d.toFixed(2)} USD</b>\n` +
      `• 🛍️ Compras proveedores: <b>$${totalCompras7d.toFixed(2)} USD</b>\n` +
      `• 📉 Gastos operativos: <b>$${totalGastos7d.toFixed(2)} USD</b>\n` +
      `• 📈 Margen Neto Generado: <b>$${margenNeto7d.toFixed(2)} USD</b>\n\n` +
      `💼 <b>2. DISTRIBUCIÓN OFICIAL (ESQUEMA 50 / 25 / 25):</b>\n` +
      `• 👑 <b>Ganancia Gregory (50%):</b> <b>$${cuotaGregory7d.toFixed(2)} USD</b> (Bs. ${(cuotaGregory7d * tasa).toLocaleString('es-VE', { minimumFractionDigits: 2 })})\n` +
      `• 🏢 Caja Operativa (25%): <b>$${cuotaCajaNegocio.toFixed(2)} USD</b>\n` +
      `• 🛡️ Reserva Estratégica (25%): <b>$${cuotaReserva.toFixed(2)} USD</b>\n\n` +
      `🔒 <b>3. COMPROMISOS OBLIGATORIOS DE PROVEEDORES:</b>\n` +
      `• 🔑 <b>Reserva Intocable Cuentas Madre (7d):</b> <b>$${costoMadres7d.toFixed(2)} USD</b> (${mothers7d.length} cuentas)\n` +
      `• 🔑 Compromiso Cuentas Madre (14d): <b>$${costoMadres14d.toFixed(2)} USD</b> (${mothers.length} cuentas)\n` +
      `• 👥 Clientes por renovar (7d): <b>${clientesPorVencer7d}</b> (~$${ingresosEsperadosRenov7d.toFixed(2)} USD proyectados)` +
      mothersDetail +
      `\n\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `🎯 <b>4. DICTAMEN DE RETIRO RECOMENDADO:</b>\n` +
      `${consejoRetiro}\n\n` +
      `• 🟡 <b>Retiro Parcial Sugerido:</b> <b>$${retiroParcialSugerido.toFixed(2)} USD</b> (Bs. ${(retiroParcialSugerido * tasa).toLocaleString('es-VE', { minimumFractionDigits: 2 })})\n` +
      `• 🟢 <b>Retiro Total Sugerido:</b> <b>$${retiroTotalSugerido.toFixed(2)} USD</b> (Bs. ${(retiroTotalSugerido * tasa).toLocaleString('es-VE', { minimumFractionDigits: 2 })})\n\n` +
      `⏰ <b>¿Cuándo retirar?</b>\n` +
      `• <b>Retiro Parcial:</b> Todos los <b>lunes</b> o <b>viernes</b> tras verificar que la Reserva Intocable esté en cuenta.\n` +
      `• <b>Retiro Total:</b> Días <b>15</b> y <b>30</b> de cada mes tras conciliar compras y renovaciones.`;

    await sendTelegram(token, chatId, msgRetiro, userKeyboard);
    return res.status(200).end();
  }

  const isVencAdmin = lowerText.includes('vencimientos próximos') || lowerText.includes('vencimientos proximos') || lowerText === '/vencimientos_admin';
  if (isAdmin && isVencAdmin) {
    const vzlaToday = new Date(Date.now() - 4 * 3600e3).toISOString().slice(0, 10);
    const in7Days = new Date(Date.now() + (7 * 864e5) - 4 * 3600e3).toISOString().slice(0, 10);

    const [mothersRes, profilesRes] = await Promise.all([
      sbRest(`mother_accounts?activa=eq.true&vence=gte.${vzlaToday}&vence=lte.${in7Days}&order=vence.asc&select=id,plataforma,correo,vence,proveedor,costo_usd`).catch(() => []),
      sbRest(`profiles_inventory?estado=eq.vendido&vence=gte.${vzlaToday}&vence=lte.${in7Days}&order=vence.asc&select=id,nombre_perfil,vence,cliente_final,cliente_telefono,vendedor,products(nombre),mother_accounts(plataforma)`).catch(() => [])
    ]);

    const mothers = mothersRes || [];
    const profiles = profilesRes || [];

    let msgVenc = `📋 <b>VENCIMIENTOS PRÓXIMOS (PRÓXIMOS 7 DÍAS)</b>\n` +
      `🤖 <i>Copiloto Milos · Administración Central</i>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n` +
      `🔑 <b>1. Cuentas Madre por vencer (${mothers.length}):</b>\n`;

    if (mothers.length === 0) {
      msgVenc += `✨ <i>No hay cuentas madre por vencer en los próximos 7 días.</i>\n\n`;
    } else {
      mothers.forEach((m, idx) => {
        msgVenc += `${idx + 1}. <b>${escHtml(m.plataforma)}</b> (<code>${escHtml(m.correo)}</code>)\n` +
          `   📅 Vence: <b>${formatearFecha(m.vence)}</b> · Proveedor: <b>${escHtml(m.proveedor || 'N/A')}</b> · Costo: <b>$${Number(m.costo_usd || 0).toFixed(2)} USD</b>\n`;
      });
      msgVenc += '\n';
    }

    msgVenc += `👥 <b>2. Clientes y Pantallas por vencer (${profiles.length}):</b>\n`;
    if (profiles.length === 0) {
      msgVenc += `✨ <i>No hay pantallas de clientes por vencer en los próximos 7 días.</i>\n`;
    } else {
      profiles.slice(0, 15).forEach((p, idx) => {
        const cli = p.cliente_final || 'Cliente';
        const srv = p.products?.nombre || p.mother_accounts?.plataforma || 'Servicio';
        const vend = p.vendedor || 'Tienda Central';
        msgVenc += `${idx + 1}. <b>${escHtml(cli)}</b> (${escHtml(srv)} · ${escHtml(p.nombre_perfil || 'Perfil')})\n` +
          `   📅 Vence: <b>${formatearFecha(p.vence)}</b> · Canal: ${escHtml(vend)}\n`;
      });
      if (profiles.length > 15) {
        msgVenc += `<i>... y ${profiles.length - 15} clientes más en el portal web.</i>\n`;
      }
    }

    msgVenc += `\n━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `👉 <a href="https://www.gregoryizquierdo.xyz/#admin">Abrir Control de Vencimientos Web</a>`;

    await sendTelegram(token, chatId, msgVenc, userKeyboard);
    return res.status(200).end();
  }

  const isResumenGeneral = lowerText.includes('resumen general') || lowerText === '/resumen';
  if (isAdmin && isResumenGeneral) {
    const vzlaToday = new Date(Date.now() - 4 * 3600e3).toISOString().slice(0, 10);
    const [rateObj, todayOrders, activeMothers, freeStock] = await Promise.all([
      getBcvRate(),
      sbRest(`orders?created_at=gte.${vzlaToday}T00:00:00-04:00&estado=in.(entregado,pagado)&select=id,total_usd`).catch(() => []),
      sbRest('mother_accounts?activa=eq.true&select=id').catch(() => []),
      sbRest('profiles_inventory?estado=eq.disponible&select=id').catch(() => [])
    ]);

    const tasa = rateObj?.rate || 1;
    const ventasHoy = (todayOrders || []).reduce((a, b) => a + Number(b.total_usd || 0), 0);

    const sumMsg = `📊 <b>RESUMEN EJECUTIVO GENERAL DE LA TIENDA</b>\n` +
      `👑 <i>Panel de Control Gregory Izquierdo</i>\n` +
      `📅 <b>Fecha:</b> ${formatearFecha(vzlaToday)} · <b>Tasa BCV:</b> ${tasa.toFixed(4)} Bs/USD\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n` +
      `🛒 <b>Ventas de Hoy:</b> <b>$${ventasHoy.toFixed(2)} USD</b> (${todayOrders.length} pedidos · Bs. ${(ventasHoy * tasa).toLocaleString('es-VE', { minimumFractionDigits: 2 })})\n` +
      `🏢 <b>Cuentas Madre Activas:</b> <b>${activeMothers.length} cuentas</b>\n` +
      `📺 <b>Stock Disponible para Venta:</b> <b>${freeStock.length} pantallas libres</b>\n\n` +
      `💡 <i>Usa los botones inferiores para consultar Retiro Seguro de Ganancias, Vencimientos o Stock detallado.</i>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `👉 <a href="https://www.gregoryizquierdo.xyz/#admin">Abrir Panel de Administración Web</a>`;

    await sendTelegram(token, chatId, sumMsg, userKeyboard);
    return res.status(200).end();
  }

  const isStockAdmin = lowerText.includes('stock en inventario') || lowerText === '/stock';
  if (isAdmin && isStockAdmin) {
    const stockData = await sbRest('profiles_inventory?estado=eq.disponible&select=id,product_id,mother_accounts(plataforma),products(nombre)').catch(() => []);
    const counts = {};
    (stockData || []).forEach(p => {
      const plat = p.products?.nombre || p.mother_accounts?.plataforma || 'Otros';
      counts[plat] = (counts[plat] || 0) + 1;
    });

    let stockMsg = `📦 <b>STOCK EN INVENTARIO (DISPONIBLE PARA VENTA)</b>\n` +
      `🤖 <i>Copiloto Milos · Monitor de Inventario</i>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n`;

    const entries = Object.entries(counts).sort((a, b) => b[1] - a[1]);
    if (entries.length === 0) {
      stockMsg += `⚠️ <i>No hay pantallas disponibles en este momento. Es momento de generar perfiles o activar nuevas cuentas.</i>\n`;
    } else {
      entries.forEach(([plat, cant], i) => {
        stockMsg += `${i + 1}. <b>${escHtml(plat)}:</b> <code>${cant} perfil${cant === 1 ? '' : 'es'} libre${cant === 1 ? '' : 's'}</code>\n`;
      });
      stockMsg += `\nTotal pantallas libres: <b>${stockData.length}</b>\n`;
    }

    stockMsg += `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `👉 <a href="https://www.gregoryizquierdo.xyz/#admin">Gestionar Inventario en Panel Web</a>`;

    await sendTelegram(token, chatId, stockMsg, userKeyboard);
    return res.status(200).end();
  }

  const isDeudasAdmin = lowerText.includes('deudas revendedores') || lowerText === '/deudas_revendedores';
  if (isAdmin && isDeudasAdmin) {
    const { rate } = await getBcvRate();
    const debts = await sbRest('installments?estado=in.(pendiente,en_revision,vencida)&select=id,monto_usd,estado,fecha_vencimiento,customers(nombre,es_revendedor)').catch(() => []);

    const byCust = {};
    (debts || []).forEach(d => {
      const name = d.customers?.nombre || 'Cliente / Revendedor';
      if (!byCust[name]) byCust[name] = { total: 0, count: 0, vencidas: 0 };
      byCust[name].total += Number(d.monto_usd || 0);
      byCust[name].count++;
      if (d.estado === 'vencida') byCust[name].vencidas++;
    });

    const entries = Object.entries(byCust).sort((a, b) => b[1].total - a[1].total);
    const totalCalle = entries.reduce((a, b) => a + b[1].total, 0);

    let dMsg = `👥 <b>CUOTAS Y DEUDAS ACTIVAS EN LA CALLE</b>\n` +
      `📊 <i>Tasa BCV: ${rate.toFixed(4)} Bs/USD</i>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n`;

    if (entries.length === 0) {
      dMsg += `✨ <i>¡Excelente! No hay deudas pendientes en la calle. Todo cobrado al 100%.</i>\n`;
    } else {
      entries.forEach(([nom, inf], idx) => {
        const bs = (inf.total * rate).toLocaleString('es-VE', { minimumFractionDigits: 2 });
        dMsg += `${idx + 1}. 👤 <b>${escHtml(nom)}</b>\n` +
          `   💵 Deuda: <b>$${inf.total.toFixed(2)} USD</b> (Bs. ${bs}) · ${inf.count} cuota${inf.count === 1 ? '' : 's'}` +
          (inf.vencidas > 0 ? ` · <b style="color:#f87171">🔴 ${inf.vencidas} vencida${inf.vencidas === 1 ? '' : 's'}</b>\n\n` : '\n\n');
      });
      dMsg += `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
        `💰 Total pendiente por cobrar: <b>$${totalCalle.toFixed(2)} USD</b> (Bs. ${(totalCalle * rate).toLocaleString('es-VE', { minimumFractionDigits: 2 })})\n`;
    }

    dMsg += `👉 <a href="https://www.gregoryizquierdo.xyz/#admin">Abrir Módulo de Cobranza en Panel</a>`;
    await sendTelegram(token, chatId, dMsg, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // SECCIÓN REVENDEDOR 1: 👥 Mis Clientes & Suscripciones
  // =========================================================================
  const isRevClientes = lowerText.includes('mis clientes') || lowerText.includes('cartera') ||
    lowerText.includes('suscripciones') || lowerText === '/clientes';

  if (isReseller && isRevClientes) {
    const myProfiles = await sbRest(
      `profiles_inventory?or=(vendedor_id.eq.${customerId},vendedor.ilike.%25${encodeURIComponent(cust.nombre)}%25)&estado=eq.vendido&order=vence.asc&limit=30`
    );

    if (!myProfiles || myProfiles.length === 0) {
      const emptyMsg = `👥 <b>Cartera de Clientes & Suscripciones:</b>\n\n` +
        `Actualmente no tienes clientes o pantallas asignadas en tu cartera de revendedor.\n\n` +
        `💡 <i>Puedes activar suscripciones al mayor para tus clientes directamente desde la tienda o reportando tu pedido a Gregory.</i>`;
      await sendTelegram(token, chatId, emptyMsg, userKeyboard);
      return res.status(200).end();
    }

    const hoyIso = new Date().toISOString().slice(0, 10);
    const lines = myProfiles.map((p, idx) => {
      const cliNom = p.cliente_final || 'Cliente Final';
      const tel = p.cliente_telefono ? String(p.cliente_telefono).replace(/\D/g, '') : '';
      const srvNom = p.nombre_perfil || 'Perfil Digital';
      const vence = p.vence || 'N/D';

      let diasRest = null;
      let badge = '';
      if (p.vence) {
        const msDiff = new Date(p.vence).getTime() - new Date(hoyIso).getTime();
        diasRest = Math.ceil(msDiff / 864e5);
        if (diasRest > 1) badge = `⏱ Vence en ${diasRest} días (${vence})`;
        else if (diasRest === 1) badge = `⚠️ Vence mañana (${vence})`;
        else if (diasRest === 0) badge = `🔴 ¡Vence hoy! (${vence})`;
        else badge = `⛔ Vencido (${vence})`;
      }

      let waLink = '';
      if (tel) {
        const full = tel.startsWith('58') ? tel : (tel.startsWith('0') ? '58' + tel.slice(1) : '58' + tel);
        waLink = ` · <a href="https://wa.me/${full}">WhatsApp</a>`;
      }

      return `<b>${idx + 1}. ${escHtml(cliNom)}</b> (${escHtml(srvNom)})\n` +
        `   📅 ${badge}\n` +
        (tel ? `   📱 Teléfono: <code>${tel}</code>${waLink}\n` : '');
    }).join('\n');

    const msgOut = `👥 <b>Tu Cartera de Clientes (${myProfiles.length} Activos):</b>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `${lines}\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `💡 <i>Toca sobre los números para copiar o comunícate directamente con tus clientes para gestionar renovaciones.</i>`;
    await sendTelegram(token, chatId, msgOut, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // SECCIÓN REVENDEDOR 2: 📦 Catálogo Revendedor (Precios Mayoristas)
  // =========================================================================
  const isRevCatalogo = lowerText.includes('catálogo revendedor') || lowerText.includes('catalogo revendedor') ||
    lowerText.includes('mayorista') || lowerText.includes('precios revendedor') || lowerText === '/mayorista';

  if (isReseller && isRevCatalogo) {
    const products = await sbRest('products?activo=eq.true&precio_revendedor_usd=gt.0&order=nombre.asc');
    if (!products || products.length === 0) {
      await sendTelegram(token, chatId, '📦 No hay productos con lista mayorista cargada en este momento.', userKeyboard);
      return res.status(200).end();
    }

    const { rate } = await getBcvRate();
    const items = products.map((pr, idx) => {
      const pMayor = Number(pr.precio_revendedor_usd || 0).toFixed(2);
      const pPub = Number(pr.precio_usd || 0).toFixed(2);
      const margen = (Number(pr.precio_usd || 0) - Number(pr.precio_revendedor_usd || 0)).toFixed(2);
      const bsMayor = (Number(pr.precio_revendedor_usd || 0) * rate).toLocaleString('es-VE', { minimumFractionDigits: 2, maximumFractionDigits: 2 });

      return `<b>${idx + 1}. ${escHtml(pr.nombre)}</b>\n` +
        `   💵 Mayorista: <b>$${pMayor} USD</b> (Bs. ${bsMayor})\n` +
        `   🏷️ PVP Sugerido: $${pPub} USD · Margen: <b>+$${margen} USD</b>`;
    }).join('\n\n');

    const msgOut = `📦 <b>Catálogo Oficial de Revendedores (Precios al Mayor):</b>\n` +
      `📊 <i>Tasa BCV aplicable: ${rate.toFixed(4)} Bs/USD</i>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n` +
      `${items}\n\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `⚡ <i>Para activar cuentas o perfiles al instante a precio mayorista, inicia sesión en la tienda con tu ID de revendedor.</i>`;
    await sendTelegram(token, chatId, msgOut, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // SECCIÓN CLIENTE 1: 📦 Mis Servicios Activos (Credenciales y PINs)
  // =========================================================================
  const isServicios = lowerText.includes('mis servicios') || lowerText.includes('servicio') ||
    lowerText.includes('membresia') || lowerText.includes('pantalla') || lowerText.includes('pin') ||
    lowerText.includes('clave') || lowerText.includes('cuenta') || lowerText === '/servicios';

  if (isServicios) {
    const items = await sbRest('rpc/bot_get_customer_credentials', {
      method: 'POST',
      body: JSON.stringify({ p_customer_id: customerId })
    });

    if (!items || items.length === 0) {
      const noSrvMsg = `📦 <b>Membresías & Servicios Activos:</b>\n\n` +
        `Actualmente no posees servicios o pantallas activas a tu nombre.\n\n` +
        `Puedes adquirir cuentas y perfiles en nuestra tienda:\n` +
        `🌐 <a href="https://www.gregoryizquierdo.xyz">https://www.gregoryizquierdo.xyz</a>`;
      await sendTelegram(token, chatId, noSrvMsg, userKeyboard);
      return res.status(200).end();
    }

    const srvLines = items.map((it, idx) => {
      let diasBadge = '';
      if (it.dias_restantes > 1) diasBadge = `⏱ Vence en ${it.dias_restantes} días (${it.vence})`;
      else if (it.dias_restantes === 1) diasBadge = `⚠️ Vence mañana (${it.vence})`;
      else if (it.dias_restantes === 0) diasBadge = `🔴 ¡Vence hoy! (${it.vence})`;
      else diasBadge = `⏳ Vence: ${it.vence || 'N/D'}`;

      let extraRecarga = '';
      if (it.datos_recarga && Object.keys(it.datos_recarga).length > 0) {
        extraRecarga = `\n   📝 <b>Activación:</b> <code>${escHtml(JSON.stringify(it.datos_recarga))}</code>`;
      }

      return `<b>${idx + 1}. ${escHtml(it.servicio)}</b> (${escHtml(it.tipo || 'Servicio')})\n` +
        `   📧 <b>Usuario:</b> <code>${escHtml(it.correo || 'Pendiente')}</code>\n` +
        `   🔑 <b>Clave:</b> <code>${escHtml(it.clave || 'Pendiente')}</code>\n` +
        (it.perfil ? `   👤 <b>Perfil:</b> ${escHtml(it.perfil)}\n` : '') +
        (it.pin ? `   🔒 <b>PIN:</b> <code>${escHtml(it.pin)}</code>\n` : '') +
        `   ${diasBadge}${extraRecarga}`;
    }).join('\n\n');

    const srvMsg = `📦 <b>Tus Servicios & Membresías Activas (${items.length}):</b>\n\n` +
      `${srvLines}\n\n` +
      `💡 <i>Toca sobre cualquier usuario o PIN para copiarlo directamente en tu teléfono.</i>`;
    await sendTelegram(token, chatId, srvMsg, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // SECCIÓN CLIENTE 2: 📅 Mis Cuotas Pendientes (Desglose individual)
  // =========================================================================
  const isMisCuotas = lowerText.includes('mis cuotas') || lowerText.includes('cuotas pendientes') || lowerText === '/cuotas';
  if (isMisCuotas) {
    const { rate } = await getBcvRate();
    const cuotas = await sbRest(`installments?customer_id=eq.${customerId}&estado=in.(pendiente,en_revision,vencida)&order=fecha_vencimiento.asc&select=id,numero_cuota,total_cuotas,monto_usd,fecha_vencimiento,estado,orders(products(nombre))`);

    if (!cuotas || cuotas.length === 0) {
      const okMsg = `✨ <b>¡Estás 100% al día con tus pagos!</b>\n\n` +
        `No tienes ninguna cuota pendiente o vencida en este momento.\n` +
        `¡Gracias por tu excelente puntualidad! 🌟`;
      await sendTelegram(token, chatId, okMsg, userKeyboard);
      return res.status(200).end();
    }

    const lines = cuotas.map((c, i) => {
      const mUsd = Number(c.monto_usd || 0).toFixed(2);
      const mBs = (Number(c.monto_usd || 0) * rate).toLocaleString('es-VE', { minimumFractionDigits: 2, maximumFractionDigits: 2 });
      const prod = c.orders?.products?.nombre || 'Servicio Digital';
      const isVencida = c.estado === 'vencida';
      const badge = isVencida ? '🔴 VENCIDA' : '🟡 POR PAGAR';

      return `${i + 1}. <b>${escHtml(prod)}</b> [${badge}]\n` +
        `   💳 Cuota: <b>#${c.numero_cuota} de ${c.total_cuotas}</b>\n` +
        `   💵 Monto: <b>$${mUsd} USD</b> (Bs. ${mBs})\n` +
        `   📅 Vencimiento: <code>${escHtml(c.fecha_vencimiento)}</code>`;
    }).join('\n\n');

    const msgOut = `📅 <b>Tus Cuotas Pendientes de Pago (${cuotas.length}):</b>\n` +
      `📊 <i>Tasa BCV del día: ${rate.toFixed(4)} Bs/USD</i>\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n` +
      `${lines}\n\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `💡 <i>Puedes saldar tus cuotas por Pago Móvil BDV / BNC o directamente desde el portal web.</i>`;
    await sendTelegram(token, chatId, msgOut, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // SECCIÓN COMPARTIDA: 💰 Mi Saldo Zeny
  // =========================================================================
  const isSaldo = lowerText.includes('saldo') || lowerText.includes('zeny') ||
    lowerText.includes('wallet') || lowerText.includes('billetera') || lowerText.includes('puntos') || lowerText === '/saldo';

  if (isSaldo) {
    const { rate } = await getBcvRate();
    const zeny = Number(cust.zeny_balance || 0);
    const bsEquiv = zeny * rate;

    const saldoMsg = `💰 <b>Tu Saldo en Wallet (ZenyPoints):</b>\n\n` +
      `💵 <b>Balance:</b> <code>$${zeny.toFixed(2)} USD</code> (${zeny.toFixed(2)} ZP)\n` +
      `🇻🇪 <b>Equivalente en Bs:</b> <code>${bsEquiv.toLocaleString('es-VE', { minimumFractionDigits: 2, maximumFractionDigits: 2 })} Bs</code>\n` +
      `📊 <b>Tasa BCV del día:</b> ${rate.toFixed(4)} Bs/USD\n\n` +
      `✨ <i>Puedes usar tu saldo Zeny para comprar membresías sin comisiones o transferir saldo a otros usuarios desde el portal web.</i>`;
    await sendTelegram(token, chatId, saldoMsg, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // SECCIÓN COMPARTIDA: 💳 Línea de Crédito & Deudas / Financiamiento
  // =========================================================================
  const isCredito = lowerText.includes('crédito') || lowerText.includes('credito') ||
    lowerText.includes('deuda') || lowerText.includes('financiamiento') ||
    lowerText.includes('límite') || lowerText.includes('limite') || lowerText === '/deudas' || lowerText === '/credito';

  if (isCredito) {
    const { rate } = await getBcvRate();
    const debt = await sbRest('rpc/bot_get_customer_debt_summary', {
      method: 'POST',
      body: JSON.stringify({ p_customer_id: customerId })
    });

    const limiteUsd = Number(debt?.limite_credito || cust.limite_credito || 0);
    const deudaUsd = Number(debt?.deuda_total || 0);
    const deudaBs = deudaUsd * rate;
    const dispUsd = Number(debt?.credito_disponible || (limiteUsd - deudaUsd));
    const cuotas = debt?.cuotas || [];

    let debtDetail = '';
    if (cuotas.length > 0) {
      debtDetail = `\n\n📅 <b>Desglose de Cuotas Pendientes (${cuotas.length}):</b>\n` +
        cuotas.map((c, i) => {
          const m = Number(c.monto_usd || 0).toFixed(2);
          const st = c.vencida ? '🔴 Vencida' : '🟡 Por Pagar';
          return `${i + 1}. <b>${escHtml(c.plataforma || 'Servicio')}</b> (${escHtml(c.perfil || 'Perfil')})\n` +
            `   Monto: <b>$${m} USD</b> · Vence: ${escHtml(c.fecha_vencimiento || 'N/D')} [${st}]`;
        }).join('\n');
    }

    const creditoMsg = (isReseller ? `📈 <b>Línea de Crédito Comercial de Revendedor:</b>\n\n` : `📊 <b>Estado de tu Financiamiento & Cuotas:</b>\n\n`) +
      `📈 <b>Límite Aprobado:</b> $${limiteUsd.toFixed(2)} USD\n` +
      `🔴 <b>Deuda Total Pendiente:</b> $${deudaUsd.toFixed(2)} USD (${deudaBs.toLocaleString('es-VE', { minimumFractionDigits: 2, maximumFractionDigits: 2 })} Bs)\n` +
      `🟢 <b>Crédito Disponible:</b> $${dispUsd.toFixed(2)} USD` +
      debtDetail +
      (deudaUsd === 0 ? `\n\n✨ <b>¡Estás 100% al día!</b> No tienes cuotas o deudas pendientes.` : `\n\n💡 <i>Puedes saldar tus cuotas pendientes desde el portal o notificando tu pago a Gregory por WhatsApp.</i>`);

    await sendTelegram(token, chatId, creditoMsg, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // BOTÓN: 📦 Historial de Compras / Historial de Pedidos Recientes
  // =========================================================================
  const isHistorial = lowerText.includes('historial') || lowerText.includes('pedidos') ||
    lowerText.includes('compras recientes') || lowerText === '/pedidos' || lowerText === '/historial';

  if (isHistorial) {
    const { rate } = await getBcvRate();
    const orders = await sbRest(
      `orders?customer_id=eq.${customerId}&order=created_at.desc&limit=6&select=id,created_at,total_usd,total_bs,estado,referencia,conciliado_por,products(nombre)`
    );

    if (!orders || orders.length === 0) {
      const noOrdersMsg = `📦 <b>Historial de Compras & Pedidos:</b>\n\n` +
        `Aún no has registrado pedidos en la tienda.\n\n` +
        `🌐 <i>Explora nuestro catálogo online para adquirir tus membresías:</i>\n<a href="https://www.gregoryizquierdo.xyz">https://www.gregoryizquierdo.xyz</a>`;
      await sendTelegram(token, chatId, noOrdersMsg, userKeyboard);
      return res.status(200).end();
    }

    const orderLines = orders.map((o, idx) => {
      const shortId = o.id ? String(o.id).slice(0, 8) : 'OK';
      const prod = o.products?.nombre || 'Suscripción Digital';
      const usd = Number(o.total_usd || 0).toFixed(2);
      const bs = o.total_bs ? Number(o.total_bs).toLocaleString('es-VE', { minimumFractionDigits: 2 }) : (Number(o.total_usd || 0) * rate).toLocaleString('es-VE', { minimumFractionDigits: 2 });
      const fStr = o.created_at ? new Date(o.created_at).toLocaleDateString('es-VE') : 'Reciente';

      let statusBadge = '🟡 Pendiente';
      if (o.estado === 'entregado') statusBadge = '✅ Entregado / Activo';
      else if (o.estado === 'pagado') statusBadge = '💳 Pagado';
      else if (o.estado === 'cancelado') statusBadge = '❌ Cancelado';

      return `<b>${idx + 1}. Pedido #${shortId}</b> [${statusBadge}]\n` +
        `   📺 <b>${escHtml(prod)}</b>\n` +
        `   💵 Total: <b>$${usd} USD</b> (Bs. ${bs})\n` +
        `   📅 Fecha: <code>${fStr}</code>\n` +
        (o.referencia ? `   🔢 Ref: <code>${escHtml(o.referencia)}</code>\n` : '');
    }).join('\n');

    const histMsg = (isReseller ? `📦 <b>Tus Pedidos Mayoristas Recientes (${orders.length}):</b>\n` : `📦 <b>Tu Historial de Compras Recientes (${orders.length}):</b>\n`) +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `${orderLines}\n` +
      `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
      `💡 <i>Las credenciales de pedidos entregados están siempre accesibles en la opción "📦 Mis Servicios Activos" o en Mi Portal.</i>`;
    await sendTelegram(token, chatId, histMsg, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // BOTÓN: 📅 Calendario de Vencimientos (Clientes y Revendedores)
  // =========================================================================
  const isCalendarioVenc = lowerText.includes('calendario') || lowerText.includes('vencimientos clientes') ||
    lowerText === '/calendario' || lowerText === '/vencimientos';

  if (isCalendarioVenc) {
    const hoyIso = new Date().toISOString().slice(0, 10);
    const { rate } = await getBcvRate();

    if (isReseller) {
      // Para revendedor: Calendario de vencimiento de las suscripciones de sus propios clientes
      const myProfiles = await sbRest(
        `profiles_inventory?or=(vendedor_id.eq.${customerId},vendedor.ilike.%25${encodeURIComponent(cust.nombre)}%25)&estado=eq.vendido&order=vence.asc&limit=30`
      );

      if (!myProfiles || myProfiles.length === 0) {
        await sendTelegram(token, chatId, '📅 No tienes clientes con perfiles activos por vencer en este momento.', userKeyboard);
        return res.status(200).end();
      }

      const lines = myProfiles.map((p, idx) => {
        const cliNom = p.cliente_final || 'Cliente';
        const srvNom = p.nombre_perfil || 'Servicio';
        const vence = p.vence || 'N/D';
        const tel = p.cliente_telefono ? String(p.cliente_telefono).replace(/\D/g, '') : '';

        let badge = '';
        if (p.vence) {
          const msDiff = new Date(p.vence).getTime() - new Date(hoyIso).getTime();
          const diasRest = Math.ceil(msDiff / 864e5);
          if (diasRest > 1) badge = `⏱ En ${diasRest} días (${vence})`;
          else if (diasRest === 1) badge = `⚠️ ¡Vence mañana! (${vence})`;
          else if (diasRest === 0) badge = `🔴 ¡Vence hoy! (${vence})`;
          else badge = `⛔ Vencido (${vence})`;
        }

        let waBtn = '';
        if (tel) {
          const full = tel.startsWith('58') ? tel : (tel.startsWith('0') ? '58' + tel.slice(1) : '58' + tel);
          waBtn = ` · <a href="https://wa.me/${full}?text=${encodeURIComponent(`Hola ${cliNom}! 👋 Te recordamos que tu servicio de ${srvNom} vence el ${vence}. ¿Deseas renovarlo hoy?`)}">Avisar WhatsApp</a>`;
        }

        return `<b>${idx + 1}. ${escHtml(cliNom)}</b> (${escHtml(srvNom)})\n` +
          `   📅 ${badge}${waBtn}`;
      }).join('\n\n');

      const calMsg = `📅 <b>Calendario de Vencimiento de tus Clientes (${myProfiles.length}):</b>\n` +
        `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
        `${lines}\n` +
        `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
        `💡 <i>Toca sobre "Avisar WhatsApp" para notificar la renovación con un solo toque.</i>`;
      await sendTelegram(token, chatId, calMsg, userKeyboard);
      return res.status(200).end();
    } else {
      // Para cliente final: Calendario de sus servicios y sus cuotas
      const [items, cuotas] = await Promise.all([
        sbRest('rpc/bot_get_customer_credentials', { method: 'POST', body: JSON.stringify({ p_customer_id: customerId }) }).catch(() => []),
        sbRest(`installments?customer_id=eq.${customerId}&estado=in.(pendiente,vencida)&order=fecha_vencimiento.asc&select=numero_cuota,total_cuotas,monto_usd,fecha_vencimiento,estado,orders(products(nombre))`).catch(() => [])
      ]);

      let bodyParts = [];

      if (items && items.length > 0) {
        const srvLines = items.map((it, idx) => {
          let badge = '';
          if (it.dias_restantes > 1) badge = `⏱ En ${it.dias_restantes} días (${it.vence})`;
          else if (it.dias_restantes === 1) badge = `⚠️ ¡Vence mañana! (${it.vence})`;
          else if (it.dias_restantes === 0) badge = `🔴 ¡Vence hoy! (${it.vence})`;
          else badge = `⏳ Vence: ${it.vence || 'N/D'}`;

          return `${idx + 1}. <b>${escHtml(it.servicio)}</b> (${escHtml(it.perfil || 'Perfil')})\n   📅 ${badge}`;
        }).join('\n');
        bodyParts.push(`📺 <b>Membresías Activas:</b>\n${srvLines}`);
      }

      if (cuotas && cuotas.length > 0) {
        const cuotaLines = cuotas.map((c, idx) => {
          const mUsd = Number(c.monto_usd || 0).toFixed(2);
          const mBs = (Number(c.monto_usd || 0) * rate).toLocaleString('es-VE', { minimumFractionDigits: 2 });
          const isVencida = c.estado === 'vencida';
          const badge = isVencida ? '🔴 Vencida' : '🟡 Por Pagar';
          return `${idx + 1}. Cuota ${c.numero_cuota}/${c.total_cuotas} de <b>${escHtml(c.orders?.products?.nombre || 'Servicio')}</b>\n   💵 $${mUsd} USD (Bs. ${mBs}) · Vence: <code>${c.fecha_vencimiento}</code> [${badge}]`;
        }).join('\n');
        bodyParts.push(`💳 <b>Cuotas Programadas:</b>\n${cuotaLines}`);
      }

      if (bodyParts.length === 0) {
        await sendTelegram(token, chatId, '✨ No posees membresías ni cuotas con vencimiento próximo.', userKeyboard);
        return res.status(200).end();
      }

      const outMsg = `📅 <b>Tu Calendario de Vencimientos:</b>\n` +
        `📊 <i>Tasa BCV del día: ${rate.toFixed(4)} Bs/USD</i>\n` +
        `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n\n` +
        bodyParts.join('\n\n') + '\n\n' +
        `━━━━━━━━━━━━━━━━━━━━━━━━━━━━\n` +
        `🌐 <i>Renueva o salda tus cuotas en:</i> <a href="https://www.gregoryizquierdo.xyz">https://www.gregoryizquierdo.xyz</a>`;
      await sendTelegram(token, chatId, outMsg, userKeyboard);
      return res.status(200).end();
    }
  }

  // =========================================================================
  // BOTÓN: 🚪 Cerrar Sesión
  // =========================================================================
  const isLogout = lowerText.includes('cerrar sesión') || lowerText.includes('cerrar sesion') ||
    lowerText.includes('salir') || lowerText === '/logout' || lowerText === '/salir';

  if (isLogout) {
    await sbRest(`telegram_sessions?chat_id=eq.${chatId}`, {
      method: 'PATCH',
      body: JSON.stringify({
        step: 'unauthenticated',
        customer_id: null,
        temp_identifier: null,
        updated_at: new Date().toISOString()
      })
    });
    await sbRest(`customers?id=eq.${customerId}`, {
      method: 'PATCH',
      body: JSON.stringify({
        telegram_chat_id: null
      })
    });

    const logoutMsg = `👋 <b>Has cerrado sesión exitosamente.</b>\n\n` +
      `Tu cuenta de la tienda se ha desvinculado de este chat de Telegram.\n` +
      `Para volver a acceder en cualquier momento, presiona /start.`;
    await sendTelegram(token, chatId, logoutMsg, null, true);
    return res.status(200).end();
  }

  // --- Respuesta a otros textos o comandos de BD ---
  const cmds = await sbRest('bot_commands?activo=eq.true&order=orden');
  const hit = cmds?.find(c => c.trigger.toLowerCase() === lowerText.split('@')[0]) ||
              cmds?.find(c => !c.trigger.startsWith('/') && c.trigger !== '*' && lowerText.includes(c.trigger.toLowerCase()));
  if (hit) {
    const { rate } = await getBcvRate();
    const neg = (await sbRest('settings?key=eq.negocio&select=value'))?.[0]?.value || {};
    const reply = hit.response
      .replaceAll('{tasa}', rate.toFixed(4))
      .replaceAll('{telefono}', neg.telefono || '')
      .replaceAll('{correo}', neg.correo || '');
    await sendTelegram(token, chatId, escHtml(reply), userKeyboard);
    return res.status(200).end();
  }

  if (lowerText.includes('charlar con milos') || lowerText.includes('preguntar a milos')) {
    const chatPromptMsg = `💬 <b>Modo Conversación Fluida con Milos</b> 🤖\n\n` +
      `¡Hola Gregory! Puedes escribirme con total libertad cualquier duda, consulta o instrucción directamente aquí en el chat.\n\n` +
      `<b>Ejemplos de lo que puedes consultarme:</b>\n` +
      `• <i>"¿Cuántas pantallas de Disney nos quedan disponibles?"</i>\n` +
      `• <i>"¿Cuánto me debe Pablo González y cuántas cuotas tiene?"</i>\n` +
      `• <i>"Redáctame un recordatorio amable para cobrar una cuota por WhatsApp"</i>\n` +
      `• <i>"¿Qué precio mayorista tiene Paramount en Bolívares a la tasa de hoy?"</i>\n\n` +
      `¡Escribe tu mensaje y te responderé con datos actualizados de la tienda! ⭐`;
    await sendTelegram(token, chatId, chatPromptMsg, userKeyboard);
    return res.status(200).end();
  }

  // =========================================================================
  // CONVERSACIÓN INTELIGENTE CON IA (GEMINI)
  // =========================================================================
  try {
    await fetch(`https://api.telegram.org/bot${token}/sendChatAction`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ chat_id: chatId, action: 'typing' })
    }).catch(() => {});

    const userType = isAdmin ? 'admin' : (isReseller ? 'reseller' : 'customer');
    const userName = isAdmin ? 'Gregory' : (cust?.nombre || 'Cliente');

    const replyAi = await askGemini({
      prompt: rawText,
      history: session?.ai_history || [],
      userType,
      userName
    });

    if (replyAi && replyAi.trim()) {
      const newHistory = [
        ...(session?.ai_history || []).slice(-6),
        { role: 'user', parts: [{ text: rawText }] },
        { role: 'model', parts: [{ text: replyAi }] }
      ];

      await sbRest(`telegram_sessions?chat_id=eq.${chatId}`, {
        method: 'PATCH',
        body: JSON.stringify({ ai_history: newHistory, updated_at: new Date().toISOString() })
      }).catch(() => {});

      await sendTelegram(token, chatId, replyAi, userKeyboard);
      return res.status(200).end();
    }
  } catch (errAi) {
    console.error('Error al responder con Gemini en Telegram:', errAi);
  }

  // Fallback amigable adaptado según el rol si la IA no estuviese disponible
  const fallbackMsg = isReseller
    ? `🤖 <b>Milos:</b> Hola <b>${escHtml(cust.nombre)}</b> (Revendedor Autorizado).\n\n` +
      `Usa los botones del menú inferior para gestionar tu negocio:\n` +
      `• 👥 <b>Mis Clientes & Suscripciones</b>: Monitorea vencimientos y contactos.\n` +
      `• 📦 <b>Catálogo Revendedor</b>: Precios de mayorista y márgenes de ganancia.\n` +
      `• 💳 <b>Mis Cuotas & Línea Crédito</b>: Límite y saldo a crédito.\n` +
      `• 💰 <b>Mi Saldo Zeny</b>: Balance disponible.\n` +
      `• 💵 <b>Tasa BCV Oficial</b>: Tasa del día.\n` +
      `• 💳 <b>Métodos de Pago</b>: Cuentas BDV, BNC y Binance.`
    : (isAdmin
      ? `🤖 <b>Milos:</b> Hola <b>Gregory</b>, ¿en qué te puedo colaborar hoy? Puedes escribirme cualquier pregunta directamente o usar los botones del menú inferior.`
      : `🤖 <b>Milos:</b> Hola <b>${escHtml(cust?.nombre || 'Cliente')}</b>, ¿en qué puedo ayudarte?\n\n` +
        `Usa los botones del menú inferior para consultar al instante:\n` +
        `• 📦 <b>Mis Servicios Activos</b>: Ver credenciales, perfiles y PINs.\n` +
        `• 💰 <b>Mi Saldo Zeny</b>: Consultar saldo en USD y Bolívares.\n` +
        `• 📅 <b>Mis Cuotas Pendientes</b>: Consulta fechas y montos.\n` +
        `• 💳 <b>Mi Límite Financiamiento</b>: Ver saldo a crédito.\n` +
        `• 💵 <b>Tasa BCV Oficial</b>: Tasa del día.\n` +
        `• 💳 <b>Métodos de Pago</b>: Cuentas bancarias para transferir.`);

  await sendTelegram(token, chatId, fallbackMsg, userKeyboard);
  return res.status(200).end();

} catch (err) {
  console.error('Error en webhook de Telegram:', err);
  try {
    if (token && chatId) {
      await sendTelegram(token, chatId, '⚠️ Ocurrió un error temporal al procesar tu solicitud. Por favor intenta de nuevo en un momento o escribe /start.');
    }
  } catch {}
  return res.status(200).json({ ok: false, error: err.message });
}
}
