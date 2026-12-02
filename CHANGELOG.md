# Changelog

## 0.4.1 — 2026-12-02

- **Limpieza:** avisa lo que no se pudo borrar (en uso o sin permiso), en vez de saltearlo en silencio.
- **Otros chips:** `--dump` muestra el chip y los sensores que no supo clasificar, y hay un [formulario de reporte de sensores](https://github.com/GonzaloRojas14/MacUtils/issues/new?template=sensores.yml) en GitHub.
- **Sonido:** sin cambios. Se intentó que deje de procesar audio cuando la app bajada no suena, pero con lo que ofrece macOS cada variante introducía cortes o demoras; queda como limitación conocida (ver docs/ARQUITECTURA.md).

## 0.4.0 — 2026-12-01

- **Tareas** con Recordatorios de Apple: pestaña nueva para agregar, tildar y ponerles fecha y hora de aviso, y elegir qué listas ver. Se sincronizan con el iPhone y macOS avisa a la hora.
- **En el escritorio**, las tareas se ven con el widget oficial de Recordatorios de macOS (se probó un widget propio, pero flotaba encima de las carpetas).
- **Tarea rápida (⌃⌥R):** desde cualquier app, escrita natural: fecha y hora, **repetición** ("al día", "cada lunes", "cada 3 días", "de lunes a viernes"), **lista** (`#Facultad`, la crea si no existe) y **prioridad** (`!` `!!` `!!!`). Botones 📅 🔁 📋 ❗ para ver y cambiar lo entendido. El mismo campo está en la pestaña Tareas, y las tareas muestran su repetición y prioridad. Las duraciones ("(1 - 2 hs)", "20 min") no se confunden con horarios y quedan en el título.

## 0.3.4 — 2026-12-01

- **Arreglo:** silenciar una app en la pestaña Sonido no la silenciaba (seguía sonando al máximo). Ahora silenciar es volumen 0 por el mismo camino que bajar el volumen, que sí funciona.
- **Cambio:** el atajo ⌃⌥D ahora **solo minimiza** ("Minimizar todo"). Antes, apretarlo de nuevo volvía a abrir las ventanas, y con una sola ventana abierta traía todo de vuelta en vez de minimizarla. Las ventanas se recuperan desde el Dock.
- **Arreglo:** el atajo de mostrar escritorio (y el pegado automático) pedían el permiso de Accesibilidad aunque en Ajustes del Sistema apareciera prendido. Era un permiso de una versión anterior con otra firma: ahora, antes de pedirlo, MacUtils borra el viejo para que el pedido agregue el correcto.

## 0.3.3 — 2026-12-01

- **`.dmg` para instalar sin compilar**, publicado en GitHub Releases, y [guía de instalación y permisos](docs/INSTALACION.md).
- `scripts/make-dmg.sh` arma el `.dmg` con firma ad hoc (sin datos personales).
- `build-app.sh` firma con tu certificado "Apple Development" si existe: macOS recuerda los permisos (Accesibilidad, audio) entre compilaciones. Si no hay certificado, sigue la firma ad hoc.

## 0.3.2 — 2026-12-01

- "Mostrar escritorio" (⌃⌥D) ahora minimiza todas las ventanas y deja el escritorio al frente y activo; con el mismo atajo vuelven, con la misma app al frente. El "Mostrar escritorio" nativo de la 0.3.1 no dejaba usar el escritorio. Usa el permiso de Accesibilidad.

## 0.3.1 — 2026-12-01

- Atajo global **⌃⌥D** para mostrar el escritorio (la función nativa de Mission Control) y volver con el mismo atajo. Se puede cambiar a ⌃⌥⌘D o ⇧⌘D, o apagar, en Ajustes.

## 0.3.0 — 2026-12-01

Todo dentro del popup, organizado en pestañas de vidrio (Monitor, Apps, Sonido, Limpieza y Ajustes). Con el popup cerrado gasta lo mismo que antes.

- **Monitor completo:** RAM (como el Monitor de Actividad), swap y presión; red; uso total de CPU; batería con tiempo restante, salud y ciclos; gráficos de los últimos ~5 minutos de consumo, temperatura y CPU, sin lecturas extra.
- **Salud de la batería** igual a la "Capacidad máxima" de macOS, con los mAh reales al lado.
- **Apps:** CPU y memoria por app (sumando sus procesos auxiliares), y cerrar una o todas.
- **Sonido:** volumen y silencio por app con process taps de Core Audio.
- **Limpieza:** cachés, registros, Xcode, instaladores y dependencias de proyectos; analiza a pedido y borra solo lo que confirmes.
- **Portapapeles:** archivos, fijados (⌘P, se guardan en disco), pegar sin formato (⇧↩) y borrar ítems (⌘⌫).

## 0.2.0 — 2026-12-01

- Historial del portapapeles: los últimos 50 textos o imágenes con **⇧⌘V** (o ⌃⌘V / ⌥⌘V), búsqueda, ↑↓ + ↩, ⌘1–9 y pegado automático opcional (permiso de Accesibilidad).
- Ignora lo que los gestores de contraseñas marcan como sensible y vive solo en memoria.
- Sección Portapapeles en Ajustes: prender o apagar, atajo, borrar y pegado automático.
- El panel se actualiza cada 3 s (antes 1 s) y con el panel cerrado se leen 8 sensores en vez de 19.

## 0.1.0 — 2026-12-01

Primera versión: reemplaza a Macs Fan Control y WattSec.

- Barra de menú con consumo del sistema y temperatura promedio de la CPU (`12.3W · 41°`).
- Panel Liquid Glass con CPU de rendimiento, CPU de eficiencia, GPU, batería y SSD: temperatura (promedio y máximo) y una barra de uso, carga o espacio ocupado. Además, energía (sistema y cargador).
- Sensores descubiertos por prefijo: funciona en cualquier Apple Silicon sin listas por modelo.
- Frecuencia adaptable: 5 s con el panel cerrado, 3 s abierto y pausa con la pantalla bloqueada.
- Apariencia oscura ("black glass" con acento dorado), clara o del sistema.
- Opción para abrir al iniciar sesión.
- `MacUtils --dump` para diagnosticar sensores desde la terminal.
