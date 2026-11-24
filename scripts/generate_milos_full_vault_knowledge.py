import json, subprocess, base64, os
from datetime import datetime

with open('/tmp/milos_live_sync_data.json') as f:
    live_data = json.load(f)

U = 'https://tevjiqnnnjnakftrjgud.supabase.co'
K = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRldmppcW5ubmpuYWtmdHJqZ3VkIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc5MTUyMjk3OSwiZXhwIjoyMTA3MDk4OTc5fQ.adHOcFGaurasJvC6raV4DClFw2d27hfgtpwSREPVx28'
enc_key = '9bf668439206b6aefa0d5bfc65b368b5153ea1c28ae20e673a4917978b41f73a'

resellers = live_data['resellers']
zeny_customers = live_data['zeny_customers']
mothers = live_data['mothers']
profiles = live_data['profiles']
zeny_cards = live_data['zeny_cards']

def decrypt_val(val):
    if not val or not isinstance(val, str) or not val.startswith('enc:'):
        return val or '—'
    try:
        raw_bytes = base64.b64decode(val[4:])
        proc = subprocess.run(
            ['gpg', '--batch', '--yes', '--pinentry-mode', 'loopback', '--passphrase', enc_key, '--decrypt'],
            input=raw_bytes,
            capture_output=True
        )
        dec = proc.stdout.decode('utf-8', errors='replace').strip()
        return dec if dec else '—'
    except Exception as e:
        return f'<error: {e}>'

# Map profiles by mother_id
profiles_by_mother = {}
for p in profiles:
    m_id = p.get('mother_id')
    if m_id not in profiles_by_mother:
        profiles_by_mother[m_id] = []
    profiles_by_mother[m_id].append(p)

# ==============================================================================
# 1. GENERAR: CREDENCIALES_MAESTRAS_TIENDA_GREGORY.md
# ==============================================================================
credenciales_md = """# 🔐 CREDENCIALES MAESTRAS Y ACCESOS ADMINISTRATIVOS
## Tienda Digital Gregory Izquierdo - Memoria Operativa para Milos
**Última Actualización:** 24 de Noviembre de 2026  
**Nivel de Acceso:** Administrador Total (Service Role)  

---

## ⚡ 1. SUPABASE (Base de Datos, Backend y Storage)

* **URL del Proyecto:** `https://tevjiqnnnjnakftrjgud.supabase.co`
* **ID del Proyecto (Ref):** `tevjiqnnnjnakftrjgud`
* **Anon Key (Pública / Frontend):**
  ```text
  eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRldmppcW5ubmpuYWtmdHJqZ3VkIiwicm9sZSI6ImFub24iLCJpYXQiOjE3OTE1MjI5NzksImV4cCI6MjEwNzA5ODk3OX0.bbyskS-NzxQVLY9m7yLI0FuXCIyW582RIhz8pRFLVY0
  ```
* **Service Role Key (MÁXIMA SEGURIDAD / ADMIN DIRECTO):**
  ```text
  eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRldmppcW5ubmpuYWtmdHJqZ3VkIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc5MTUyMjk3OSwiZXhwIjoyMTA3MDk4OTc5fQ.adHOcFGaurasJvC6raV4DClFw2d27hfgtpwSREPVx28
  ```
* **Contraseña Directa PostgreSQL:** `Nolimits.10001`
* **Clave Maestra de Cifrado (ENC_KEY para PGP):**
  ```text
  9bf668439206b6aefa0d5bfc65b368b5153ea1c28ae20e673a4917978b41f73a
  ```
  *(Se utiliza para descifrar contraseñas de cuentas madres y pines con GPG / pgcrypto)*

---

## ☁️ 2. VERCEL & TAREAS CRON

* **Vercel AI API Key:**
  ```text
  vck_0wgYMYo4XmMHZCtjOG5q976QTuSTXL30bS3yWdeLmBvIR3vksj3UJVo7
  ```
* **CRON Secret (Protección de tareas programadas /api/vencimientos y /api/tasa-bcv):**
  ```text
  cron_gregory_sec_2026_x89a12b4
  ```

---

## 🤖 3. INTELIGENCIA ARTIFICIAL & SERVICIOS EXTERNOS

* **Google Gemini AI Studio API Key:**
  ```text
  AQ.Ab8RN6KQrZACk2MmnneHQskUtCg1n0aF61iUUiPWgqDHSAykQg
  ```
* **Binance Pay API Key:**
  ```text
  3Saud6cLSYOJivWAEOyfGtoX0Mua6mu7Dodca1l9WfXIT3laKDjv4iq0SYSjHVNc
  ```
* **Binance Pay Secret Key:**
  ```text
  uEFOHFi4QMDkvJ1OvrsEHD9x1GFGRbXbpYOx5SELa7vCDAjoiCc3ls1OTNgfFGif
  ```
* **Bot de Telegram BDV (@Julian4asistente_bot):**
  ```text
  8571549759:AAHqPS64PQTyVjMEwecJN937dHzLQd-Et_A
  ```
* **Bot de Telegram Notificaciones:**
  ```text
  9010437688:AAGJ6VaBNo_vls_zdgw4QA-Ol6Tce6D3mQY
  ```
* **GitHub Personal Access Token (PAT):**
  ```text
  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
  ```
* **Repositorio GitHub:** `gregoryizquierdo1990/tienda-gregory`
"""

# ==============================================================================
# 2. GENERAR: DIRECTORIO_REVENDEDORES_Y_ZENY.md
# ==============================================================================
resellers_md = f"""# 🤝 DIRECTORIO DE REVENDEDORES Y MONEDEROS ZENY
## Tienda Digital Gregory Izquierdo - Memoria Operativa para Milos
**Última Actualización:** 24 de Noviembre de 2026  
**Regla para Milos:** Si Milos detecta nuevos revendedores o cambios en saldos Zeny en la base de datos de Supabase, debe actualizar este documento automáticamente.

---

## 👥 1. REVENDEDORES OFICIALES REGISTRADOS ({len(resellers)})

| Código | Nombre | Teléfono | Correo Electrónico | Saldo Zeny (ZP) | Límite Crédito | Estado |
| :--- | :--- | :---: | :--- | :---: | :---: | :---: |
"""

for r in resellers:
    cod = r.get('codigo_identificacion') or 'RVD:—'
    nom = r.get('nombre') or '—'
    tel = r.get('telefono') or '—'
    mail = r.get('email') or '—'
    zeny = f"${float(r.get('zeny_balance') or 0):.2f} ZP"
    lim = f"${float(r.get('limite_credito') or 0):.2f}"
    est = "🟢 Activo" if r.get('es_revendedor') else "⚪ Cliente"
    resellers_md += f"| **{cod}** | **{nom}** | {tel} | `{mail}` | **{zeny}** | {lim} | {est} |\n"

resellers_md += f"""
---

## 💎 2. CLIENTES CON SALDO ACTIVO EN MONEDERO ZENY ({len(zeny_customers)})

| Cliente | Teléfono | Correo | Saldo Disponible (ZP) | Código Asignado |
| :--- | :---: | :--- | :---: | :---: |
"""
for c in zeny_customers:
    nom = c.get('nombre') or '—'
    tel = c.get('telefono') or '—'
    mail = c.get('email') or '—'
    zeny = f"${float(c.get('zeny_balance') or 0):.2f} ZP"
    cod = c.get('codigo_identificacion') or '—'
    resellers_md += f"| **{nom}** | {tel} | `{mail}` | **{zeny}** | {cod} |\n"

resellers_md += f"""
---

## 💳 3. TARJETAS ZENY REGISTRADAS ({len(zeny_cards)})

| Número de Tarjeta | Titular | Código Activación | Vencimiento | Descuento | Estado |
| :--- | :--- | :---: | :---: | :---: | :---: |
"""
for z in zeny_cards[:25]:
    num = z.get('numero_tarjeta') or '—'
    tit = z.get('nombre_titular') or '—'
    cod = z.get('codigo_activacion') or '—'
    venc = z.get('fecha_vencimiento') or '—'
    desc = f"{z.get('descuento_porcentaje') or 0}%"
    est = z.get('estado') or '—'
    resellers_md += f"| `{num}` | {tit} | `{cod}` | {venc} | {desc} | {est} |\n"

if len(zeny_cards) > 25:
    resellers_md += f"\n*(Mostrando 25 de {len(zeny_cards)} tarjetas registradas. Consultar Supabase tabla `zeny_cards` para la totalidad)*\n"

# ==============================================================================
# 3. GENERAR: INVENTARIO_CUENTAS_MADRES_Y_PERFILES.md
# ==============================================================================
mothers_md = f"""# 👑 INVENTARIO EN TIEMPO REAL: CUENTAS MADRES Y PERFILES
## Tienda Digital Gregory Izquierdo - Memoria Operativa para Milos
**Última Actualización:** 24 de Noviembre de 2026  
**Regla para Milos:** Milos debe mantener este inventario sincronizado con Supabase (`mother_accounts` y `profiles_inventory`). Contraseñas y pines han sido descifrados con la clave `enc_key` para consulta directa de Milos.

---

## 📊 RESUMEN GENERAL DEL INVENTARIO
* **Total Cuentas Madres:** {len(mothers)} cuentas.
* **Total Perfiles en Inventario:** {len(profiles)} perfiles.
* **Perfiles Disponibles para Venta:** {len([p for p in profiles if p.get('estado') == 'disponible'])} perfiles.
* **Perfiles Vendidos / Asignados:** {len([p for p in profiles if p.get('estado') == 'vendido'])} perfiles.

---

## 📋 DETALLE POR CUENTA MADRE Y SUS PERFILES ASIGNADOS
"""

for i, m in enumerate(mothers, 1):
    plat = m.get('plataforma') or 'SERVICIO'
    correo = m.get('correo') or '—'
    clave_dec = decrypt_val(m.get('clave'))
    vence = m.get('vence') or '—'
    max_p = m.get('max_perfiles') or '—'
    activa = "🟢 ACTIVA" if m.get('activa') else "🔴 PAUSADA"
    prov = m.get('proveedor') or '—'
    m_id = m.get('id')
    profs = profiles_by_mother.get(m_id, [])
    
    mothers_md += f"\n### {i}. [{plat}] `{correo}` ({activa})\n"
    mothers_md += f"* **Contraseña:** `{clave_dec}`\n"
    mothers_md += f"* **Fecha de Vencimiento:** `{vence}` | **Capacidad Máxima:** {max_p} perfiles | **Proveedor:** {prov}\n"
    mothers_md += f"* **ID Cuenta Madre:** `{m_id}`\n\n"
    
    if profs:
        mothers_md += "| Perfil | PIN | Estado | Cliente Asignado | Teléfono | Vence |\n"
        mothers_md += "| :--- | :---: | :---: | :--- | :---: | :---: |\n"
        for p in profs:
            p_nom = p.get('nombre_perfil') or '—'
            p_pin = decrypt_val(p.get('pin'))
            p_est = "🟢 DISPONIBLE" if p.get('estado') == 'disponible' else "🔴 VENDIDO"
            p_cli = p.get('cliente_final') or '—'
            p_tel = p.get('cliente_telefono') or '—'
            p_venc = p.get('vence') or '—'
            mothers_md += f"| **{p_nom}** | `{p_pin}` | {p_est} | {p_cli} | {p_tel} | {p_venc} |\n"
    else:
        mothers_md += "*Sin perfiles generados en `profiles_inventory` (cuenta completa o sin perfiles desglosados).*\n"

# ==============================================================================
# 4. GUARDAR ARCHIVOS EN BÓVEDA MILOS Y EN PROYECTO TIENDA
# ==============================================================================
paths = [
    ('/home/admin1/Documentos/Boveda-Milos/Milos/Memoria/CREDENCIALES_MAESTRAS_TIENDA_GREGORY.md', credenciales_md),
    ('/home/admin1/Documentos/Boveda-Milos/Milos/conocimiento_ia/DIRECTORIO_REVENDEDORES_Y_ZENY.md', resellers_md),
    ('/home/admin1/Documentos/Boveda-Milos/Milos/conocimiento_ia/INVENTARIO_CUENTAS_MADRES_Y_PERFILES.md', mothers_md),
    ('/home/admin1/Documentos/tienda-gregory/conocimiento_ia/DIRECTORIO_REVENDEDORES_Y_ZENY.md', resellers_md),
    ('/home/admin1/Documentos/tienda-gregory/conocimiento_ia/INVENTARIO_CUENTAS_MADRES_Y_PERFILES.md', mothers_md),
]

for path, content in paths:
    os.makedirs(os.path.dirname(path), exist_ok=True)
    with open(path, 'w', encoding='utf-8') as f:
        f.write(content)
    print(f'Guardado: {path}')

# Also update individual files in Memoria/
memoria_dir = '/home/admin1/Documentos/Boveda-Milos/Milos/Memoria'
with open(f'{memoria_dir}/credencialsupabaseurltienda.md', 'w') as f:
    f.write(f'---\nkind: fact\ntags: [supabase, url]\nupdated: {datetime.now().isoformat()}Z\n---\n\n# credencial:supabase_url_tienda\n\n{U}\n')
with open(f'{memoria_dir}/credencialsupabaseservicerolekey.md', 'w') as f:
    f.write(f'---\nkind: fact\ntags: [supabase, secret, admin]\nupdated: {datetime.now().isoformat()}Z\n---\n\n# credencial:supabase_service_role_key\n\n{K}\n')
with open(f'{memoria_dir}/credencial_enc_key_tienda.md', 'w') as f:
    f.write(f'---\nkind: fact\ntags: [seguridad, pgcrypto, encryption]\nupdated: {datetime.now().isoformat()}Z\n---\n\n# credencial:enc_key_tienda\n\n{enc_key}\n')

print('Actualización completa de Bóveda Milos finalizada con éxito.')
