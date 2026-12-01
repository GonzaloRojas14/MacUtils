// Acceso de solo lectura al SMC (System Management Controller) de la Mac.
//
// El SMC es el chip que expone los sensores de temperatura, consumo y batería.
// Se habla con él a través del driver de kernel "AppleSMC" usando IOKit.
// No hace falta ser administrador para LEER; MacUtils nunca escribe en el SMC.
//
// Cada sensor se identifica con una "clave" de 4 letras (FourCC), por ejemplo
// "PSTR" (consumo total del sistema) o "Tp00" (un núcleo de rendimiento).

#ifndef MACUTILS_SMC_H
#define MACUTILS_SMC_H

#include <stdint.h>
#include <stdbool.h>

#ifdef __cplusplus
extern "C" {
#endif

/// Abre la conexión con AppleSMC. Devuelve 0 si salió bien.
int smc_open(void);

/// Cierra la conexión. Es seguro llamarla aunque no esté abierta.
void smc_close(void);

/// Cantidad total de claves que expone el SMC (en un M5 son unas 2400).
int smc_key_count(uint32_t *count);

/// Devuelve la clave que está en la posición `index` (0 ..< smc_key_count).
int smc_key_at_index(uint32_t index, uint32_t *key);

/// Tamaño en bytes y tipo de dato (FourCC, por ejemplo 'flt ') de una clave.
int smc_key_info(uint32_t key, uint32_t *size, uint32_t *type);

/// Lee una clave de tipo 'flt ' (float de 4 bytes), que es como los chips de
/// Apple informan temperaturas (°C) y potencias (W).
/// `size` es el que devolvió smc_key_info; pasarlo evita una llamada extra.
int smc_read_float(uint32_t key, uint32_t size, float *value);

#ifdef __cplusplus
}
#endif

#endif
