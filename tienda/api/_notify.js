import { sbRest, getSecret } from './_lib.js';

let webpush = null;
try {
  const mod = await import('web-push');
  webpush = mod.default || mod;
} catch {}

export const ADMIN_CHAT_ID = '1252102820';

export const BOTS = {
  milos: {
    name: 'Milos',
    username: 'agentemilos_bot',
    tokenSecret: 'telegram_milos_bot_token',
    envName: 'TELEGRAM_MILOS_BOT_TOKEN',
    role: 'Orquestador único: avisos, reportes y asistente de la tienda'
  }
};

export async function sendTelegramBot(botKey = 'milos', msgHtml, plainMsg, targetChatId = null) {
  try {
    // Milos es el único bot del proyecto: cualquier botKey se envía por Milos
    const botCfg = BOTS.milos;
    const token = (await getSecret(botCfg.tokenSecret)) || (await getSecret('telegram_token')) || process.env[botCfg.envName] || process.env.TELEGRAM_BOT_TOKEN;
    const activeBotName = botCfg.name;
    const chatId = targetChatId || ADMIN_CHAT_ID;

    if (!chatId || !token) {
      return { ok: false, error: 'Milos sin token o chat_id no especificado' };
    }

    const payload = {
      chat_id: String(chatId),
      text: msgHtml,
      parse_mode: 'HTML',
      disable_web_page_preview: true
    };

    let r = await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify(payload)
    });

    if (!r.ok) {
      // Reintentar en texto plano si Telegram rechaza formato HTML
      r = await fetch(`https://api.telegram.org/bot${token}/sendMessage`, {
        method: 'POST',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({
          chat_id: String(chatId),
          text: plainMsg || msgHtml.replace(/<[^>]+>/g, '')
        })
      });
    }

    if (!r.ok) {
      const errText = await r.text();
      return { ok: false, error: `Telegram (${activeBotName}): ${errText.slice(0, 160)}` };
    }

    return { ok: true, bot: activeBotName };
  } catch (err) {
    return { ok: false, error: `Telegram (Milos): ${err.message}` };
  }
}

export async function sendMilos(msgHtml, plainMsg, targetChatId = null) {
  return sendTelegramBot('milos', msgHtml, plainMsg, targetChatId);
}

// Alias de compatibilidad: todos los avisos salen por Milos (único bot del proyecto)
export const sendEsteban = sendMilos;
export const sendRamses = sendMilos;
export const sendSahara = sendMilos;

// Mantener compatibilidad directa con código existente
export async function sendTelegram(msgHtml, plainMsg, botKey = 'milos', targetChatId = null) {
  return sendTelegramBot(botKey, msgHtml, plainMsg, targetChatId);
}

export async function sendAll(kind, msg, htmlMsg, targetUserId = null, botKey = 'milos') {
  const out = { telegram: false, push: 0, errores: [] };

  // 1. Envío a Telegram por el bot indicado (por defecto Ramses o Sahara para zeny)
  if (!targetUserId) {
    const tgRes = await sendTelegramBot(botKey, htmlMsg || msg, msg);
    out.telegram = tgRes.ok;
    if (!tgRes.ok && tgRes.error) {
      out.errores.push(tgRes.error);
    }
  }

  // 2. Envío a Web Push (al usuario específico o a todos los administradores)
  try {
    const pub = (await getSecret('vapid_public')) || process.env.VAPID_PUBLIC_KEY;
    const priv = (await getSecret('vapid_private')) || process.env.VAPID_PRIVATE_KEY;
    if (pub && priv) {
      const neg = (await sbRest('settings?key=eq.negocio&select=value'))?.[0]?.value || {};
      webpush.setVapidDetails('mailto:' + (neg.correo || 'emprendimientogregoryizquierdo@gmail.com'), pub, priv);
      const urlQuery = targetUserId
        ? `push_subscriptions?user_id=eq.${targetUserId}&select=id,endpoint,p256dh,auth,user_id`
        : 'push_subscriptions?select=id,endpoint,p256dh,auth,user_id';
      const subs = (await sbRest(urlQuery)) || [];
      await Promise.all(subs.map(async s => {
        try {
          await webpush.sendNotification(
            { endpoint: s.endpoint, keys: { p256dh: s.p256dh, auth: s.auth } },
            JSON.stringify({ title: 'Emprendimiento Gregory', body: String(msg).slice(0, 160), tag: kind }),
            { TTL: 3600, urgency: 'high' }
          );
          out.push++;
        } catch (e) {
          if (e.statusCode === 404 || e.statusCode === 410) {
            await sbRest(`push_subscriptions?id=eq.${s.id}`, { method: 'DELETE' });
          } else {
            out.errores.push('Push: ' + (e.statusCode || e.message));
          }
        }
      }));
    }
  } catch (e) {
    out.errores.push('Push: ' + e.message);
  }

  return out;
}
