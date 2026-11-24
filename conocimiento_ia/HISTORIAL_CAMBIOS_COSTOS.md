# 📜 HISTORIAL DE ACTUALIZACIONES Y AUDITORÍA DE COSTOS
## Tienda Digital Gregory Izquierdo - Registro de Control y Memoria para Milos

Este archivo documenta de forma cronológica y acumulativa cada sesión de recálculo y actualización de costos de la tienda, detallando las tasas utilizadas, fecha/hora, aprobación de Gregory Izquierdo y el desglose de productos modificados vs no modificados.

---

## 📌 REGISTRO DE EVENTO: ACTUALIZACIÓN #001 (Migración 75)

* **Fecha y Hora:** `2026-11-23 23:59:00 VET (UTC-4)`
* **Autorización:** Aprobado expresamente por **Gregory Izquierdo**.
* **Motivo:** Actualización por nuevo diferencial cambiario oficial/paralelo.
* **Tasas Aplicadas:**
  - **Tasa BCV:** `919.8220 Bs / USD`
  - **Tasa USDT:** `1,150.40 Bs / USDT`
  - **Factor Cambiario:** `1.25067676` (Brecha cambiaria: `+25.07%`)
* **Fórmula de Recálculo Aplicada:**
  $$\text{Nuevo Costo (\$)} = \text{round}\left(\frac{\text{Costo USDT} \times 1,150.40}{919.8220}, 2\right)$$
  $$\text{Costo Bs} = \text{round}(\text{Costo USDT} \times 1,150.40, 2)$$

### Resumen del Impacto:
* **Total Productos Evaluados:** 79 productos activos.
* **Productos con Costo Modificado:** 79 productos (100% de productos con costo base USDT).
* **Productos sin Modificación:** 0 productos.
* **Sistemas Sincronizados:**
  - Supabase `products` (columna `costo_bs` actualizada en los 79 productos).
  - Supabase `exchange_rates` (tasas registradas para 2026-11-23 y 2026-11-24).
  - Supabase `settings` (clave `mesa_cambio_config` tasa USDT fijada en 1,150.40).
  - Archivo Excel [`conocimiento_ia/catalogo_costos_precios_tienda_gregory.xlsx`](file:///home/admin1/Documentos/tienda-gregory/conocimiento_ia/catalogo_costos_precios_tienda_gregory.xlsx).
  - Base de Conocimiento [`conocimiento_ia/BASE_CONOCIMIENTO_MILOS_TIENDA_GREGORY.md`](file:///home/admin1/Documentos/tienda-gregory/conocimiento_ia/BASE_CONOCIMIENTO_MILOS_TIENDA_GREGORY.md).

### Muestra de Variaciones Clave:
| Producto | Costo USDT | Costo Anterior ($) | Nuevo Costo ($) | Variación ($) | Costo en Bs. |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **Netflix (Perfil Normal)** | $2.60 | $3.12 | $3.25 | +$0.13 | Bs. 2,991.04 |
| **NETFLIX CUENTA COMPLETA 30 DIAS** | $13.00 | $15.59 | $16.26 | +$0.67 | Bs. 14,955.20 |
| **Perfil Extra Netflix** | $3.80 | $4.56 | $4.75 | +$0.19 | Bs. 4,371.52 |
| **FLUJOTV CTA C 30 DIAS** | $3.00 | $3.60 | $3.75 | +$0.15 | Bs. 3,451.20 |
| **FLUJOTV PERFIL 60 DIAS** | $2.00 | $2.40 | $2.50 | +$0.10 | Bs. 2,300.80 |
| **Disney+ Premium** | $1.00 | $1.20 | $1.25 | +$0.05 | Bs. 1,150.40 |
| **CANVA 30 DIAS** | $0.90 | $1.08 | $1.13 | +$0.05 | Bs. 1,035.36 |
| **XuperTv (APK)** | $0.95 | $0.00 | $1.19 | +$1.19 | Bs. 1,092.88 |

---
*(Milos debe anexar las próximas sesiones de actualización a continuación de este archivo)*
