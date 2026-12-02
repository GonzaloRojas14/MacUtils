# MacUtils

**Monitor del sistema, apps, volumen por app, tareas, limpieza de disco e historial del portapapeles en un solo ícono de la barra de menú. Nativa, liviana y con diseño Liquid Glass.**

La barra de menú muestra cuántos watts consume tu Mac y a qué temperatura está la CPU:

```
12.3W · 41°
```

Al hacer clic se abre un popup de vidrio (Liquid Glass, en negro con acento dorado, o en claro) con seis pestañas. Todo pasa en ese popup, sin ventanas aparte. Además, desde cualquier app:

| Atajo | Qué hace |
|---|---|
| **⇧⌘V** | Historial del portapapeles: elegís qué pegar entre lo último que copiaste |
| **⌃⌥D** | Minimizar todo: manda todas las ventanas al Dock y deja el escritorio al frente |
| **⌃⌥R** | Tarea rápida: escribís "Gym todos los lunes a las 19 #Personal !!" y queda anotada, con repetición, lista y prioridad |

Los atajos se pueden cambiar o apagar en Ajustes.

> Nació para reemplazar a Macs Fan Control y WattSec en una MacBook Air M5 usando menos recursos que las dos juntas, y fue sumando utilidades sin perder eso: con el popup cerrado gasta lo mismo que la primera versión.

---

## Índice

- [Pestañas](#pestañas)
- [Historial del portapapeles](#historial-del-portapapeles)
- [Cuánto consume](#cuánto-consume)
- [Permisos](#permisos)
- [Requisitos](#requisitos)
- [Instalación](#instalación)
- [Diagnóstico](#diagnóstico)
- [Cómo funciona](#cómo-funciona)
- [Estructura del proyecto](#estructura-del-proyecto)
- [Desarrollo](#desarrollo)
- [Preguntas frecuentes](#preguntas-frecuentes)
- [Autor](#autor)
- [Licencia](#licencia)

---

## Pestañas

### 📊 Monitor
| Sección | Qué muestra |
|---|---|
| **Arriba** | Consumo total (W) y temperatura promedio de la CPU, cada uno con su **gráfico de los últimos ~5 minutos** |
| **Componentes** | CPU de rendimiento, CPU de eficiencia, GPU, batería y SSD. La temperatura arriba a la derecha (con color según el calor) y una barra con el **uso** (CPU y GPU), la **carga** (batería) o el **espacio ocupado** (SSD) |
| **Memoria y red** | RAM usada (como el Monitor de Actividad), swap y presión de memoria; uso total de CPU con gráfico; velocidad de bajada y subida |
| **Batería** | Cargador, tiempo restante, **salud** (la misma "Capacidad máxima" que muestra macOS, más los mAh reales) y ciclos |

Colores de temperatura: turquesa (< 45°), dorado (< 70°), naranja (< 85°) y rojo.

### 🧩 Apps
Las apps abiertas ordenadas por **uso de CPU**, con su **memoria**. Cada app suma sus procesos auxiliares: "Google Chrome Helper" cuenta para Chrome. Se puede cerrar una app (como `⌘Q`: si hay cambios sin guardar, la app pregunta) o **todas** (menos Finder), con confirmación.

> Se ordena por CPU y no por energía porque macOS no da la energía real de cada proceso a apps comunes: ese dato viene en 0.

### 🔊 Sonido
**Volumen y silencio por app.** Para cada app que usa audio (con un indicador si está sonando), hay un control deslizante y un botón para silenciarla. El volumen elegido se mantiene si la app se cierra y vuelve a abrir, hasta que salgas de MacUtils, y se adapta solo si cambiás de salida (por ejemplo, al conectar auriculares).

### ✅ Tareas
Tus **Recordatorios de Apple** dentro de MacUtils: se sincronizan con el iPhone por iCloud, sirven con Siri y macOS manda los avisos a la hora.
- **Agregar y tildar**, con **fecha y hora de aviso**, **repetición**, **lista** y **prioridad**.
- **Varias listas:** elegís cuáles ver (Facultad, Personal…) y en cuál se agregan las nuevas.
- **En el escritorio:** como son Recordatorios de Apple, el **widget de Recordatorios de macOS** muestra las mismas tareas, integrado de verdad (las carpetas se acomodan alrededor y se tildan desde ahí). Se agrega con clic derecho en el escritorio → *Editar widgets*.
- **Tarea rápida (⌃⌥R):** desde cualquier app. Se escribe natural y MacUtils lo entiende; debajo aparecen botones (📅 🔁 📋 ❗) con lo que entendió, para cambiarlo sin escribir:

  | Escribís | Queda |
  |---|---|
  | `Entregar TP mañana a las 9` | mañana 9:00, con aviso |
  | `Estudiar una hora al día` | todos los días, desde hoy |
  | `Gym todos los lunes a las 19 #Personal !!` | cada lunes 19:00, lista Personal, prioridad media |
  | `Regar plantas cada 3 días` | cada 3 días |
  | `Repasar de lunes a viernes #Facultad` | días hábiles, lista Facultad |
  | `Pagar alquiler todos los meses !!!` | cada mes, prioridad alta |

  `#Lista` usa esa lista (si no existe, la crea) y `!` `!!` `!!!` son prioridad baja, media y alta. Si solo decís el día, queda como tarea de todo el día. La duración ("una hora") queda en el título: Recordatorios no tiene ese campo.

### 🧹 Limpieza
Tocás **Analizar**, ves cuánto ocupa cada categoría, tildás lo que quieras y confirmás. **Nunca borra sin confirmar** y solo analiza cuando lo pedís.

| Categoría | Qué incluye | Al borrar | Tildada por defecto |
|---|---|---|---|
| Cachés de apps | `~/Library/Caches` (menos las de Apple) | se borran: se regeneran solas | ✅ |
| Registros | `~/Library/Logs` | se borran | ✅ |
| Xcode | DerivedData, iOS DeviceSupport, cachés del simulador | se borran: se regeneran | ✅ |
| Instaladores | `.dmg` y `.pkg` en Descargas | **van a la Papelera** | ✅ |
| Dependencias de proyectos | `node_modules`, `.next`, `.vscode-test` en Escritorio, Documentos, Developer y Projects | se borran: se recuperan con `npm install` | ❌ |

### ⚙️ Ajustes
Apariencia (oscuro, claro o sistema), tareas (atajo), portapapeles (prender o apagar, atajo, borrar recientes, pegado automático), atajo para minimizar todo (`⌃⌥D`, `⌃⌥⌘D` o `⇧⌘D`) y abrir al iniciar sesión.

## Historial del portapapeles

Apretá **⇧⌘V** en cualquier app y aparece un panel de vidrio con los últimos **50** textos, imágenes o archivos que copiaste, más los que fijaste.

| Tecla | Acción |
|---|---|
| Escribir | Buscar (en textos y nombres de archivo) |
| `↑` `↓` | Elegir |
| `↩` | Pegar tal cual se copió (con formato) |
| `⇧↩` | Pegar como **texto plano** |
| `⌘1` … `⌘9` | Pegar directo ese número |
| `⌘P` | **Fijar** o soltar (queda arriba de todo y no se pierde al reiniciar) |
| `⌘⌫` | Borrar del historial |
| `esc` o clic afuera | Cerrar |

- **Archivos:** si copiás archivos en el Finder, se guardan con su ícono y se pegan como archivos.
- **Pegado automático:** con el permiso de **Accesibilidad** pega solo en la app donde estabas. Sin el permiso, el ítem queda copiado y lo pegás vos con `⌘V`.
- **Privacidad:** el historial reciente vive **solo en memoria** y se borra al salir. Lo que los gestores de contraseñas marcan como sensible (`org.nspasteboard.ConcealedType`, el estándar de 1Password, Bitwarden y el llavero) **no se guarda**. Lo único que se escribe al disco son los ítems que **fijás vos**, y solo texto y archivos: las imágenes no se pueden fijar.
- **Atajo:** se puede cambiar a `⌃⌘V` o `⌥⌘V` en Ajustes. `⇧⌘V` reemplaza a "Pegar y mantener estilo" en las apps que lo usan.

## Cuánto consume

Medido en una MacBook Air M5 con macOS 27 y el **popup cerrado** (que es como está casi todo el tiempo):

| | Macs Fan Control + WattSec | **MacUtils 0.3** |
|---|---|---|
| Memoria | 68 MB | **16 MB** |
| Impacto energético (Monitor de Actividad) | 1.0 | **0.1** |
| Tiempo de CPU por minuto | — | **~0.09 s** |
| Despertares por minuto | — | **~23** (sensores + portapapeles, agrupados por macOS) |
| Tamaño de la app | 54 MB | **1.4 MB** |

La regla general: **cada cosa se lee solo cuando se está mirando.**

| Qué | Cuándo se lee |
|---|---|
| Consumo y temperatura de CPU (barra) | cada 5 s; 8 claves del SMC, ~1.2 ms |
| Historial de los gráficos | con esas mismas lecturas: no suma ninguna |
| Todos los sensores, RAM, red y batería | solo con la pestaña **Monitor** abierta, cada 3 s |
| CPU y memoria por app | solo con la pestaña **Apps** abierta, cada 3 s (~1 ms) |
| Apps con audio | solo con la pestaña **Sonido** abierta, o por eventos si cambiaste algún volumen |
| Volumen por app | procesa solo el audio de las apps bajadas o silenciadas, y solo mientras lo estén; al 100 % no hay nada activo |
| Tareas | por eventos: se relee solo cuando macOS avisa que cambió un recordatorio (acá, en el iPhone o con Siri) |
| Limpieza | solo al tocar **Analizar**, fuera del hilo principal |
| Portapapeles | compara un número (`changeCount`) cada 1 s; lee el contenido solo si cambió |
| Salud de la batería según macOS | una vez al abrir la app (~60 ms, en segundo plano) |
| Todo lo anterior | en pausa con la pantalla apagada o bloqueada |

Además, los temporizadores tienen margen (`tolerance`) para que macOS los agrupe con otros despertares, y la barra se redibuja solo si cambió el texto.

## Permisos

Todos son opcionales: si no das alguno, solo esa función queda limitada.

| Permiso | Para qué | Si no lo das |
|---|---|---|
| **Accesibilidad** | Pegar solo (simular `⌘V`) al elegir del historial, y minimizar todas las ventanas con el atajo | El ítem queda copiado y pegás con `⌘V`; el atajo del escritorio pide el permiso |
| **Grabación de audio del sistema** | Bajar o silenciar el audio de cada app. macOS llama así a interceptar audio; **no se graba ni se guarda nada** | La pestaña Sonido no puede cambiar volúmenes |
| **Recordatorios** | Mostrar, agregar y tildar tus tareas (pestaña Tareas y ⌃⌥R) | Las tareas no se muestran |
| **Escritorio, Documentos y Descargas** | Que la limpieza busque instaladores y dependencias de proyectos | Esas categorías no aparecen |

Leer los sensores **no** necesita permisos ni administrador, y MacUtils **nunca escribe** en el SMC.

## Requisitos

- Mac con **Apple Silicon** (M1 o posterior).
- **macOS 26 (Tahoe) o posterior**, por Liquid Glass.
- Para compilar: Xcode 26+ o las Command Line Tools con Swift 6.2+.

## Instalación

### Con el `.dmg` (lo más fácil)

1. Descargá **`MacUtils-x.y.z.dmg`** de [Releases](https://github.com/GonzaloRojas14/MacUtils/releases/latest).
2. Abrilo y arrastrá **MacUtils** a **Aplicaciones**.
3. La primera vez, macOS la bloquea porque no tiene la firma paga de Apple: habilitala una vez en **Ajustes del Sistema → Privacidad y seguridad → Abrir igual**.

📖 **[Guía completa de instalación y permisos](docs/INSTALACION.md)**: paso a paso con los nombres de los menús en inglés y en español, cada permiso explicado, cómo actualizar y desinstalar, y problemas comunes.

### Compilándola vos

```bash
git clone https://github.com/GonzaloRojas14/MacUtils.git
cd MacUtils
./scripts/build-app.sh --install
```

Compila en modo release, arma `MacUtils.app`, la copia a `/Applications` y la abre. Así no hace falta el paso de "Abrir igual".

> **Firma y permisos.** Si tenés un certificado **"Apple Development"** (Xcode lo crea gratis al iniciar sesión con tu Apple ID en Ajustes → Cuentas), el script firma con él: macOS reconoce la app por el certificado y **recuerda los permisos aunque la recompiles**. Si no tenés uno, firma "ad hoc": funciona igual, pero cada compilación es "otra app" para macOS y hay que volver a dar los permisos (el script borra los viejos para que los pida de nuevo).

Para desinstalar: **Salir** desde el popup y borrar `/Applications/MacUtils.app`.

## Diagnóstico

```bash
/Applications/MacUtils.app/Contents/MacOS/MacUtils --dump
```

Imprime el chip, los sensores que encontró (y los que no supo clasificar), una lectura completa, RAM, batería, red y las apps que más CPU usan, y sale:

```
CPU · rendimiento: 42° (máx 44°) · 14 sensores: Tp00 Tp04 Tp0C …
GPU: 38° (máx 38°) · 23 sensores: Tg04 Tg0C …
Consumo: 12.3W · cargador: 0.0W
RAM: 11,03 GB de 16 GB · swap 881,9 MB · presión normal
Batería: 53 % · salud 98 % (4387/4629 mAh) · 60/1000 ciclos · restante 3 h 4 min
Red: ↓ 0 KB/s ↑ 0 KB/s
Apps (1 ms): Code 20 % 3,06 GB · Google Chrome 9 % 2,38 GB · …
```

## Cómo funciona

```
 AppleSMC ──► CSMC (C) ──► SensorReader ─┐
 host_statistics, IOKit, getifaddrs ──► UsageReader ─┤
 proc_pid_rusage ──► AppActivityReader ──────────────┼──► SystemMonitor (Timer: 5 s / 3 s / pausa)
                                                     │        │ @Observable
 Core Audio process taps ──► AudioMixer ─────────────┤        ▼
 NSPasteboard (changeCount) ──► ClipboardHistory ────┤   MenuBarExtra: barra + popup con pestañas
 FileManager ──► DiskCleaner (a pedido) ─────────────┘   NSPanel flotante: historial (⇧⌘V)
```

- **[docs/SENSORES.md](docs/SENSORES.md)**: el SMC, sus claves y prefijos, y de dónde sale cada dato (uso, RAM, red, batería).
- **[docs/ARQUITECTURA.md](docs/ARQUITECTURA.md)**: las decisiones de diseño y por qué gasta tan poco.

## Estructura del proyecto

```
MacUtils/
├── Package.swift                      Swift Package: CSMC (C) + MacUtils (app) + tests
├── Sources/
│   ├── CSMC/                          Acceso al SMC en C (layout exacto de 80 bytes)
│   └── MacUtils/
│       ├── App/                       Punto de entrada (MenuBarExtra, --dump) y ajustes
│       ├── Core/
│       │   ├── SensorCatalog/Reader   Sensores del SMC por prefijo
│       │   ├── UsageReader.swift      Uso por componente, RAM, batería, red
│       │   ├── AppActivityReader.swift CPU y memoria por app
│       │   ├── Readings.swift         Modelos, historial y formatos
│       │   ├── SystemMonitor.swift    Qué leer y cuándo, según la pestaña visible
│       │   └── ScreenLock.swift       Pausa con la pantalla bloqueada
│       ├── Audio/AudioMixer.swift     Volumen y silencio por app (process taps)
│       ├── Cleaner/DiskCleaner.swift  Análisis y borrado
│       ├── Reminders/                 Tareas (EventKit) y tarea rápida
│       ├── Clipboard/                 Historial, panel flotante y atajo global
│       └── UI/                        Popup, pestañas y componentes de vidrio
├── Tests/MacUtilsTests/               23 tests: sensores, formatos, historial, portapapeles, limpieza, audio, tareas
├── Resources/Info.plist               App de barra de menú (sin ícono en el Dock)
├── scripts/build-app.sh               Compila y arma la .app (--install la instala)
└── docs/                              Documentación técnica
```

## Desarrollo

```bash
swift build                        # compila (debug)
swift test                         # corre los tests
swift run MacUtils --dump          # prueba la lectura de datos
./scripts/build-app.sh --install   # arma, instala y abre la app
./scripts/make-dmg.sh              # arma build/MacUtils-<versión>.dmg para publicar (firma ad hoc)
```

**Convenciones:** código en inglés y comentarios y documentación en español; sin dependencias externas ni capas que no hagan falta; cada funcionalidad en su propio commit, con tests si tiene lógica; y **nada se lee si no se está mirando**.

## Preguntas frecuentes

**¿Por qué la salud de la batería dice 98 % y los mAh dan 95 %?**
macOS calcula su "Capacidad máxima" con una fórmula propia que no publica. MacUtils muestra ese mismo número (lo lee de `system_profiler`, una vez al abrir) y al lado los mAh reales: lo que carga hoy sobre lo que cargaba de fábrica.

**Bajé el volumen de una app (o la silencié) y gasta un poco más de batería.**
Para bajarla o silenciarla, MacUtils tiene que procesar el audio de esa app mientras siga así. Al volver al 100 % no queda nada activo.

**¿El volumen por app funciona con cualquier salida?**
Está pensado para salidas estéreo (parlantes y auriculares). Con interfaces de audio de muchos canales, el audio de la app sale solo por los primeros dos.

**Después de reinstalar, el pegado automático o el volumen dejaron de andar.**
Pasa con la firma "ad hoc", porque cada compilación es "otra app" para macOS. Con un certificado "Apple Development" no pasa (ver [Instalación](#instalación)). Si te pasa, volvé a dar el permiso en Ajustes del sistema → Privacidad y seguridad. También vas a tener que darlo una vez más si cambiás de firma ad hoc a certificado, o cuando el certificado se renueve (una vez por año).

**¿Cómo funciona "Minimizar todo"?**
Minimiza al Dock todas las ventanas normales (no paletas ni diálogos) y activa el Finder, así el escritorio queda al frente y se puede usar. Solo minimiza: no vuelve a abrir nada (las ventanas se recuperan desde el Dock), así que si queda una sola ventana abierta, el atajo la minimiza y listo. Necesita el permiso de **Accesibilidad**; sin él, el atajo te lo pide. Se descartaron el "Mostrar escritorio" nativo de macOS (el escritorio no queda activo y las ventanas vuelven al tocar algo) y ocultar las apps (macOS le pasa el foco a otra y la vuelve a mostrar).

**¿Por qué no controla ventiladores?**
Se pensó para una MacBook Air, que no tiene. Además, controlarlos requiere un proceso auxiliar con permisos de administrador.

**¿Funciona en mi chip (M1, M2, M3, M4)?**
Debería: los sensores se descubren por prefijo y no por una lista de modelos. Pero solo está verificado en un M5. Si en tu Mac falta algún grupo o un número no tiene sentido, mandá un [reporte de sensores](https://github.com/GonzaloRojas14/MacUtils/issues/new?template=sensores.yml) con la salida de `--dump`.

**¿Funciona en Macs con Intel?**
No. Las claves y los formatos de los sensores son distintos.

**¿Cómo sabe qué núcleos son de rendimiento y cuáles de eficiencia?**
macOS numera primero los de eficiencia, y la cantidad la da `sysctl hw.perflevel1.logicalcpu` (en un M5: del 0 al 5 eficiencia y del 6 al 9 Super). Se verificó cargando procesos de baja prioridad, que macOS manda solo a los núcleos de eficiencia.

**¿Por qué no está en la App Store?**
Las apps de la App Store corren en un entorno aislado (sandbox) que no permite leer el SMC ni interceptar audio de otras apps.

## Autor

Hecho por **Gonzalo Rojas** · Instagram [@gonza._007](https://instagram.com/gonza._007) · GitHub [@GonzaloRojas14](https://github.com/GonzaloRojas14)

## Licencia

[MIT](LICENSE) © 2026 Gonzalo Rojas
