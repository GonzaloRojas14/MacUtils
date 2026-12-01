# MacUtils

**Temperaturas, consumo e historial del portapapeles en la barra de menú. Nativa, liviana y con diseño Liquid Glass.**

MacUtils muestra en la barra de menú cuántos watts consume tu Mac y a qué temperatura está la CPU:

```
12.3W · 41°
```

Al hacer clic se abre un panel de vidrio (Liquid Glass, en negro con acento dorado, o en claro) con el detalle de cada componente. Y con **⇧⌘V**, desde cualquier app, elegís qué pegar entre lo último que copiaste.

> Nació para reemplazar a dos apps (Macs Fan Control y WattSec) en una MacBook Air M5, que no tiene ventiladores, usando menos recursos que las dos juntas.

---

## Índice

- [Qué muestra](#qué-muestra)
- [Historial del portapapeles](#historial-del-portapapeles)
- [Cuánto consume](#cuánto-consume)
- [Requisitos](#requisitos)
- [Instalación](#instalación)
- [Uso](#uso)
- [Cómo funciona](#cómo-funciona)
- [Estructura del proyecto](#estructura-del-proyecto)
- [Desarrollo](#desarrollo)
- [Hoja de ruta](#hoja-de-ruta)
- [Preguntas frecuentes](#preguntas-frecuentes)
- [Licencia](#licencia)

---

## Qué muestra

| Dónde | Qué |
|---|---|
| **Barra de menú** | Consumo total del sistema (W) · temperatura promedio de la CPU (°C) |
| **Panel: arriba** | Los mismos dos números en grande |
| **Panel: Componentes** | CPU de rendimiento, CPU de eficiencia, GPU, batería y SSD. Arriba a la derecha, la temperatura; la barra muestra el **uso** (CPU y GPU), la **carga** (batería) o el **espacio ocupado** (SSD); abajo, el porcentaje y la temperatura máxima |
| **Panel: Energía** | Consumo del sistema y potencia que entra por el cargador |
| **Ajustes** | Apariencia (oscuro / claro / sistema), portapapeles (prender o apagar, atajo, borrar, pegado automático) y abrir al iniciar sesión |

La temperatura y el ícono de cada componente cambian de color según el calor: turquesa (< 45°), dorado (< 70°), naranja (< 85°) y rojo.

## Historial del portapapeles

Apretá **⇧⌘V** en cualquier app y aparece un panel de vidrio con los últimos 50 textos o imágenes que copiaste, el más reciente primero.

| Tecla | Acción |
|---|---|
| Escribir | Busca en el historial |
| `↑` `↓` | Elegir |
| `↩` | Pegar el elegido |
| `⌘1` … `⌘9` | Pegar directo ese número |
| `esc` o clic afuera | Cerrar |

- **Pegado automático:** si le das a MacUtils el permiso de **Accesibilidad** (Ajustes → Portapapeles → *Activar pegado automático*), pega solo en la app donde estabas. Sin el permiso, el ítem queda copiado y lo pegás vos con `⌘V`.
- **Privacidad:** el historial vive **solo en memoria**. Nunca se escribe al disco y se borra al salir. Lo que los gestores de contraseñas marcan como sensible (`org.nspasteboard.ConcealedType`, el estándar que usan 1Password, Bitwarden y el llavero) **no se guarda**.
- **Atajo:** se puede cambiar a `⌃⌘V` o `⌥⌘V` en Ajustes. Ojo: `⇧⌘V` reemplaza a "Pegar y mantener estilo" en las apps que lo usan.
- Se guarda texto plano: si copiás texto con formato, se pega sin formato.

## Cuánto consume

Medido en una MacBook Air M5 con macOS 27, comparado con las dos apps que reemplaza:

| | Macs Fan Control + WattSec | **MacUtils** |
|---|---|---|
| Memoria | 68 MB | **16 MB** |
| CPU | 0.8 % | **0.0 %** |
| Impacto energético (Monitor de Actividad) | 1.0 | **0.0** |
| Tamaño de la app | 54 MB | **436 KB** |
| Despertares por minuto (panel cerrado) | — | **12** (uno por lectura) |
| Tiempo de CPU por minuto (panel cerrado) | — | **~0.08 s** |

Con el historial del portapapeles prendido, el tiempo de CPU y el impacto energético no cambian, pero los despertares suben a **~68 por minuto**: macOS no avisa cuando copiás algo, así que hay que preguntar cada 1 s (comparar un número, `changeCount`). Si no lo usás, apagalo en Ajustes y vuelve a 12.

Así lo logra:

- **Frecuencia adaptable.** Con el panel cerrado mide cada 5 s y solo lo que muestra la barra (consumo + temperatura de CPU). Con el panel abierto mide todo, incluido el uso de cada componente, cada 3 s.
- **Se frena sola.** Con la pantalla apagada o bloqueada no mide nada ni revisa el portapapeles.
- **Despertares agrupados.** El temporizador tiene un margen del 20 %, así macOS puede juntar este despertar con los de otras apps y dejar el procesador dormido más tiempo.
- **Redibuja solo si algo cambió.** El texto de la barra se actualiza únicamente cuando cambia el número, y el panel no se redibuja mientras está cerrado.
- **Pocas consultas al chip.** Cada clave del SMC tarda ~150 µs en responder. Al arrancar recorre una vez las ~2400 y se queda con unas 50 útiles. Con el panel cerrado lee solo 8: consumo y uno de cada tres sensores de CPU, que están a menos de 1° entre sí, así que el promedio no cambia.
- **Nativa.** Swift + SwiftUI, sin frameworks de terceros ni procesos auxiliares. El atajo global usa `RegisterEventHotKey`, que no necesita escuchar todo el teclado ni pedir permisos.

## Requisitos

- Mac con **Apple Silicon** (M1 o posterior).
- **macOS 26 (Tahoe) o posterior**, necesario para Liquid Glass.
- Para compilar: Xcode 26+ o las Command Line Tools con Swift 6.2+.

## Instalación

Por ahora se instala compilándola (son unos segundos):

```bash
git clone https://github.com/GonzaloRojas14/MacUtils.git
cd MacUtils
./scripts/build-app.sh --install
```

Esto compila en modo release, arma `MacUtils.app`, la copia a `/Applications` y la abre. Vas a ver los números en la barra de menú.

> La app está firmada "ad hoc" (sin cuenta de desarrollador de Apple). Como la compilás vos en tu Mac, macOS la abre sin problemas.

Para desinstalarla: salí desde el panel (botón **Salir**) y borrá `/Applications/MacUtils.app`.

## Uso

- **Clic** en los números de la barra → abre el panel.
- **Ajustes** (abajo a la izquierda) → apariencia y abrir al iniciar sesión.
- **Salir** (abajo a la derecha, o `⌘Q` con el panel abierto).

### Diagnóstico desde la terminal

```bash
/Applications/MacUtils.app/Contents/MacOS/MacUtils --dump
```

Imprime los sensores que encontró en tu Mac, una lectura completa y el uso de cada componente, y sale. Sirve para ver si tu chip expone los mismos sensores:

```
CPU · rendimiento: 42° (máx 44°) · 14 sensores: Tp00 Tp04 Tp0C …
CPU · eficiencia: 38° (máx 38°) · 4 sensores: Te04 Te08 Te0C Te0R
GPU: 38° (máx 38°) · 23 sensores: Tg04 Tg0C …
Batería: 28° (máx 28°) · 3 sensores: TB0T TB1T TB2T
SSD: 33° (máx 33°) · 2 sensores: TH0T TH0x
Consumo: 12.3W · cargador: 0.0W
Barra de menú: 12.3W · 41°
Uso: CPU · rendimiento 6 % uso · CPU · eficiencia 17 % uso · GPU 43 % uso · Batería 65 % carga · SSD 47 % ocupado
```

## Cómo funciona

```
 AppleSMC (driver del kernel)
        │  IOKit, solo lectura
        ▼
 CSMC  ─ smc.c ─────────────── habla con el chip (C, ~130 líneas)
        │
        ▼
 SensorReader ──────────────── descubre sensores por prefijo y los lee
        │
        ▼
 SystemMonitor ─────────────── Timer adaptable (5 s / 3 s / pausa)
        │  @Observable
        ▼
 MenuBarExtra ─ texto de la barra + PanelView (SwiftUI, Liquid Glass)
```

- **[docs/SENSORES.md](docs/SENSORES.md)**: qué es el SMC, cómo se leen las claves y qué significa cada prefijo (`Tp`, `Te`, `Tg`, `TB`, `TH`, `PSTR`, `PDTR`).
- **[docs/ARQUITECTURA.md](docs/ARQUITECTURA.md)**: las decisiones de diseño y por qué el código es tan corto.

## Estructura del proyecto

```
MacUtils/
├── Package.swift                  Swift Package: CSMC (C) + MacUtils (app) + tests
├── Sources/
│   ├── CSMC/                      Acceso al SMC en C (layout exacto de 80 bytes)
│   │   ├── include/smc.h
│   │   └── smc.c
│   └── MacUtils/
│       ├── App/
│       │   ├── MacUtilsApp.swift  Punto de entrada: MenuBarExtra y --dump
│       │   └── AppSettings.swift  Apariencia e inicio de sesión
│       ├── Clipboard/
│       │   ├── ClipboardHistory.swift Historial en memoria e ignorado de contraseñas
│       │   ├── ClipboardPicker.swift  Panel flotante, teclado y pegado (⌘V)
│       │   ├── ClipboardView.swift    Vista del panel
│       │   └── GlobalHotKey.swift     Atajo global (⇧⌘V / ⌃⌘V / ⌥⌘V)
│       ├── Core/
│       │   ├── FourCC.swift       "PSTR" ⇄ UInt32
│       │   ├── SensorCatalog.swift Grupos de sensores y clasificación por prefijo
│       │   ├── SensorReader.swift Descubrimiento y lectura de sensores
│       │   ├── UsageReader.swift  Uso de CPU/GPU, carga de batería y espacio en SSD
│       │   ├── Readings.swift     Modelo de datos y formato de texto
│       │   ├── ScreenLock.swift   Aviso de pantalla bloqueada (pausa todo)
│       │   └── SystemMonitor.swift Timer adaptable y pausa con pantalla bloqueada
│       └── UI/
│           ├── Theme.swift        Paleta (black glass + dorado / claro)
│           ├── Components.swift   Tarjetas de vidrio, filas y barras de calor
│           ├── PanelView.swift    El panel
│           └── SettingsView.swift Ajustes
├── Tests/MacUtilsTests/           Tests de sensores, uso, formato e historial
├── Resources/Info.plist           App de barra de menú (LSUIElement), sin ícono en el Dock
├── scripts/build-app.sh           Compila y arma la .app (--install la instala)
└── docs/                          Documentación técnica
```

## Desarrollo

```bash
swift build                        # compila (debug)
swift test                         # corre los tests
swift run MacUtils --dump          # prueba la lectura de sensores
./scripts/build-app.sh --install   # arma, instala y abre la app
```

El proyecto es un Swift Package. Se puede abrir en Xcode con `open Package.swift`.

**Convenciones:**
- Código en inglés y comentarios y documentación en español.
- Lo mínimo indispensable: sin dependencias externas y sin capas que no hagan falta.
- Cada funcionalidad nueva va en su propio commit y con sus tests si tiene lógica.

## Hoja de ruta

- [x] **Parte 1:** consumo y temperaturas en la barra de menú, panel Liquid Glass, modo claro y oscuro, inicio de sesión
- [ ] **Parte 2:** RAM y apps que más consumen, batería (salud, ciclos, tiempo restante) y red (subida y bajada)
- [x] **Parte 3:** historial del portapapeles (50 ítems, `⇧⌘V`, búsqueda, ignora contraseñas)
- [ ] **Parte 4:** limpieza de disco (analiza cachés, `node_modules`, `.dmg` viejos, etc. y borra solo lo que confirmes)
- [ ] **Parte 5:** cerrar apps pesadas desde el panel

## Preguntas frecuentes

**¿Necesita permisos de administrador?**
No. Leer el SMC no requiere permisos especiales. MacUtils **nunca escribe** en el SMC.

**Después de reinstalar, el pegado automático dejó de andar.**
Pasa porque la app está firmada "ad hoc": cada compilación tiene otra firma y macOS ya no la reconoce. `build-app.sh --install` borra el permiso viejo; volvé a activarlo en Ajustes → Portapapeles.

**¿Por qué no controla ventiladores?**
Porque se pensó para una MacBook Air, que no tiene. Además, controlarlos requiere un proceso auxiliar con permisos de administrador, que es justamente lo que hace pesada a otras apps.

**¿Funciona en Macs con Intel?**
No. Las claves y los formatos de los sensores son distintos en Intel.

**¿Por qué el promedio y el máximo a veces son iguales?**
Porque los sensores de un mismo grupo suelen estar a menos de 1° entre sí y se muestran redondeados.

**¿Cómo sabe qué núcleos son de rendimiento y cuáles de eficiencia?**
macOS numera primero los de eficiencia. La cantidad la da `sysctl hw.perflevel1.logicalcpu` (en un M5: 6 de eficiencia, del 0 al 5, y 4 Super, del 6 al 9). Se verificó cargando procesos de baja prioridad, que macOS manda solo a los núcleos de eficiencia.

**¿Por qué no está en la App Store?**
Las apps de la App Store corren en un entorno aislado (sandbox) que no permite leer el SMC.

## Licencia

[MIT](LICENSE) © 2026 Gonzalo Rojas
