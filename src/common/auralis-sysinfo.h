
#ifndef AURALIS_SYSINFO_H
#define AURALIS_SYSINFO_H

/*
 * AuralisOS System Information Module
 *
 * Provides common system memory and CPU statistics
 * for AuralisOS desktop applications.
 *
 * MEMORY DEFINITION:
 *   Used RAM = MemTotal - MemAvailable
 *
 * All memory values are reported in KiB.
 */

#include <stdbool.h>

/* -------------------------------------------------
 * Memory Information
 * ------------------------------------------------- */

typedef struct {
    /* Physical RAM */
    unsigned long long total_kb;
    unsigned long long available_kb;
    unsigned long long used_kb;
    double usage_percent;

    /* Total system swap */
    unsigned long long swap_total_kb;
    unsigned long long swap_free_kb;
    unsigned long long swap_used_kb;

    /* Active ZRAM devices */
    unsigned long long zram_total_kb;
    unsigned long long zram_used_kb;

} AuralisMemInfo;

/* -------------------------------------------------
 * CPU Sampling State
 * ------------------------------------------------- */

typedef struct {
    unsigned long long previous_idle;
    unsigned long long previous_total;
    bool initialized;
} AuralisCpuState;

/* -------------------------------------------------
 * CPU Information
 * ------------------------------------------------- */

typedef struct {
    double usage_percent;
} AuralisCpuInfo;

/* -------------------------------------------------
 * Public Functions
 * ------------------------------------------------- */

/*
 * Reads RAM, swap and ZRAM information.
 *
 * RAM used = MemTotal - MemAvailable.
 * All memory values are reported in KiB.
 *
 * RAM information is mandatory. Swap and ZRAM
 * may be zero when unavailable or inactive.
 *
 * Returns:
 *   0  - Successful read.
 *  -1  - Invalid argument or mandatory RAM data unavailable.
 */
int auralis_mem_read(AuralisMemInfo *info);

/*
 * Reads CPU utilization using /proc/stat.
 *
 * The caller must maintain a separate AuralisCpuState
 * for each application.
 *
 * The first successful call initializes the counters
 * and returns usage_percent = 0.0.
 *
 * Returns:
 *   0  - Successful read.
 *  -1  - Invalid argument or unable to read CPU statistics.
 */
int auralis_cpu_read(AuralisCpuState *state, AuralisCpuInfo *info);

#endif /* AURALIS_SYSINFO_H */
