#!/usr/bin/env python3
# ==============================================================================
# SCRIPT DE SINCRONIZACIÓN AUTOMÁTICA EN VIVO PARA MILOS
# Tienda Digital Gregory Izquierdo -> Bóveda de Obsidian
# ==============================================================================
# Este script se conecta directamente a la API de Supabase con permisos de
# Administrador (Service Role), extrae los datos actualizados de:
#   1. Cuentas Madres (descifrando contraseñas con ENC_KEY vía GPG)
#   2. Perfiles en Inventario (descifrando pines, estado y clientes)
#   3. Revendedores Oficiales y Tarjetas / Monederos Zeny
#   4. Catálogo de Productos y Precios
# Y regenera las notas en Obsidian de forma instantánea.
# ==============================================================================

import urllib.request, json, subprocess, base64, os
from datetime import datetime

U = 'https://tevjiqnnnjnakftrjgud.supabase.co'
K = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6InRldmppcW5ubmpuYWtmdHJqZ3VkIiwicm9sZSI6InNlcnZpY2Vfcm9sZSIsImlhdCI6MTc5MTUyMjk3OSwiZXhwIjoyMTA3MDk4OTc5fQ.adHOcFGaurasJvC6raV4DClFw2d27hfgtpwSREPVx28'
enc_key = '9bf668439206b6aefa0d5bfc65b368b5153ea1c28ae20e673a4917978b41f73a'

headers = {
    'apikey': K,
    'Authorization': f'Bearer {K}',
    'Content-Type': 'application/json'
}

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

def fetch(endpoint):
    req = urllib.request.Request(f'{U}/rest/v1/{endpoint}', headers=headers)
    with urllib.request.urlopen(req) as resp:
        return json.loads(resp.read().decode())

def main():
    print(f'[{datetime.now().strftime("%Y-%m-%d %H:%M:%S")}] Iniciando sincronización en vivo para Milos...')
    
    # 1. Fetching
    customers = fetch('customers?select=*&order=creado.desc')
    mothers = fetch('mother_accounts?select=*&order=plataforma.asc,correo.asc')
    profiles = fetch('profiles_inventory?select=*&order=created_at.desc')
    zeny_cards = fetch('zeny_cards?select=*&order=created_at.desc')
    
    resellers = [c for c in customers if c.get('es_revendedor') or (c.get('codigo_identificacion') or '').startswith('RVD')]
    zeny_customers = [c for c in customers if float(c.get('zeny_balance') or 0) > 0]
    
    profiles_by_mother = {}
    for p in profiles:
        m_id = p.get('mother_id')
        if m_id not in profiles_by_mother:
            profiles_by_mother[m_id] = []
        profiles_by_mother[m_id].append(p)

    # 2. Generar Directorio Revendedores
    resellers_md = f"""# 🤝 DIRECTORIO DE REVENDEDORES Y MONEDEROS ZENY
## Tienda Digital Gregory Izquierdo - Memoria Operativa para Milos
**Última Sincronización:** {datetime.now().strftime('%d/%m/%Y %H:%M:%S')}  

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

    # 3. Generar Inventario Cuentas Madres
    mothers_md = f"""# 👑 INVENTARIO EN TIEMPO REAL: CUENTAS MADRES Y PERFILES
## Tienda Digital Gregory Izquierdo - Memoria Operativa para Milos
**Última Sincronización:** {datetime.now().strftime('%d/%m/%Y %H:%M:%S')}  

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

    # Guardar en las rutas
    destinos = [
        ('/home/admin1/Documentos/Boveda-Milos/Milos/conocimiento_ia/DIRECTORIO_REVENDEDORES_Y_ZENY.md', resellers_md),
        ('/home/admin1/Documentos/Boveda-Milos/Milos/conocimiento_ia/INVENTARIO_CUENTAS_MADRES_Y_PERFILES.md', mothers_md),
        ('/home/admin1/Documentos/tienda-gregory/conocimiento_ia/DIRECTORIO_REVENDEDORES_Y_ZENY.md', resellers_md),
        ('/home/admin1/Documentos/tienda-gregory/conocimiento_ia/INVENTARIO_CUENTAS_MADRES_Y_PERFILES.md', mothers_md)
    ]
    for path, content in destinos:
        os.makedirs(os.path.dirname(path), exist_ok=True)
        with open(path, 'w', encoding='utf-8') as f:
            f.write(content)
        print(f'✅ Actualizado: {path}')

    print(f'🚀 Sincronización completada exitosamente a las {datetime.now().strftime("%H:%M:%S")}.')

if __name__ == '__main__':
    main()
