# 📚 BASE DE CONOCIMIENTO OPERATIVO Y FINANCIERO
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
  $$\text{Factor} = \frac{\text{Tasa USDT}}{\text{Tasa BCV}} = \frac{1,150.40}{919.8220} \approx 1.25067676$$

### Fórmulas Financieras Oficiales
1. **Costo Real en Bolívares (Bs):**
   $$\text{Costo Bs} = \text{Costo Proveedor (USDT)} \times \text{Tasa USDT}$$
2. **Costo Equivalente en Dólares (Costo BCV en Tienda):**
   $$\text{Nuevo Costo (\$)} = \frac{\text{Costo Proveedor (USDT)} \times \text{Tasa USDT}}{\text{Tasa BCV}} = \text{Costo USDT} \times \text{Factor}$$
3. **Ganancia Bruta por Venta:**
   $$\text{Ganancia Bruta} = \text{Precio de Venta} - \text{Nuevo Costo (\$)}$$
4. **Margen de Ganancia (%):**
   $$\text{Margen} = \left( \frac{\text{Precio de Venta} - \text{Nuevo Costo (\$)}}{\text{Precio de Venta}} \right) \times 100$$
5. **Esquema Oficial de Distribución del 100% de la Ganancia Bruta (50 / 25 / 25):**
   - **50% Ganancia Personal / Pago Gregory (Dueño):** Retiro y dividendo directo del propietario.
   - **25% Caja Operativa del Negocio:** Mantenimiento de servidores, pasarelas, bots y crecimiento.
   - **25% Fondo de Reserva Estratégica y Garantías:** Cobertura de reposiciones, caídas y contingencias.
   - **0% Comisiones por venta a revendedores:** Los revendedores (incluyendo a Pablo González) monetizan por su propio margen comercial independiente (PVP - Precio Revendedor) y por la cartera de clientes asignada.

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
  $$\text{Nuevo Costo (\$)} = \text{round}\left(\frac{\text{Costo USDT} \times \text{Tasa USDT}}{\text{Tasa BCV}}, 2\right)$$
  $$\text{Costo Bs} = \text{round}(\text{Costo USDT} \times \text{Tasa USDT}, 2)$$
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

### 📺 Pantallas y Perfiles (Streaming) (26 productos)

| Producto | Costo USDT | Costo Ant. ($) | Nuevo Costo ($) | Costo en Bs. | PVP ($) | Ganancia PVP | Margen | Precio Rev. ($) | Ganancia Rev. | Precio Binance ($) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **4 PERFIL EXTRA NETFLIX 30 DIAS** | $15.20 | $18.23 | **$19.01** | Bs. 17,486.08 | $24.04 | **+5.03** | 21% | $22.11 | +3.10 | $18.44 |
| **Amazon Prime Video** | $0.49 | $0.59 | **$0.61** | Bs. 563.70 | $2.53 | **+1.92** | 76% | $1.81 | +1.20 | $1.51 |
| **Crunchyroll Fan** | $0.30 | $0.36 | **$0.38** | Bs. 345.12 | $3.02 | **+2.64** | 87% | $2.12 | +1.74 | $1.77 |
| **DISNEY PERFIL 15 DIAS** | $0.50 | $0.60 | **$0.63** | Bs. 575.20 | $2.50 | **+1.87** | 75% | $2.08 | +1.45 | $1.73 |
| **DRAMA BOX CTA C  30 DIAS** | $1.50 | $1.80 | **$1.88** | Bs. 1,725.60 | $3.00 | **+1.12** | 37% | $1.30 | -0.58 | $1.50 |
| **Disney+ Premium** | $1.00 | $1.20 | **$1.25** | Bs. 1,150.40 | $5.00 | **+3.75** | 75% | $3.32 | +2.07 | $2.77 |
| **FLUJOTV PERFIL 180+30 DIAS** | $6.00 | $7.19 | **$7.50** | Bs. 6,902.40 | $25.42 | **+17.92** | 70% | $17.39 | +9.89 | $14.51 |
| **FLUJOTV PERFIL 365+60 DIAS** | $12.00 | $14.39 | **$15.01** | Bs. 13,804.80 | $50.82 | **+35.81** | 70% | $35.78 | +20.77 | $29.84 |
| **FLUJOTV PERFIL 60 DIAS** | $2.00 | $2.40 | **$2.50** | Bs. 2,300.80 | $8.50 | **+6.00** | 71% | $6.30 | +3.80 | $5.25 |
| **FLUJOTV PERFIL 90 DIAS** | $3.00 | $3.60 | **$3.75** | Bs. 3,451.20 | $12.51 | **+8.76** | 70% | $8.50 | +4.75 | $7.09 |
| **Flujo TV** | $1.00 | $1.20 | **$1.25** | Bs. 1,150.40 | $4.50 | **+3.25** | 72% | $3.30 | +2.05 | $2.75 |
| **Max Estándar** | $0.60 | $0.72 | **$0.75** | Bs. 690.24 | $3.00 | **+2.25** | 75% | $1.90 | +1.15 | $1.58 |
| **Netflix** | $2.60 | $3.12 | **$3.25** | Bs. 2,991.04 | $6.00 | **+2.75** | 46% | $3.80 | +0.55 | $3.50 |
| **Paramount+** | $0.50 | $0.60 | **$0.63** | Bs. 575.20 | $3.00 | **+2.37** | 79% | $2.23 | +1.60 | $1.86 |
| **Perfil Extra Netflix** | $3.80 | $4.56 | **$4.75** | Bs. 4,371.52 | $8.00 | **+3.25** | 41% | $5.70 | +0.95 | $4.50 |
| **SPOTIFY 30 DIAS ALQUILER** | $2.20 | $2.64 | **$2.75** | Bs. 2,530.88 | $5.66 | **+2.91** | 51% | $4.65 | +1.90 | $3.88 |
| **SPOTIFY 60 DIAS ALQUILER** | $4.40 | $5.28 | **$5.50** | Bs. 5,061.76 | $10.80 | **+5.30** | 49% | $9.05 | +3.55 | $7.54 |
| **TELELATINO PERFIL 180 DIAS** | $6.00 | $7.19 | **$7.50** | Bs. 6,902.40 | $24.42 | **+16.92** | 69% | $17.89 | +10.39 | $14.92 |
| **TELELTINO PERFIL 90 DIAS** | $3.00 | $3.60 | **$3.75** | Bs. 3,451.20 | $12.21 | **+8.46** | 69% | $8.95 | +5.20 | $7.46 |
| **Telelatino** | $1.00 | $1.20 | **$1.25** | Bs. 1,150.40 | $4.50 | **+3.25** | 72% | $3.30 | +2.05 | $2.75 |
| **UNIVERSAL PERFIL 30 DIAS** | $0.50 | $0.60 | **$0.63** | Bs. 575.20 | $3.03 | **+2.40** | 79% | $2.23 | +1.60 | $1.86 |
| **VIKI RAKUTEN PERFIL 30 DIAS** | $0.50 | $0.60 | **$0.63** | Bs. 575.20 | $3.03 | **+2.40** | 79% | $2.23 | +1.60 | $1.86 |
| **VIX PERFIL 15 DIAS** | $0.05 | $0.06 | **$0.06** | Bs. 57.52 | $1.25 | **+1.19** | 95% | $0.85 | +0.79 | $0.71 |
| **ViX Premium** | $0.10 | $0.12 | **$0.13** | Bs. 115.04 | $2.50 | **+2.37** | 95% | $1.70 | +1.57 | $1.42 |
| **YOUTUBE PREMIUM 30 DIAS** | $1.70 | $2.04 | **$2.13** | Bs. 1,955.68 | $3.11 | **+0.98** | 32% | $2.71 | +0.58 | $2.26 |
| **YOUTUBE PREMIUM 60 DIAS** | $3.40 | $4.08 | **$4.25** | Bs. 3,911.36 | $5.13 | **+0.88** | 17% | $4.77 | +0.52 | $3.98 |


### 👑 Cuentas Completas (Streaming) (20 productos)

| Producto | Costo USDT | Costo Ant. ($) | Nuevo Costo ($) | Costo en Bs. | PVP ($) | Ganancia PVP | Margen | Precio Rev. ($) | Ganancia Rev. | Precio Binance ($) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **CRUNCHYROLL CTA COMPLETA 30 DIAS** | $1.49 | $1.79 | **$1.86** | Bs. 1,714.10 | $7.10 | **+5.24** | 74% | $5.10 | +3.24 | $4.25 |
| **DEEZER  CTA C 30 DIAS** | $1.40 | $1.68 | **$1.75** | Bs. 1,610.56 | $3.09 | **+1.34** | 43% | $2.59 | +0.84 | $2.16 |
| **DISNEY PREMIUM CTA C 30 DIAS** | $7.00 | $8.39 | **$8.75** | Bs. 8,052.80 | $11.98 | **+3.23** | 27% | $10.67 | +1.92 | $8.90 |
| **EMBY CTA C 30 DIAS** | $2.50 | $3.00 | **$3.13** | Bs. 2,876.00 | $5.17 | **+2.04** | 39% | $4.36 | +1.23 | $3.63 |
| **FLUJOTV CTA C 180+30  DIAS** | $18.00 | $21.58 | **$22.51** | Bs. 20,707.20 | $51.24 | **+28.73** | 56% | $41.17 | +18.66 | $34.34 |
| **FLUJOTV CTA C 30 DIAS** | $3.00 | $3.60 | **$3.75** | Bs. 3,451.20 | $9.21 | **+5.46** | 59% | $7.15 | +3.40 | $5.96 |
| **FLUJOTV CTA C 365+60 DIAS** | $36.00 | $43.17 | **$45.02** | Bs. 41,414.40 | $102.47 | **+57.45** | 56% | $82.34 | +37.32 | $68.67 |
| **JELLYFIN CTA C 30 DIAS** | $2.50 | $3.00 | **$3.13** | Bs. 2,876.00 | $5.17 | **+2.04** | 39% | $4.36 | +1.23 | $3.63 |
| **MAX CTA C ALQUILER  30 DIAS** | $1.99 | $2.39 | **$2.49** | Bs. 2,289.30 | $8.00 | **+5.51** | 69% | $5.53 | +3.04 | $4.61 |
| **MAX CUENTA COMPLETA 30 DIAS** | $3.00 | $3.60 | **$3.75** | Bs. 3,451.20 | $8.00 | **+4.25** | 53% | $5.89 | +2.14 | $4.91 |
| **NETFLIX CUENTA COMPLETA 30 DIAS** | $13.00 | $15.59 | **$16.26** | Bs. 14,955.20 | $19.00 | **+2.74** | 14% | $17.18 | +0.92 | $14.33 |
| **PARAMOUNT CTA C  ALQUILER 30 DIAS** | $1.99 | $2.39 | **$2.49** | Bs. 2,289.30 | $7.13 | **+4.64** | 65% | $5.46 | +2.97 | $4.55 |
| **PARAMOUNT CTA C 30 DIAS** | $3.00 | $3.60 | **$3.75** | Bs. 3,451.20 | $7.21 | **+3.46** | 48% | $5.90 | +2.15 | $4.92 |
| **PLEX CTA C 30 DIAS** | $2.00 | $2.40 | **$2.50** | Bs. 2,300.80 | $4.64 | **+2.14** | 46% | $3.88 | +1.38 | $3.23 |
| **PRIME VIDEO CTA C 30 DIAS** | $2.99 | $3.59 | **$3.74** | Bs. 3,439.70 | $6.71 | **+2.97** | 44% | $5.70 | +1.96 | $4.75 |
| **TELELATINO CTA C  180 DIAS** | $18.00 | $21.58 | **$22.51** | Bs. 20,707.20 | $42.74 | **+20.23** | 47% | $35.67 | +13.16 | $29.75 |
| **TELELATINO CTA C 30 DIAS** | $3.00 | $3.60 | **$3.75** | Bs. 3,451.20 | $8.21 | **+4.46** | 54% | $6.70 | +2.95 | $5.59 |
| **TELELATINO CTA C 90 DIAS** | $9.00 | $10.79 | **$11.26** | Bs. 10,353.60 | $20.61 | **+9.35** | 45% | $17.08 | +5.82 | $14.25 |
| **UNIVERSAL CTA C 30 DIAS** | $2.50 | $3.00 | **$3.13** | Bs. 2,876.00 | $7.17 | **+4.04** | 56% | $5.58 | +2.45 | $4.65 |
| **VIKI RAKUTEN CTA C 30 DIAS** | $2.50 | $3.00 | **$3.13** | Bs. 2,876.00 | $7.17 | **+4.04** | 56% | $5.58 | +2.45 | $4.65 |


### 🍿 Combos de Streaming (0 productos)

| Producto | Costo USDT | Costo Ant. ($) | Nuevo Costo ($) | Costo en Bs. | PVP ($) | Ganancia PVP | Margen | Precio Rev. ($) | Ganancia Rev. | Precio Binance ($) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |


### ⚡ Servicios, APKs y Herramientas (28 productos)

| Producto | Costo USDT | Costo Ant. ($) | Nuevo Costo ($) | Costo en Bs. | PVP ($) | Ganancia PVP | Margen | Precio Rev. ($) | Ganancia Rev. | Precio Binance ($) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **CANVA 180 DIAS** | $3.40 | $4.08 | **$4.25** | Bs. 3,911.36 | $12.23 | **+7.98** | 65% | $9.17 | +4.92 | $7.64 |
| **CANVA 30 DIAS** | $0.90 | $1.08 | **$1.13** | Bs. 1,035.36 | $2.56 | **+1.43** | 56% | $2.06 | +0.93 | $1.72 |
| **CANVA 90 DIAS** | $1.80 | $2.16 | **$2.25** | Bs. 2,070.72 | $7.12 | **+4.87** | 68% | $5.37 | +3.12 | $4.48 |
| **CAPCUT APK** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **COMBO 1 (NETFLIX +VIX)** | $2.70 | $3.24 | **$3.38** | Bs. 3,106.08 | $7.65 | **+4.27** | 56% | $5.48 | +2.10 | $4.57 |
| **COMBO 2 (NETFLIX+PRIME)** | $3.09 | $3.71 | **$3.86** | Bs. 3,554.74 | $7.00 | **+3.14** | 45% | $6.01 | +2.15 | $5.01 |
| **COMBO 3 (NETFLIX + MAX)** | $3.20 | $3.84 | **$4.00** | Bs. 3,681.28 | $8.00 | **+4.00** | 50% | $5.81 | +1.81 | $4.84 |
| **COMBO 4 (NETFLIX + DISNEY)** | $3.60 | $4.32 | **$4.50** | Bs. 4,141.44 | $9.90 | **+5.40** | 55% | $7.24 | +2.74 | $6.04 |
| **COMBO 5 (NETFLIX + PARAMOUNT)** | $3.10 | $3.72 | **$3.88** | Bs. 3,566.24 | $8.00 | **+4.12** | 52% | $6.20 | +2.32 | $5.17 |
| **COMBO 6 (NETFLIX +CRUNCHYROLL)** | $3.10 | $3.72 | **$3.88** | Bs. 3,566.24 | $8.13 | **+4.25** | 52% | $6.20 | +2.32 | $5.17 |
| **CineFlix Pro** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **DRAMA BOX APK** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **DigitalVision** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **Duolingo** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **FREEREELS APK** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **GEMINIS PRO 6 meses** | $3.00 | $3.00 | **$3.75** | Bs. 3,451.20 | $4.00 | **+0.25** | 6% | $3.50 | -0.25 | $3.00 |
| **Grok** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **Movibox** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **PAQUETE OFFICE 365 30 DIAS** | $1.20 | $1.20 | **$1.50** | Bs. 1,380.48 | $2.80 | **+1.30** | 46% | $2.30 | +0.80 | $1.50 |
| **PICSART APK** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **Perplexity** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **REELSHORT APK** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **SPOTIFY PREMIUM APK** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **SupTv** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **VIX CTA C 30 DIAS** | $0.50 | $0.60 | **$0.63** | Bs. 575.20 | $5.03 | **+4.40** | 87% | $3.53 | +2.90 | $2.94 |
| **XuperTv** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |
| **YOUTUBE PREMIUM APK** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $2.00 | **+0.81** | 40% | $1.30 | +0.11 | $1.00 |
| **supertv-argentina** | $0.95 | $0.00 | **$1.19** | Bs. 1,092.88 | $3.00 | **+1.81** | 60% | $2.00 | +0.81 | $1.20 |


### 📦 Packs por Lote (3 Cuentas) (5 productos)

| Producto | Costo USDT | Costo Ant. ($) | Nuevo Costo ($) | Costo en Bs. | PVP ($) | Ganancia PVP | Margen | Precio Rev. ($) | Ganancia Rev. | Precio Binance ($) |
| :--- | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: | :---: |
| **3 CUENTAS CRUNCHYROOL 30 DIAS** | $4.47 | $5.36 | **$5.59** | Bs. 5,142.29 | $14.31 | **+8.72** | 61% | $11.29 | +5.70 | $9.42 |
| **3 CUENTAS MAX 30 DIAS** | $5.97 | $7.16 | **$7.47** | Bs. 6,867.89 | $18.41 | **+10.94** | 59% | $14.64 | +7.17 | $12.21 |
| **3 CUENTAS PARAMOUNT 30 DIAS** | $9.00 | $10.79 | **$11.26** | Bs. 10,353.60 | $18.61 | **+7.35** | 39% | $16.08 | +4.82 | $13.41 |
| **3 CUENTAS PRIME 30 DIAS** | $8.97 | $10.76 | **$11.22** | Bs. 10,319.09 | $18.62 | **+7.40** | 40% | $16.14 | +4.92 | $13.46 |
| **3 CUENTAS VIX 30 DIAS** | $1.50 | $1.80 | **$1.88** | Bs. 1,725.60 | $10.10 | **+8.22** | 81% | $7.10 | +5.22 | $5.92 |


---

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

### D. Asignación de Clientes: Modelo Orgánico Sede Central vs. Enlaces de Revendedor (Opción 1)
* **1. Clientes Orgánicos Web (Sede Central):**
  - Todo nuevo cliente que se registre directamente en la tienda web (sin enlace de referido) pertenece exclusivamente a **Sede Central** (`vendedor_id = null`, `vendedor_nombre = null`).
  - Estos clientes autogestionan su pago visualizando las cuentas bancarias oficiales de la tienda (BNC, Pago Móvil, Binance, etc.) y pagan a Sede Central.
  - El 100% de la ganancia neta se distribuye bajo el esquema oficial: **50% Gregory (Dueño) / 25% Caja Operativa / 25% Reserva Estratégica**.
  - **No genera comisiones ni compromisos de pago con ningún revendedor.**
* **2. Clientes de Revendedores (Enlaces de Referido y Venta Directa):**
  - **Por Enlace de Referido:** Si un cliente ingresa mediante el enlace oficial de un revendedor (ej. `tienda.com/?ref=pablo` o `?ref=RVD:1001`), el sistema detecta el parámetro y asigna automáticamente al cliente a la cartera de ese revendedor.
  - **Por Venta Directa:** El revendedor cobra a sus clientes a su propio banco / Pago Móvil personal al precio PVP que él decida, y luego entra a la tienda a comprarle a Sede Central a precio mayorista (usando su tarjeta Zeny o saldo).
* **3. Excepción Estricta (Ascenso a Revendedor):**
  - Todo usuario que ascienda o sea promovido a **Revendedor Oficial** (`es_revendedor = true`) queda bajo la **total tutoría, supervisión y control exclusivo de la Sede Central (Gregory Izquierdo / Admin)**.
  - Para los revendedores no existen intermediarios (`vendedor_id = null`, `vendedor_nombre = null`), reportando y operando directamente con Sede Central.

---
*Documento autogenerado para Milos - Base de Conocimiento Central de la Tienda de Gregory Izquierdo.*
