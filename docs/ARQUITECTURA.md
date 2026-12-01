# Arquitectura y decisiones

La regla principal del proyecto: **el menor código posible para leer sensores y mostrarlos, gastando lo mínimo.** Cada pieza tiene una sola responsabilidad y no hay capas "por las dudas".

## Piezas

| Archivo | Responsabilidad | Hilo |
|---|---|---|
| `CSMC/smc.c` | Hablar con `AppleSMC` (abrir, listar, leer) | — |
| `Core/SensorReader.swift` | Descubrir sensores una vez y leerlos | principal |
| `Core/UsageReader.swift` | Uso de CPU/GPU, carga y espacio (solo panel abierto) | principal |
| `Core/SystemMonitor.swift` | Decidir **cuándo** leer y publicar el resultado | principal |
| `Core/Readings.swift` | Datos inmutables + formato de texto | — |
| `Core/ScreenLock.swift` | Avisar si la pantalla está bloqueada o apagada | principal |
| `Clipboard/ClipboardHistory.swift` | Revisar el portapapeles y guardar los últimos 50 | principal |
| `Clipboard/ClipboardPicker.swift` | Panel flotante, teclado y pegado | principal |
| `Clipboard/GlobalHotKey.swift` | Atajo global | principal |
| `UI/*` | Mostrar | principal |

## Decisiones

### Todo en el hilo principal
Una lectura liviana (8 claves del SMC, ~150 µs cada una) tarda **~1.2 ms**, y una completa con el panel abierto (~48 claves) unos 7 ms. Moverlo a otro hilo agregaría una cola, saltos entre hilos y problemas de concurrencia para ahorrar nada. Un `Timer` en el hilo principal es lo más simple y lo más barato.

### `Timer` con tolerancia del 20 %
`timer.tolerance = interval * 0.2` le permite a macOS correr el disparo unos cientos de milisegundos y **juntarlo con otros despertares del sistema**. Para la batería, lo que más cuesta es despertar al procesador seguido, no el trabajo que se hace.

### Frecuencia según lo que se ve
- La barra solo muestra dos números, así que con el panel cerrado alcanza con 5 s y con leer consumo y CPU.
- El panel abierto lee todo cada 3 s: alcanza para seguir cómo cambian los valores y despierta al procesador un tercio de las veces que con 1 s.
- `SystemMonitor.panelVisible` se activa con `onAppear` y `onDisappear` del panel y reprograma el timer al instante.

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

### C para el SMC, Swift para el resto
El driver exige una estructura de 80 bytes con un layout exacto. En C es directo y se verifica al compilar (`_Static_assert`). El resto es Swift moderno.

### Sin `.xcodeproj`
Es un Swift Package más un script de unas 30 líneas (`scripts/build-app.sh`) que arma la `.app`. Menos archivos generados, diffs limpios y se compila con `swift build`.

### Sin dependencias
Solo frameworks de Apple: IOKit, SwiftUI, AppKit y ServiceManagement (para "abrir al iniciar sesión").

## Diseño visual

- **Liquid Glass** (macOS 26+): `.glassEffect()` en tarjetas y mosaicos, `GlassEffectContainer` para que los vidrios vecinos se fusionen, y `.buttonStyle(.glass)` en los botones.
- **Oscuro por defecto ("black glass"):** sobre el vidrio del sistema va una capa negra al 55 % (`Theme.backdrop`) y el acento es dorado.
- **Claro:** la capa es blanca al 18 % y el dorado es más oscuro para mantener el contraste.
- La apariencia se aplica a toda la app con `NSApplication.shared.appearance`, y los colores de `Theme` se adaptan solos.

## Cómo agregar una funcionalidad

1. La lógica pura (cálculos, formato, clasificación) va en `Core/` y lleva tests en `Tests/`.
2. Si necesita leer algo periódicamente, se suma a `SensorReader.sample(full:)`. **No se crea otro timer:** todo comparte el mismo ciclo. (Única excepción: el portapapeles, que necesita revisar cada 1 s aunque el panel esté cerrado.)
3. Si tiene que frenarse con la pantalla bloqueada, usa `ScreenLock.observe`.
4. La vista va en `UI/` y reutiliza `GlassCard`, `ValueRow`, etc.
5. Un commit por funcionalidad.
