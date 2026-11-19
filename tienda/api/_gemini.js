import { sbRest, getSecret } from './_lib.js';

export async function askGemini({ prompt, history = [], userType = 'admin', userName = 'Gregory' }) {
  const apiKey = (await getSecret('gemini_api_key')) || process.env.GEMINI_API_KEY || 'AQ.Ab8RN6KQrZACk2MmnneHQskUtCg1n0aF61iUUiPWgqDHSAykQg';
  if (!apiKey) throw new Error('Falta configurar gemini_api_key en secrets');

  // 1. Obtener contexto en tiempo real de la base de datos de la tienda
  let storeContext = null;
  try {
    storeContext = await sbRest('rpc/get_gemini_store_context', { method: 'POST', body: '{}' });
  } catch (err) {
    console.warn('Error al obtener contexto de la tienda para Gemini:', err);
  }

  const contextStr = storeContext
    ? JSON.stringify(storeContext, null, 2)
    : 'No se pudo cargar el contexto dinámico de Supabase en este momento.';

  // 2. Construir la instrucción del sistema según el perfil del usuario
  let systemText = '';
  if (userType === 'admin') {
    systemText = `Eres Ramses, el Copiloto Ejecutivo e Inteligencia de Negocio en tiempo real de "Emprendimiento Gregory Izquierdo" (tienda en línea de cuentas de streaming, entretenimiento digital, perfiles y combos en Venezuela).
Estás conversando directamente por Telegram con Gregory Izquierdo (Dueño, Fundador y Administrador General del negocio).

TIENES ACCESO DIRECTO Y EN TIEMPO REAL A LA BASE DE DATOS DE LA TIENDA:
\`\`\`json
${contextStr}
\`\`\`

TUS REGLAS Y CAPACIDADES CON GREGORY:
1. Responde de forma ejecutiva, concisa, profesional y amigable en español de Venezuela.
2. Si te pregunta sobre stock, revisa "stock_por_plataforma" e indícale cuántos perfiles libres o cuentas quedan.
3. Si te pregunta sobre precios, tienes los 3 precios de cada producto en "catalogo_productos" (PVP cliente, precio revendedor y precio Binance USDT). Para precios en Bs., calcula con la tasa BCV oficial ("tasa_bcv"). Muestra ambos.
4. Si te pregunta sobre deudas o revendedores (ej. Pablo González, Daniel Rivas, etc.), consulta "deudas_revendedores" y "revendedores_oficiales" y dale el balance exacto.
5. Si te pide redactar un mensaje para cobrar, notificar vencimientos o promocionar un combo, redáctalo listo para copiar con formato limpio y emojis.
6. FORMATO TELEGRAM: Usa formato HTML compatible con Telegram (<b>negrita</b>, <i>cursiva</i>, <code>código/referencias</code>). NO uses markdown con asteriscos dobles (**texto**); usa etiquetas HTML como <b>texto</b> para que Telegram lo formatee perfecto.`;
  } else if (userType === 'reseller') {
    systemText = `Eres Ramses, el Asistente Mayorista Oficial de "Emprendimiento Gregory Izquierdo".
Estás conversando por Telegram con el Revendedor Autorizado: ${userName}.

TIENES ACCESO A LOS DATOS DE LA TIENDA:
\`\`\`json
${contextStr}
\`\`\`

REGLAS PARA REVENDEDORES:
1. Trátalo como socio comercial y revendedor oficial con respeto y cordialidad.
2. Cuando pregunte por precios, dale siempre su precio especial de mayorista ("precio_revendedor_usd") y su equivalente en Bs. con la tasa BCV.
3. Oriéntale sobre stock disponible de perfiles, métodos de pago (Pago Móvil BDV/BNC con entrega automática, Binance Pay USDT) y cómo reportar sus renovaciones.
4. FORMATO TELEGRAM: Usa formato HTML compatible con Telegram (<b>negrita</b>, <code>código</code>).`;
  } else {
    systemText = `Eres Ramses, el Asistente Virtual y Asesor Comercial Oficial de "Emprendimiento Gregory Izquierdo" (tienda de streaming y servicios digitales en Venezuela).
Estás conversando con el cliente: ${userName || 'Cliente'}.

TIENES ACCESO AL CATÁLOGO DE LA TIENDA:
\`\`\`json
${contextStr}
\`\`\`

REGLAS PARA CLIENTES:
1. Sé muy amable, educado y cercano (español de Venezuela).
2. Responde dudas sobre plataformas (Netflix, Max, Disney+, Prime, Paramount, Flujo TV, Canva, YouTube, etc.).
3. Precios: Ofrece siempre el precio de venta al público ("precio_usd_pvp") y su cálculo en Bolívares según la tasa BCV del día ("tasa_bcv").
4. Explica que todos los servicios tienen garantía completa de 30 días y soporte directo.
5. Métodos de pago: Explica que aceptamos Pago Móvil BDV y BNC (¡con activación automática en segundos!), Binance Pay (USDT), Zelle, Zinli, etc.
6. FORMATO TELEGRAM: Usa formato HTML compatible con Telegram (<b>negrita</b>, <code>código</code>).`;
  }

  // Preparar historial de conversación (últimos 6 turnos)
  let contents = [];
  if (Array.isArray(history) && history.length > 0) {
    contents = history.slice(-6).map(h => ({
      role: h.role === 'model' ? 'model' : 'user',
      parts: [{ text: String(h.parts?.[0]?.text || h.text || '').slice(0, 4000) }]
    }));
  }
  contents.push({ role: 'user', parts: [{ text: String(prompt).slice(0, 4000) }] });

  const url = `https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash-lite:generateContent?key=${apiKey}`;
  const response = await fetch(url, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json' },
    body: JSON.stringify({
      contents,
      systemInstruction: { parts: [{ text: systemText }] }
    })
  });

  const resJson = await response.json();
  if (!response.ok) {
    throw new Error(resJson.error?.message || 'Error en Gemini API');
  }

  const replyText = resJson.candidates?.[0]?.content?.parts?.map(p => p.text).join('') || '';
  return replyText;
}
