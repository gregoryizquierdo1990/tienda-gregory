import { U, K, sbRest } from './_lib.js';

export default async function handler(req, res) {
  res.setHeader('Access-Control-Allow-Origin', '*');
  res.setHeader('Access-Control-Allow-Methods', 'POST, OPTIONS');
  res.setHeader('Access-Control-Allow-Headers', 'Content-Type');
  if (req.method === 'OPTIONS') return res.status(200).end();
  if (req.method !== 'POST') return res.status(405).json({ error: 'Método no permitido' });
  if (!K) return res.status(503).json({ error: 'Servicio de autenticación no configurado' });

  try {
    const body = req.body || {};
    const telefono = String(body.telefono || '').replace(/\D/g, '');
    const password = String(body.password || '');
    if (telefono.length < 7 || telefono.length > 15 || password.length < 6 || password.length > 128) {
      return res.status(400).json({ error: 'Credenciales inválidas' });
    }

    // El correo nunca sale al navegador: solo el servidor resuelve el alias y autentica.
    const email = await sbRest('rpc/obtener_email_login', {
      method: 'POST',
      body: JSON.stringify({ p_telefono: telefono })
    });
    if (typeof email !== 'string' || !email.includes('@')) {
      return res.status(401).json({ error: 'Teléfono o contraseña incorrecta' });
    }

    const auth = await fetch(`${U}/auth/v1/token?grant_type=password`, {
      method: 'POST',
      headers: { apikey: K, 'Content-Type': 'application/json' },
      body: JSON.stringify({ email, password })
    });
    if (!auth.ok) return res.status(401).json({ error: 'Teléfono o contraseña incorrecta' });
    const session = await auth.json();
    if (!session.access_token || !session.refresh_token) {
      return res.status(401).json({ error: 'Teléfono o contraseña incorrecta' });
    }
    return res.status(200).json({
      access_token: session.access_token,
      refresh_token: session.refresh_token
    });
  } catch (err) {
    console.error('Error en login por teléfono:', err);
    return res.status(500).json({ error: 'No se pudo iniciar sesión. Inténtalo de nuevo.' });
  }
}
