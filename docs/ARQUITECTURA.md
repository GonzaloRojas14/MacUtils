# Arquitectura y decisiones

La regla principal del proyecto: **el menor código posible, gastando lo mínimo. Nada se lee si no se está mirando.** Cada pieza tiene una sola responsabilidad y no hay capas "por las dudas".

## Piezas

| Archivo | Responsabilidad | Hilo |
|---|---|---|
| `CSMC/smc.c` | Hablar con `AppleSMC` (abrir, listar, leer) | — |
| `Core/SensorReader.swift` | Descubrir sensores una vez y leerlos | principal |
| `Core/UsageReader.swift` | Uso por componente, RAM, batería y red (solo pestaña Monitor) | principal |
| `Core/AppActivityReader.swift` | CPU y memoria por app (solo pestaña Apps) | principal |
| `Core/SystemMonitor.swift` | Decidir **qué** y **cuándo** leer según la pestaña visible | principal |
| `Core/Readings.swift` | Datos inmutables + formato de texto | — |
| `Core/ScreenLock.swift` | Avisar si la pantalla está bloqueada o apagada | principal |
| `Clipboard/ClipboardHistory.swift` | Revisar el portapapeles y guardar los últimos 50 | principal |
| `Clipboard/ClipboardPicker.swift` | Panel flotante, teclado y pegado | principal |
| `Clipboard/GlobalHotKey.swift` | Atajo global | principal |
| `Audio/AudioMixer.swift` | Volumen y silencio por app | principal (el audio, en su hilo) |
| `Cleaner/DiskCleaner.swift` | Analizar y borrar | en segundo plano, a pedido |
| `Reminders/RemindersStore.swift` | Tareas de Recordatorios (EventKit) | principal (EventKit busca en su hilo) |
| `Reminders/QuickTask.swift` | Tarea rápida (⌃⌥R) y lectura de fechas | principal |
| `UI/*` | Mostrar | principal |

## Decisiones

### Todo en el hilo principal
Una lectura liviana (8 claves del SMC, ~150 µs cada una) tarda **~1.2 ms**, y una completa con el panel abierto (~48 claves) unos 7 ms. Moverlo a otro hilo agregaría una cola, saltos entre hilos y problemas de concurrencia para ahorrar nada. Un `Timer` en el hilo principal es lo más simple y lo más barato.

### `Timer` con tolerancia del 20 %
`timer.tolerance = interval * 0.2` le permite a macOS correr el disparo unos cientos de milisegundos y **juntarlo con otros despertares del sistema**. Para la batería, lo que más cuesta es despertar al procesador seguido, no el trabajo que se hace.

### Frecuencia según lo que se ve
- La barra solo muestra dos números, así que con el panel cerrado alcanza con 5 s y con leer consumo y CPU.
- El panel abierto lee todo cada 3 s: alcanza para seguir cómo cambian los valores y despierta al procesador un tercio de las veces que con 1 s.
- `SystemMonitor.visibleTab` sabe qué pestaña se mira (nil = popup cerrado) y reprograma el timer al instante. Monitor lee todos los sensores, RAM, red y batería; Apps lee CPU y memoria por app; Sonido, Limpieza y Ajustes solo lo de la barra.
- El historial de los gráficos se arma con las lecturas que ya se hacen para la barra (consumo, temperatura y el uso total de CPU, que es una sola llamada). Se guarda aparte y se publica solo con el popup abierto, para que SwiftUI no redibuje nada oculto.

### Pausa con la pantalla bloqueada
Escucha `screensDidSleep`, `sessionDidResignActive` y `com.apple.screenIsLocked` (y sus opuestos). Si nadie puede ver la pantalla, no tiene sentido medir.

### Redibujar solo cuando cambia
`SystemMonitor` es `@Observable`. La barra lee solo `menuBarText`, que se asigna **únicamente si el texto cambió**. Con eso SwiftUI no redibuja la barra cuando la temperatura varía 0.1° y el número redondeado sigue igual. `readings` (lo que usa el panel) solo se actualiza con el panel abierto.

### Portapapeles: preguntar cada 1 s
macOS no tiene un aviso de "cambió el portapapeles". La única forma confiable es comparar `NSPasteboard.changeCount` (un entero) periódicamente. Cada 1 s con 0.5 s de margen es el punto medio: no se pierden copias (salvo dos en menos de un segundo) y el costo es solo el despertar. Escuchar ⌘C con un monitor global de teclado no sirve: no ve "Copiar" desde menús y pide permiso de monitoreo de entrada.

### Panel que no activa la app
El selector es un `NSPanel` con `.nonactivatingPanel`: recibe el teclado (buscador, flechas) pero la app de atrás sigue siendo la activa. Así, al elegir, se cierra el panel y el ⌘V simulado (`CGEvent`) va directo a esa app, sin tener que reactivarla. Las teclas de navegación se interceptan en `sendEvent` del panel, antes de que lleguen al buscador.

### Atajo global sin permisos
`RegisterEventHotKey` (Carbon) es lo que usa macOS para atajos globales: solo avisa cuando se aprieta esa combinación. No necesita el permiso de monitoreo de entrada ni de Accesibilidad. El único permiso opcional es Accesibilidad, para simular ⌘V.

### Apps: agrupar procesos por su .app
`proc_pid_rusage` da tiempo de CPU y memoria de cada proceso. Cada proceso se asigna al `.app` más externo que contiene su ejecutable (`proc_pidpath`), con caché por pid. Así los "Helper" de Chrome o de VS Code suman para su app, como en el Monitor de Actividad. CPU y reloj están en la misma unidad (ticks de mach), así que el cociente da directamente "núcleos ocupados". La energía real por proceso (`ri_billed_energy`) viene en 0 para apps comunes, por eso se ordena por CPU.

### Sonido: process taps
Desde macOS 14.2, Core Audio permite crear un *tap* sobre los procesos de una app:
- **Bajar el volumen:** tap con `.mutedWhenTapped` más un dispositivo agregado (salida actual + tap). Un bloque de audio copia lo que entra del tap a la salida, multiplicado por el volumen. El volumen vive en un puntero que lee el hilo de audio: cambiarlo no requiere recrear nada.
- **Silenciar** es volumen 0 por el mismo camino. Se probó primero un tap `.muted` sin conectar a nada (no procesaría audio), pero en la práctica no silencia: macOS solo aplica el silencio si el tap está en uso.
- **Al 100 %** no hay tap. Al salir de MacUtils, macOS destruye los taps y el audio vuelve a la normalidad.
- Los cambios de procesos y de salida llegan por eventos (`AudioObjectAddPropertyListenerBlock`), sin sondeo, y solo se procesan si hay algún volumen cambiado.
- **Limitación conocida:** mientras una app está bajada o silenciada, su audio se procesa aunque no suene. Se probó evitarlo y se descartó, porque cada variante rompía el comportamiento:
  - *Frenar el dispositivo cuando la app se calla* (el aviso que llega es `kAudioProcessPropertyIsRunning`; el de `IsRunningOutput` nunca llega): al reanudar, macOS tarda unos segundos en volver a silenciar el original, y la app suena al 100 %.
  - *Armar el tap nuevo antes de soltar el viejo:* macOS no permite dos taps sobre los mismos procesos, el nuevo falla y el proceso nuevo queda sin interceptar.
  - *Tap por `bundleIDs` (macOS 26) y prepararlo al abrir la pestaña:* aparecieron silencios y demoras al cambiar el volumen.

  Cualquier intento futuro tiene que probarse con audio real: pausa, play y 🔇 justo después del play.

### Salud de la batería
La "Capacidad máxima" de macOS no coincide con mAh actuales / mAh de fábrica y no está en ninguna API pública. `system_profiler SPPowerDataType` la da en ~60 ms: se lee una vez al abrir, en segundo plano.

### Limpieza a pedido
No hay escaneos en segundo plano: el análisis corre con `Task.detached(priority: .utility)` solo al tocar **Analizar**. Cada elemento se mide y se borra por separado, así lo que falla (permisos, en uso) se saltea sin frenar el resto. Las cachés de Apple (`com.apple.*`) no se tocan.

### Tareas: Recordatorios de Apple
- **EventKit en vez de una lista propia:** sincroniza con el iPhone, sirve con Siri y macOS manda los avisos (`EKAlarm` con la hora), así que no hace falta programar notificaciones ni sincronización.
- **Sin sondeo:** se relee solo con `EKEventStoreChanged`. EventKit busca en su propio hilo; ahí mismo se convierten los `EKReminder` en valores simples (`TaskItem`) y se publican en el hilo principal. Para tildar se busca el recordatorio por id.
- **Widget de escritorio: el de Apple.** Se probó un widget propio (un `NSPanel` en el nivel de los íconos del escritorio), pero flotaba encima de las carpetas: una ventana no puede lograr que los íconos se acomoden alrededor, como pasa con los widgets de verdad. Ponerlo debajo de los íconos lo dejaba sin clics (el Finder se queda con ellos). Un widget propio de WidgetKit obligaría a pasar el proyecto a Xcode con una extensión, App Groups y firma con perfil, y no andaría desde el `.dmg` ad hoc. Como las tareas son Recordatorios de Apple, el widget oficial de Recordatorios ya las muestra integrado y sin costo para MacUtils.
- **Tareas en palabras (`TaskParser`):** primero saca la prioridad (`!`…`!!!`), la lista (`#Nombre`) y la repetición con expresiones regulares en español (de la más específica, "cada 3 días", a la más general, "al día"). Lo que queda pasa por `NSDataDetector`, que entiende fechas en español. Si solo se dijo el día, el detector inventa las 12:00: eso se guarda como tarea de todo el día. "Cada lunes" sin fecha arranca el próximo lunes, y una tarea que se repite sin fecha arranca hoy (EventKit necesita una fecha para repetir).
- **Un solo campo (`TaskComposer`)** para ⌃⌥R y la pestaña: lo escrito más lo elegido con los botones (gana lo elegido). Los botones bajan de línea si no entran (`FlowLayout`). La fecha manual usa un selector sin ventana emergente, para que el panel flotante no se cierre al perder el foco.

### Minimizar todo
Se probaron tres caminos:
1. **Ocultar las apps** (`NSRunningApplication.hide()`): macOS le pasa el foco a otra app y esa se vuelve a mostrar. Una app de barra de menú tampoco puede quedarse con el foco desde un atajo global (activación cooperativa de macOS 14+).
2. **El "Mostrar escritorio" nativo** (`CoreDockSendNotification`): corre las ventanas, pero el escritorio no queda activo y vuelven al tocar algo. Incómodo para trabajar.
3. **Minimizar con Accesibilidad** (el elegido): para cada app, `AXWindows` y `AXMinimized = true` en las ventanas `AXStandardWindow`; después se activa Finder. Cada app tiene un timeout de 0.3 s para que una colgada no frene al resto. Solo minimiza: una primera versión volvía a abrir las ventanas con el mismo atajo, pero molestaba (con una sola ventana abierta, el atajo traía todo de vuelta en vez de minimizarla).

### Varios atajos globales
`GlobalHotKey` registra cada atajo con un id (`Slot`: portapapeles, minimizar todo, tarea rápida) y un solo manejador de Carbon reparte el evento según el id.

### C para el SMC, Swift para el resto
El driver exige una estructura de 80 bytes con un layout exacto. En C es directo y se verifica al compilar (`_Static_assert`). El resto es Swift moderno.

### Sin `.xcodeproj`
Es un Swift Package más un script de unas 30 líneas (`scripts/build-app.sh`) que arma la `.app`. Menos archivos generados, diffs limpios y se compila con `swift build`.

### Sin dependencias
Solo frameworks de Apple: IOKit, Core Audio, SwiftUI, AppKit y ServiceManagement (para "abrir al iniciar sesión"). Los gráficos son un `Canvas` de 20 líneas: no hace falta Swift Charts para 60 puntos.

## Diseño visual

- **Liquid Glass** (macOS 26+): `.glassEffect()` en tarjetas y mosaicos, `GlassEffectContainer` para que los vidrios vecinos se fusionen, y `.buttonStyle(.glass)` en los botones.
- **Oscuro por defecto ("black glass"):** sobre el vidrio del sistema va una capa negra al 55 % (`Theme.backdrop`) y el acento es dorado.
- **Claro:** la capa es blanca al 18 % y el dorado es más oscuro para mantener el contraste.
- La apariencia se aplica a toda la app con `NSApplication.shared.appearance`, y los colores de `Theme` se adaptan solos.
- **Todo en el popup:** las funciones viven en pestañas de vidrio (`TabBar`), sin ventanas aparte. La única excepción es el historial del portapapeles, que es un panel flotante porque se abre con un atajo desde cualquier app.

## Cómo agregar una funcionalidad

1. La lógica pura (cálculos, formato, clasificación) va en `Core/` y lleva tests en `Tests/`.
2. Si necesita leer algo periódicamente, se suma al `tick()` de `SystemMonitor`, condicionado a la pestaña que lo muestra. **No se crea otro timer:** todo comparte el mismo ciclo. (Única excepción: el portapapeles, que necesita revisar cada 1 s aunque el popup esté cerrado.)
3. Si tiene que frenarse con la pantalla bloqueada, usa `ScreenLock.observe`.
4. La vista va en `UI/` y reutiliza `GlassCard`, `ValueRow`, etc.
5. Un commit por funcionalidad.
