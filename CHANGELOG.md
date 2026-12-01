# Changelog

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
