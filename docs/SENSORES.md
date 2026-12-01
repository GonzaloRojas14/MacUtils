# Sensores: cómo lee MacUtils el SMC

## Qué es el SMC

El **SMC** (System Management Controller) es el chip de la Mac que maneja la energía y los sensores. macOS lo expone a través de un driver del kernel llamado **`AppleSMC`**, y cualquier app puede hablar con él usando **IOKit**, el framework de Apple para comunicarse con drivers.

Cada dato del SMC tiene una **clave de 4 caracteres** (un *FourCC*), por ejemplo:

| Clave | Significado | Tipo |
|---|---|---|
| `PSTR` | Consumo total del sistema (W) | `flt ` |
| `PDTR` | Potencia que entra por el cargador (W) | `flt ` |
| `Tp00` | Temperatura de un núcleo de rendimiento (°C) | `flt ` |
| `#KEY` | Cantidad total de claves | `ui32` |

En un M5 hay **unas 2400 claves**. La mayoría son internas y no nos sirven.

## El protocolo

Todas las consultas usan el mismo método del driver (selector `2`) y una estructura de **80 bytes** (`SMCParam` en [`smc.c`](../Sources/CSMC/smc.c)). El campo `data8` indica el comando:

| Comando | `data8` | Para qué |
|---|---|---|
| `kSMCGetKeyFromIndex` | 8 | ¿Qué clave está en la posición *i*? |
| `kSMCGetKeyInfo` | 9 | ¿Qué tamaño y tipo tiene esta clave? |
| `kSMCReadKey` | 5 | Leer el valor |

Esta parte está escrita en **C** porque el driver necesita la estructura exacta, byte por byte. C garantiza el orden y la alineación de los campos; un `struct` de Swift no. Un `_Static_assert` verifica que mida 80 bytes al compilar.

En Apple Silicon, temperaturas y potencias vienen como **`flt `**: un `float` de 4 bytes en el orden nativo del procesador (little-endian), así que se copian directo.

## Descubrimiento por prefijo

Apple no documenta las claves y cambian según el chip (M1, M2, …, M5). Lo que sí se mantiene es el **prefijo** de cada grupo, así que MacUtils clasifica por prefijo ([`SensorCatalog.swift`](../Sources/MacUtils/Core/SensorCatalog.swift)):

| Prefijo | Grupo | Sensores en un M5 |
|---|---|---|
| `Tp…` | CPU · núcleos de rendimiento | 14 |
| `Te…` | CPU · núcleos de eficiencia | 4 |
| `Tg…` | GPU | 23 |
| `TB?T` (ej. `TB0T`) | Batería | 3 |
| `TH0…` | SSD (memoria NAND) | 2 |

Al arrancar, [`SensorReader`](../Sources/MacUtils/Core/SensorReader.swift):

1. Lee `#KEY` para saber cuántas claves hay.
2. Recorre todas con `kSMCGetKeyFromIndex`.
3. Se queda con las que coinciden con un prefijo, son de tipo `flt ` y **hoy devuelven una temperatura plausible** (entre 5 y 130 °C). Algunas claves existen pero devuelven 0.
4. Guarda la clave y su tamaño. Así, cada lectura posterior es **una sola llamada** al driver por sensor.

Esto tarda unos milisegundos y pasa una sola vez.

**Costo de cada lectura:** el SMC es un chip aparte y cada clave tarda **~150 µs** en responder (medido en un M5). Por eso importa cuántas se leen por ciclo.

## Qué se lee en cada momento

| Situación | Qué lee | Cada cuánto |
|---|---|---|
| Panel cerrado | `PSTR` + uno de cada tres sensores de CPU: 8 claves (~1.2 ms) | 5 s |
| Panel abierto | Todo: ~48 claves + uso de cada componente | 3 s |
| Pantalla apagada o bloqueada | Nada | — |

La temperatura de la barra es el **promedio de todos los núcleos de CPU**, ponderado por la cantidad de sensores de cada tipo.

## Uso de cada componente (no viene del SMC)

La barra de cada fila del panel muestra el uso, no la temperatura. Lo lee [`UsageReader`](../Sources/MacUtils/Core/UsageReader.swift), solo con el panel abierto:

| Componente | Qué muestra la barra | De dónde sale |
|---|---|---|
| CPU · rendimiento / eficiencia | % de uso | `host_processor_info`: ticks ocupados / totales de cada núcleo entre dos lecturas. macOS numera primero los núcleos de eficiencia (`hw.perflevel1.logicalcpu`) |
| GPU | % de uso | `Device Utilization %` dentro de `PerformanceStatistics` del servicio `IOAccelerator` |
| Batería | % de carga | `CurrentCapacity` / `MaxCapacity` de `AppleSmartBattery` |
| SSD | % ocupado | `statfs` sobre la carpeta de usuario (volumen de datos) |

El uso de CPU necesita dos lecturas para calcularse. Por eso, con el panel cerrado se guardan los ticks en cada lectura de 5 s (una sola llamada al sistema): al abrir el panel, el uso aparece al instante con el promedio de los últimos segundos.

## Probarlo en otra Mac

```bash
swift run MacUtils --dump
```

Si algún grupo aparece con `0 sensores`, ese chip usa otro prefijo para ese grupo. Para agregarlo, hay que tocar `SensorGroup.classify` y sumar un caso en los tests.

## Otras claves útiles (no usadas todavía)

| Clave | Significado |
|---|---|
| `PPBR` | Potencia de la batería (W) |
| `PHPC` | Potencia de los núcleos de rendimiento |
| `TB0T`…`TB2T` | Ya usadas: celdas de la batería |
| `Ts…` | Sensores de la placa y la carcasa |
