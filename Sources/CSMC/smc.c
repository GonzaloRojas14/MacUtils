// Implementación de smc.h. Ver docs/SENSORES.md para la explicación completa.

#include "smc.h"

#include <IOKit/IOKitLib.h>
#include <string.h>

// --- Estructura que espera el driver AppleSMC ---------------------------------
// El layout tiene que coincidir byte a byte con el del kernel (80 bytes en
// total). Por eso esta parte está en C y no en Swift: C garantiza el orden y
// el alineamiento de los campos.

typedef struct {
    uint8_t major, minor, build, reserved;
    uint16_t release;
} SMCVersion;

typedef struct {
    uint16_t version, length;
    uint32_t cpuPLimit, gpuPLimit, memPLimit;
} SMCPLimitData;

typedef struct {
    uint32_t dataSize;
    uint32_t dataType;
    uint8_t dataAttributes;
} SMCKeyInfoData;

typedef struct {
    uint32_t key;
    SMCVersion vers;
    SMCPLimitData pLimitData;
    SMCKeyInfoData keyInfo;
    uint8_t result;
    uint8_t status;
    uint8_t data8;   // comando
    uint32_t data32; // índice, para kSMCGetKeyFromIndex
    uint8_t bytes[32];
} SMCParam;

_Static_assert(sizeof(SMCParam) == 80, "SMCParam tiene que medir 80 bytes");

enum {
    kSMCHandleYPCEvent = 2, // selector del método del driver
    kSMCReadKey = 5,
    kSMCGetKeyFromIndex = 8,
    kSMCGetKeyInfo = 9,
};

static io_connect_t gConnection = 0;

static int smc_call(SMCParam *input, SMCParam *output) {
    if (gConnection == 0) return -1;
    size_t outSize = sizeof(SMCParam);
    kern_return_t kr = IOConnectCallStructMethod(gConnection, kSMCHandleYPCEvent,
                                                 input, sizeof(SMCParam),
                                                 output, &outSize);
    if (kr != KERN_SUCCESS) return (int)kr;
    return output->result == 0 ? 0 : (int)output->result;
}

int smc_open(void) {
    if (gConnection != 0) return 0;
    io_service_t service = IOServiceGetMatchingService(kIOMainPortDefault,
                                                       IOServiceMatching("AppleSMC"));
    if (service == 0) return -1;
    kern_return_t kr = IOServiceOpen(service, mach_task_self(), 0, &gConnection);
    IOObjectRelease(service);
    if (kr != KERN_SUCCESS) {
        gConnection = 0;
        return (int)kr;
    }
    return 0;
}

void smc_close(void) {
    if (gConnection != 0) {
        IOServiceClose(gConnection);
        gConnection = 0;
    }
}

int smc_key_info(uint32_t key, uint32_t *size, uint32_t *type) {
    SMCParam in = {0}, out = {0};
    in.key = key;
    in.data8 = kSMCGetKeyInfo;
    int err = smc_call(&in, &out);
    if (err) return err;
    if (size) *size = out.keyInfo.dataSize;
    if (type) *type = out.keyInfo.dataType;
    return 0;
}

static int smc_read_bytes(uint32_t key, uint32_t size, uint8_t buffer[32]) {
    SMCParam in = {0}, out = {0};
    in.key = key;
    in.keyInfo.dataSize = size;
    in.data8 = kSMCReadKey;
    int err = smc_call(&in, &out);
    if (err) return err;
    memcpy(buffer, out.bytes, sizeof(out.bytes));
    return 0;
}

int smc_key_count(uint32_t *count) {
    uint32_t key = ('#' << 24) | ('K' << 16) | ('E' << 8) | 'Y';
    uint32_t size = 0;
    int err = smc_key_info(key, &size, NULL);
    if (err) return err;
    uint8_t bytes[32];
    err = smc_read_bytes(key, size, bytes);
    if (err) return err;
    // '#KEY' es un entero de 32 bits big-endian.
    *count = ((uint32_t)bytes[0] << 24) | ((uint32_t)bytes[1] << 16) |
             ((uint32_t)bytes[2] << 8) | (uint32_t)bytes[3];
    return 0;
}

int smc_key_at_index(uint32_t index, uint32_t *key) {
    SMCParam in = {0}, out = {0};
    in.data8 = kSMCGetKeyFromIndex;
    in.data32 = index;
    int err = smc_call(&in, &out);
    if (err) return err;
    *key = out.key;
    return 0;
}

int smc_read_float(uint32_t key, uint32_t size, float *value) {
    if (size != 4) return -2;
    uint8_t bytes[32];
    int err = smc_read_bytes(key, size, bytes);
    if (err) return err;
    // En Apple Silicon los 'flt ' vienen en el orden nativo (little-endian).
    memcpy(value, bytes, sizeof(float));
    return 0;
}
