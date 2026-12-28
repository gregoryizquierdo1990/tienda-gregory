// Endpoint Serverless: Auto-Conciliación de Pagos con Binance Pay (USDT)
// ==============================================================================
import crypto from 'node:crypto';
import { U, K, sbRest, getSecret, requireUser, requireAdmin } from './_lib.js';

const GREGORY_CHAT_ID = '1252102820';

// Notifica a Gregory en su chat personal por Telegram (@agentemilos_bot)
async function notifyGregoryTelegram(text) {
  try {
    const token = (await getSecret('telegram_milos_bot_token')) || (await getSecret('telegram_token')) || process.env.TELEGRAM_MILOS_BOT_TOKEN || process.env.TELEGRAM_BOT_TOKEN;
    if (!token) { console.error('TELEGRAM_BOT_TOKEN no configurado'); return; }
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
    console.error('Error enviando notificación a Gregory por Milos:', err);
  }
}

// Entrega credenciales y avisos oficiales al cliente por Telegram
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
    console.error('Error enviando credenciales a cliente por Milos:', err);
  }
}

// Emite el comprobante estructurado a Gregory y las credenciales al cliente
// Notifica al administrador que el pago fue conciliado. Nunca envía credenciales ni mensajes al cliente.
async function sendBinancePaymentNotice(result) {
  const safe = value => String(value ?? '').replace(/&/g, '&amp;').replace(/</g, '&lt;').replace(/>/g, '&gt;');
  const orderShort = result.order_id ? String(result.order_id).slice(0, 8) : 'N/D';
  const client = safe(result.cliente || 'Cliente');
  const product = safe(result.producto || 'Servicio digital');
  const amount = Number(result.monto_usdt || result.total_usd || 0).toFixed(2);
  const binanceOrder = safe(result.binance_order_id || 'N/D');
  const tx = safe(result.transaction_id || 'N/D');
  const payer = safe(result.payer_name || 'No indicado');
  const msg = [
    '<b>💳 PAGO BINANCE VERIFICADO — PENDIENTE DE AUTORIZACIÓN</b>',
    '━━━━━━━━━━━━━━━━━━━━',
    '🆔 <b>Pedido:</b> <code>#' + safe(orderShort) + '</code>',
    '👤 <b>Cliente:</b> ' + client,
    '🛒 <b>Servicio:</b> ' + product,
    '💵 <b>Monto:</b> <b>' + amount + ' USDT</b>',
    '🔢 <b>Binance Order:</b> <code>' + binanceOrder + '</code>',
    '🔗 <b>Transacción:</b> <code>' + tx + '</code>',
    '👛 <b>Pagador:</b> ' + payer,
    '⏳ El pago quedó conciliado. No se entregaron credenciales; requiere autorización manual desde el panel.'
  ].join('\\n');
  await notifyGregoryTelegram(msg);
}

// Obtener transacciones recientes de Binance Pay
async function fetchBinancePayTransactions(apiKey, secretKey) {
  let serverTime = Date.now();
  try {
    const tRes = await fetch('https://api.binance.com/api/v3/time');
    if (tRes.ok) {
      const tJson = await tRes.json();
      if (tJson.serverTime) serverTime = tJson.serverTime;
    }
  } catch (eTime) {
    console.warn('Fallo al obtener time de Binance, usando Date.now():', eTime.message);
  }

  const qs = `timestamp=${serverTime}&recvWindow=60000`;
  const signature = crypto.createHmac('sha256', secretKey).update(qs).digest('hex');
  const url = `https://api.binance.com/sapi/v1/pay/transactions?${qs}&signature=${signature}`;

  const res = await fetch(url, {
    method: 'GET',
    headers: {
      'X-MBX-APIKEY': apiKey,
      'Content-Type': 'application/json'
    }
  });

  if (!res.ok) {
    const errText = await res.text();
    throw new Error(`Binance API Error (${res.status}): ${errText}`);
  }

  const data = await res.json();
  if (data.success && Array.isArray(data.data)) {
    return data.data;
  }
  return [];
}

export default async function handler(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'GET, POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type, Authorization');

  if (req.method === 'OPTIONS') return res.status(200).end();
  if (req.method !== 'POST') return res.status(405).json({ error: 'Método no permitido' });

  try {
    const body = req.body || {};
    const specificOrderId = body.order_id || req.query?.order_id;
    let checkoutSession = null;
    let checkoutOrderId = null;

    // La sincronización global de transacciones es exclusiva del administrador.
    if (body.action === 'sync') {
      const admin = await requireAdmin(req, res);
      if (!admin) return;
    } else if (specificOrderId) {
      // Checkout autenticado: validar propiedad y conciliar exclusivamente esa orden.
      checkoutSession = await requireUser(req, res);
      if (!checkoutSession) return;
      checkoutOrderId = String(specificOrderId);
      if (!/^[0-9a-f]{8}-[0-9a-f]{4}-[1-5][0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$/i.test(checkoutOrderId)) {
        return res.status(400).json({ error: 'Orden inválida' });
      }
      const owned = await sbRest(`orders?id=eq.${encodeURIComponent(checkoutOrderId)}&select=id,customer_id&limit=1`);
      if (!owned?.length || owned[0].customer_id !== checkoutSession.user.id) {
        return res.status(404).json({ error: 'Orden no encontrada' });
      }
      const bufResult = await sbRest('rpc/verificar_orden_binance_buffer', {
        method: 'POST',
        body: JSON.stringify({ p_order_id: checkoutOrderId })
      });
      if (bufResult?.matched) {
        await sendBinancePaymentNotice(bufResult);
        return res.status(200).json({ ok: true, matched: true, action: 'payment_verified_pending_admin' });
      }
    } else {
      return res.status(400).json({ error: 'Acción no válida' });
    }

    const apiKey = (await getSecret('binance_api_key')) || process.env.BINANCE_API_KEY;
    const secretKey = (await getSecret('binance_secret_key')) || process.env.BINANCE_SECRET_KEY;
    if (!apiKey || !secretKey) {
      return res.status(500).json({ error: 'Credenciales de Binance Pay no configuradas en secrets' });
    }

    // 1. Obtener transacciones de Binance Pay
    let txList = [];
    try {
      txList = await fetchBinancePayTransactions(apiKey, secretKey);
    } catch (errFetch) {
      console.error('Error consultando Binance Pay API:', errFetch);
      return res.status(502).json({ error: 'No se pudo conectar con la API de Binance', details: errFetch.message });
    }

    // 2. Procesar transacciones entrantes (amount > 0)
    let matchedCount = 0;
    const matches = [];

    for (const tx of txList) {
      const amountNum = parseFloat(tx.amount || '0');
      // Solo transacciones entrantes (donde Gregory recibe USDT)
      if (amountNum <= 0) continue;

      const binanceOrderId = String(tx.orderId || '');
      const transactionId = String(tx.transactionId || '');
      const payerName = tx.payerInfo?.name || '';
      const payerBinanceId = tx.payerInfo?.binanceId ? String(tx.payerInfo.binanceId) : '';
      const note = tx.note || '';

      if (checkoutSession) {
        const rpcRes = await sbRest('rpc/conciliar_pedido_binance_servidor', {
          method: 'POST',
          body: JSON.stringify({
            p_customer_id: checkoutSession.user.id,
            p_order_id: checkoutOrderId,
            p_binance_order_id: binanceOrderId,
            p_transaction_id: transactionId,
            p_monto_usdt: amountNum,
            p_payer_name: payerName,
            p_payer_id: payerBinanceId,
            p_note: note,
            p_raw: tx
          })
        });
        if (rpcRes?.matched) {
          await sendBinancePaymentNotice(rpcRes);
          return res.status(200).json({ ok: true, matched: true, action: 'payment_verified_pending_admin' });
        }
      } else {
        const rpcRes = await sbRest('rpc/conciliar_pedido_binance', {
          method: 'POST',
          body: JSON.stringify({
            p_binance_order_id: binanceOrderId,
            p_transaction_id: transactionId,
            p_monto_usdt: amountNum,
            p_payer_name: payerName,
            p_payer_id: payerBinanceId,
            p_note: note,
            p_raw: tx
          })
        });
        if (rpcRes?.matched) {
          matchedCount++;
          matches.push(rpcRes);
          await sendBinancePaymentNotice(rpcRes);
        }
      }
    }

    if (checkoutSession) {
      return res.status(200).json({ ok: true, matched: false, transactionsReceived: txList.length });
    }

    return res.status(200).json({
      ok: true,
      service: 'Binance Pay Auto-Conciliación',
      transactionsReceived: txList.length,
      matchedCount,
      orderResult: matches[0] || null,
      timestamp: new Date().toISOString()
    });

  } catch (err) {
    console.error('Error general en conciliar-binance:', err);
    return res.status(500).json({ error: err.message || 'Error interno en conciliar-binance' });
  }
}
