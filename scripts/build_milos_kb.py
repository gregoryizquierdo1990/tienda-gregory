import json

with open('/tmp/products_cost_comparison.json') as f:
    products = json.load(f)

products.sort(key=lambda x: (x['tipo'], x['nombre']))

tasa_bcv = 919.822
tasa_usdt = 1150.40
factor = tasa_usdt / tasa_bcv

md_content = """# 📚 BASE DE CONOCIMIENTO OPERATIVO Y FINANCIERO
## AGENTE DE INTELIGENCIA ARTIFICIAL: MILOS
### Tienda Digital Gregory - Streaming, Cuentas, Servicios y APKs
**Última Actualización:** 24 de Noviembre de 2026  
**Versión del Modelo de Datos:** 2.5 (Post-Migración 75)  

---

## 🏢 1. IDENTIDAD Y ESTRUCTURA DEL NEGOCIO

* **Propietario y Administrador Central:** Gregory Izquierdo.
* **Nombre de la Plataforma:** Tienda Gregory (Panel Administrativo, Tienda Web y PWA).
* **Naturaleza del Negocio:** Venta y distribución de suscripciones digitales de streaming (cuentas completas y perfiles individuales), licencias de software, servicios de música, inteligencia artificial y aplicaciones APK con códigos de activación/PIN.
* **Canales de Atención:**
  - **Tienda Central (Gregory / Admin):** Atiende clientes directos y administra la plataforma general.
  - **Red de Revendedores Oficiales:** Revendedores autorizados (ej. Pablo González, Nelson Bustamante, etc.) que gestionan sus propios clientes o clientes asignados por la administración central.

---

## 💱 2. POLÍTICA CAMBIARIA Y ESTRUCTURA DE COSTOS

El negocio opera en un entorno bimonetario (Bolívares venezolanos y Dólares/USDT):

* **Tasa Oficial BCV:** `919.8220 Bs / USD`
* **Tasa USDT (Binance / Paralelo):** `1,150.40 Bs / USDT`
* **Diferencial / Brecha Cambiaria:** `+25.07%`
* **Factor de Conversión:** 
  $$\\text{Factor} = \\frac{\\text{Tasa USDT}}{\\text{Tasa BCV}} = \\frac{1,150.40}{919.8220} \\approx 1.25067676$$

### Fórmulas Financieras Oficiales
1. **Costo Real en Bolívares (Bs):**
   $$\\text{Costo Bs} = \\text{Costo Proveedor (USDT)} \\times 1,150.40$$
2. **Costo Equivalente en Dólares (Costo BCV en Tienda):**
   $$\\text{Nuevo Costo (\\$)} = \\frac{\\text{Costo Proveedor (USDT)} \\times 1,150.40}{919.8220} = \\text{Costo USDT} \\times 1.25067676$$
3. **Ganancia Neta por Venta:**
   $$\\text{Ganancia} = \\text{Precio de Venta} - \\text{Nuevo Costo (\\$)}$$
4. **Margen de Ganancia (%):**
   $$\\text{Margen} = \\left( \\frac{\\text{Precio de Venta} - \\text{Nuevo Costo (\\$)}}{\\text{Precio de Venta}} \\right) \\times 100$$

### Ejemplos Prácticos de Referencia:
* **Perfil Netflix Normal:**
  - Costo Proveedor: `2.60 USDT`
  - Costo Bs: `2.60 * 1,150.40 = Bs. 2,991.04`
  - Nuevo Costo en $: `2,991.04 / 919.8220 = $3.25` *(Anterior: $3.12)*
  - PVP Venta: `$6.00` | Ganancia Neta: `+$2.75` | Margen: `46%`
* **Cuenta Madre Netflix (Completa):**
  - Costo Proveedor: `13.00 USDT`
  - Costo Bs: `13.00 * 1,150.40 = Bs. 14,955.20`
  - Nuevo Costo en $: `14,955.20 / 919.8220 = $16.26` *(Anterior: $15.59)*
  - PVP Venta: `$19.00` | Ganancia Neta: `+$2.74` | Margen: `14%`

---

## 👥 3. NIVELES DE CLIENTES Y TARIFAS DE VENTA

1. **Cliente Final (PVP):**
   - Venta al detal para el público general.
   - Pagos recibidos en Bolívares (Pago Móvil a tasa BCV) o Efectivo/Binance.
   - Margen promedio: **50% al 80%**.
2. **Revendedor Oficial (Precio Revendedor):**
   - Venta mayorista para distribuidores registrados en la tienda.
   - Pagan utilizando su saldo en **Zeny (ZP)** prepagado en la tienda.
   - Margen del revendedor: Entre **20% y 40%** de descuento respecto al PVP.
3. **Binance Pay (Precio Binance):**
   - Clientes que pagan directamente con criptomonedas USDT en Binance.
   - Precio ajustado a la paridad cambiaria USDT/BCV.

---

## 📦 4. CATÁLOGO COMPLETO DE PRODUCTOS Y SERVICIOS

"""

cats = [
    ('📺 Pantallas y Perfiles (Streaming)', [p for p in products if p['tipo'] == 'pantalla' and not p['nombre'].startswith('3 CUENTAS')]),
    ('👑 Cuentas Completas (Streaming)', [p for p in products if p['tipo'] == 'cuenta_completa' and not p['nombre'].startswith('3 CUENTAS')]),
    ('🍿 Combos de Streaming', [p for p in products if p['tipo'] == 'combo']),
    ('⚡ Servicios, APKs y Herramientas', [p for p in products if p['tipo'] == 'servicio']),
    ('📦 Packs por Lote (3 Cuentas)', [p for p in products if p['nombre'].startswith('3 CUENTAS')])
]

for title, prods in cats:
    md_content += f'### {title} ({len(prods)} productos)\n\n'
    md_content += '| Producto | Costo USDT | Costo Ant. ($) | Nuevo Costo ($) | Costo en Bs. | PVP ($) | Ganancia PVP | Margen | Precio Rev. ($) | Ganancia Rev. | Precio Binance ($) |\n'
    md_content += '| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |\n'
    for p in prods:
        c_u = f"${p['costo_usdt']:.2f}"
        c_ant = f"${p['costo_anterior']:.2f}"
        c_new = f"${p['nuevo_costo']:.2f}"
        c_bs = f"Bs. {p['costo_bs_real']:,.2f}"
        pvp = f"${p['pvp']:.2f}"
        g_pvp = f"{p['ganancia_pvp']:+.2f}"
        margen = p['margen_pvp']
        rvd = f"${p['rvd']:.2f}"
        g_rvd = f"{p['ganancia_rvd']:+.2f}"
        bin_p = f"${p['binance']:.2f}"
        md_content += f"| **{p['nombre']}** | {c_u} | {c_ant} | **{c_new}** | {c_bs} | {pvp} | **{g_pvp}** | {margen} | {rvd} | {g_rvd} | {bin_p} |\n"
    md_content += '\n\n'

md_content += """---

## 🔐 5. PROTOCOLOS DE ENTREGA DE CREDENCIALES Y SERVICIOS

### A. Pantallas / Perfiles Individuales
* **Datos requeridos:** Correo de la cuenta madre, clave de acceso, nombre exacto del perfil asignado y PIN de 4 dígitos si está protegido.
* **Regla estricta:** El cliente solo puede ingresar en un (1) dispositivo simultáneo y no puede modificar contraseñas ni nombres de perfiles.

### B. Cuentas Completas
* **Datos requeridos:** Correo electrónico exclusivo y contraseña.
* **Control:** El cliente tiene control completo de los perfiles disponibles para su grupo familiar.

### C. Aplicaciones APK (XuperTv, ReelShort, DramaBox, CineFlix, SupTv, Movibox, etc.)
* **Naturaleza del servicio:** No utilizan correo ni contraseña tradicional.
* **Forma de entrega:** Se entrega únicamente un **Código PIN / Código de Activación** generado desde la interfaz externa del proveedor.
* **Modelos:**
  - **Licencia 30 / 60 días:** Acceso completo por el período contratado.
  - **Modo Demo (24 Horas):** Código temporal de cortesía para pruebas del cliente.

### D. Asignación a Revendedores
* Si un cliente registrado es asignado a un revendedor (ejemplo: *Jesús Pereira* asignado a *Pablo González*):
  - El revendedor es responsable de la atención directa, soporte y carga de credenciales/PIN.
  - Las renovaciones y comisiones se computan automáticamente en la cuenta del revendedor asignado.

---
*Documento autogenerado para Milos - Base de Conocimiento Central de la Tienda de Gregory Izquierdo.*
"""

kb_path = '/home/admin1/Documentos/tienda-gregory/conocimiento_ia/BASE_CONOCIMIENTO_MILOS_TIENDA_GREGORY.md'
with open(kb_path, 'w', encoding='utf-8') as f:
    f.write(md_content)

print(f'Base de conocimiento para Milos creada con éxito en: {kb_path}')
