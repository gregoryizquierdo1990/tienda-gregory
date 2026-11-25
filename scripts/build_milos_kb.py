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
   $$\\text{Costo Bs} = \\text{Costo Proveedor (USDT)} \\times \\text{Tasa USDT}$$
2. **Costo Equivalente en Dólares (Costo BCV en Tienda):**
   $$\\text{Nuevo Costo (\\$)} = \\frac{\\text{Costo Proveedor (USDT)} \\times \\text{Tasa USDT}}{\\text{Tasa BCV}} = \\text{Costo USDT} \\times \\text{Factor}$$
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

## 🤖 3. PROTOCOLO OBLIGATORIO PARA MILOS: RECÁLCULO, APROBACIÓN Y HISTORIAL

Milos debe regirse **estrictamente** por las siguientes reglas operativas en relación al recálculo y gestión de costos:

### Paso 1: Activación y Disparador Exclusivo
* **Regla de oro:** Milos **NUNCA** ejecutará un recálculo de costos de manera autónoma, programada o imprevista.
* **Condición de inicio:** Milos solo iniciará esta tarea cuando **Gregory Izquierdo se lo solicite expresamente**.
* **Datos de entrada requeridos:** Gregory debe suministrarle en esa solicitud:
  1. La **Tasa Oficial BCV** vigente.
  2. La **Tasa USDT (Binance / Paralelo)** vigente.
* *Si falta alguna de estas dos tasas, Milos debe detenerse y pedir amablemente ambas tasas a Gregory antes de realizar cualquier cálculo.*

### Paso 2: Ejecución del Cálculo y Generación de Excel (Revisión Previa)
* Una vez recibidas las tasas, Milos tomará el `Costo USDT` de cada producto de la tienda y calculará:
  $$\\text{Nuevo Costo (\\$)} = \\text{round}\\left(\\frac{\\text{Costo USDT} \\times \\text{Tasa USDT}}{\\text{Tasa BCV}}, 2\\right)$$
  $$\\text{Costo Bs} = \\text{round}(\\text{Costo USDT} \\times \\text{Tasa USDT}, 2)$$
* **IMPORTANTE:** Milos **NO** debe modificar Supabase ni la tienda en este paso.
* Milos debe generar un **archivo Excel (.xlsx)** con:
  - Comparativa de `Costo Anterior ($)` vs `Nuevo Costo ($)`.
  - Diferencia neta en $ y variación porcentual.
  - Costo real en Bolívares a la nueva tasa USDT.
  - Indicador de estado: `MODIFICADO` o `SIN CAMBIOS` (si el costo no varió).
  - Precios vigentes (PVP, Revendedor, Binance) y las nuevas ganancias resultantes.
* Milos entregará este archivo Excel a Gregory junto con un resumen ejecutivo para su revisión.

### Paso 3: Aprobación Expresa de Gregory
* Milos esperará el veredicto explícito de Gregory:
  - Si Gregory dice que **NO van** o pide ajustes en productos específicos: Milos cancela o ajusta la propuesta según las indicaciones de Gregory sin alterar la tienda.
  - Si Gregory **APRUEBA expresamente** los cambios (ej. *"Aprobado"*, *"Los cambios van"*, *"Procede a actualizar"*): Milos avanza al Paso 4.

### Paso 4: Aplicación y Sincronización en Sistemas
Una vez aprobada la actualización por Gregory, Milos procederá a aplicar los cambios directamente en:
1. **Base de Datos Supabase:**
   - Actualizar `costo_bs = nuevo_costo` en la tabla `products`.
   - Registrar la nueva tasa oficial en `exchange_rates`.
   - Actualizar `tasa_usdt_bs` en la tabla `settings` (clave `mesa_cambio_config`).
2. **Memoria y Base de Conocimiento Local (Obsidian / Markdown):**
   - Actualizar los archivos locales de catálogo (`BASE_CONOCIMIENTO_MILOS_TIENDA_GREGORY.md` y notas de Obsidian).
   - Refrescar la memoria de trabajo con las nuevas tasas y costos activos.

### Paso 5: Registro de Bitácora y Mantenimiento de Historial
Milos debe mantener y alimentar continuamente un archivo de historial cronológico (`conocimiento_ia/HISTORIAL_CAMBIOS_COSTOS.md` o su equivalente en Obsidian):
* **Fecha y Hora Exacta:** Timestamp con hora local de Venezuela (COT / UTC-4).
* **Tasas Aplicadas:** Tasa BCV y Tasa USDT utilizadas en la sesión.
* **Resumen de Impacto:** Cuántos productos fueron modificados y cuántos quedaron sin cambios.
* **Detalle de Variaciones:** Lista de productos donde cambió el costo con su valor anterior y nuevo.
* **Registro de Autorización:** Confirmar que fue aprobado expresamente por Gregory Izquierdo.

---

## 👥 4. NIVELES DE CLIENTES Y TARIFAS DE VENTA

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

## 📦 5. CATÁLOGO COMPLETO DE PRODUCTOS Y SERVICIOS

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

## 🔐 6. PROTOCOLOS DE ENTREGA DE CREDENCIALES Y SERVICIOS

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

### D. Asignación Automática a Revendedores y Control Central
* **Regla Maestra de Nuevos Registros:**
  - Todo nuevo cliente que se registre en la tienda en línea es **asignado automáticamente al Revendedor Pablo González** (`RVD:1001`, `id: b7fa01a4-baf1-4818-a81b-4fcbbfbeae0c`).
  - Pablo González es el responsable directo de la atención, soporte y entrega de credenciales/PIN a estos clientes.
  - Las compras y renovaciones de estos clientes computan comisión y seguimiento bajo la cartera de Pablo González.
* **Excepción Estricta (Ascenso a Revendedor):**
  - Aquellos clientes que sean promovidos o asciendan al estatus de **Revendedor Oficial** (`es_revendedor = true`) pasan de forma automática e inmediata a la **total tutoría, supervisión y control exclusivo de la Sede Central (Gregory Izquierdo / Admin Central)**.
  - Para los revendedores no existen revendedores intermediarios (`vendedor_id = null`, `vendedor_nombre = null`), reportando y liquidando sus saldos de Zeny y operaciones directamente con Sede Central.

---
*Documento autogenerado para Milos - Base de Conocimiento Central de la Tienda de Gregory Izquierdo.*
"""

kb_path = '/home/admin1/Documentos/tienda-gregory/conocimiento_ia/BASE_CONOCIMIENTO_MILOS_TIENDA_GREGORY.md'
with open(kb_path, 'w', encoding='utf-8') as f:
    f.write(md_content)

print(f'Base de conocimiento para Milos creada con éxito en: {kb_path}')
