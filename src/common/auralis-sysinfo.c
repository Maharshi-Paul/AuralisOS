#include "auralis-sysinfo.h"

#include <stdio.h>
#include <string.h>
#include <limits.h>

/*
 * Reads RAM and swap information from /proc/meminfo.
 *
 * Used RAM = MemTotal - MemAvailable
 * Used Swap = SwapTotal - SwapFree
 *
 * RAM fields are mandatory.
 * Swap fields are optional.
 */
static int read_meminfo(AuralisMemInfo *info)
{
    if (info == NULL) {
        return -1;
    }

    FILE *fp = fopen("/proc/meminfo", "r");

    if (fp == NULL) {
        return -1;
    }

    char line[256];

    unsigned long long mem_total = 0;
    unsigned long long mem_available = 0;
    unsigned long long swap_total = 0;
    unsigned long long swap_free = 0;

    int found_mem_total = 0;
    int found_mem_available = 0;
    int found_swap_total = 0;
    int found_swap_free = 0;

    while (fgets(line, sizeof(line), fp) != NULL) {

        if (sscanf(line, "MemTotal: %llu kB", &mem_total) == 1) {
            found_mem_total = 1;
        }
        else if (sscanf(line, "MemAvailable: %llu kB",
                        &mem_available) == 1) {
            found_mem_available = 1;
        }
        else if (sscanf(line, "SwapTotal: %llu kB", &swap_total) == 1) {
            found_swap_total = 1;
        }
        else if (sscanf(line, "SwapFree: %llu kB", &swap_free) == 1) {
            found_swap_free = 1;
        }
    }

    int read_error = ferror(fp);
    fclose(fp);

    /* RAM information is mandatory. */
    if (read_error ||
        !found_mem_total ||
        !found_mem_available ||
        mem_total == 0 ||
        mem_available > mem_total) {
        return -1;
    }

    info->total_kb = mem_total;
    info->available_kb = mem_available;
    info->used_kb = mem_total - mem_available;

    info->usage_percent =
        ((double)info->used_kb / (double)info->total_kb) * 100.0;

    /* Swap information is optional. */
    if (found_swap_total &&
        found_swap_free &&
        swap_free <= swap_total) {

        info->swap_total_kb = swap_total;
        info->swap_free_kb = swap_free;
        info->swap_used_kb = swap_total - swap_free;
    }

    return 0;
}


/*
 * Reads active ZRAM device information from /proc/swaps.
 *
 * Aggregates the size and used space of all active ZRAM devices.
 * ZRAM information is optional.
 */
static int read_zram_info(AuralisMemInfo *info)
{
    if (info == NULL) {
        return -1;
    }

    info->zram_total_kb = 0;
    info->zram_used_kb = 0;

    FILE *fp = fopen("/proc/swaps", "r");

    /* ZRAM information is optional. */
    if (fp == NULL) {
        return 0;
    }

    char line[256];
    char name[128];
    char type[32];

    unsigned long long size;
    unsigned long long used;
    int priority;

    while (fgets(line, sizeof(line), fp) != NULL) {

        if (sscanf(line, "%127s %31s %llu %llu %d",
                   name, type, &size, &used, &priority) != 5) {
            continue;
        }

        /* Match /dev/zram followed by a numeric device index. */
        if (strncmp(name, "/dev/zram", 9) != 0) {
            continue;
	}

	const char *index = name + 9;

	if (*index < '0' || *index > '9') {
            continue;
	}

	while (*index >= '0' && *index <= '9') {
            index++;
	}

	if (*index != '\0') {
            continue;
	}

        if (used > size ||
            size > ULLONG_MAX - info->zram_total_kb ||
            used > ULLONG_MAX - info->zram_used_kb) {

            info->zram_total_kb = 0;
            info->zram_used_kb = 0;
            fclose(fp);
            return 0;
        }

        info->zram_total_kb += size;
        info->zram_used_kb += used;
    }

    int read_error = ferror(fp);
    fclose(fp);

    if (read_error) {
        info->zram_total_kb = 0;
        info->zram_used_kb = 0;
    }

    return 0;
}


/*
 * Public API: reads complete system memory information.
 */
int auralis_mem_read(AuralisMemInfo *info)
{
    if (info == NULL) {
        return -1;
    }

    /* Initialize the complete result. */
    *info = (AuralisMemInfo){0};

    if (read_meminfo(info) != 0) {
	return -1;
    }

    read_zram_info(info);

    return 0;
}


/*
 * Reads CPU utilization from /proc/stat.
 *
 * CPU Usage = (Delta Total - Delta Idle) / Delta Total * 100
 */
int auralis_cpu_read(AuralisCpuState *state, AuralisCpuInfo *info)
{
    if (state == NULL || info == NULL) {
        return -1;
    }

    info->usage_percent = 0.0;

    FILE *fp = fopen("/proc/stat", "r");

    if (fp == NULL) {
        return -1;
    }

    char line[512];

    unsigned long long user = 0;
    unsigned long long nice = 0;
    unsigned long long system = 0;
    unsigned long long idle = 0;
    unsigned long long iowait = 0;
    unsigned long long irq = 0;
    unsigned long long softirq = 0;
    unsigned long long steal = 0;

    if (fgets(line, sizeof(line), fp) == NULL) {
        fclose(fp);
        return -1;
    }

    fclose(fp);

    int fields = sscanf(line,
                        "cpu %llu %llu %llu %llu %llu %llu %llu %llu",
                        &user, &nice, &system, &idle,
                        &iowait, &irq, &softirq, &steal);

    if (fields < 4) {
        return -1;
    }

    unsigned long long counters[] = {
        user, nice, system, idle, iowait, irq, softirq, steal
    };

    unsigned long long total = 0;

    for (size_t i = 0; i < sizeof(counters) / sizeof(counters[0]); i++) {
        if (counters[i] > ULLONG_MAX - total) {
            return -1;
        }

        total += counters[i];
    }

    if (iowait > ULLONG_MAX - idle) {
        return -1;
    }

    unsigned long long idle_total = idle + iowait;

    if (!state->initialized) {
        state->previous_idle = idle_total;
        state->previous_total = total;
        state->initialized = true;
        return 0;
    }

    if (total < state->previous_total ||
        idle_total < state->previous_idle) {
        state->previous_idle = idle_total;
        state->previous_total = total;
        return -1;
    }

    if (total == state->previous_total) {
        state->previous_idle = idle_total;
        return 0;
    }

    unsigned long long delta_idle =
        idle_total - state->previous_idle;

    unsigned long long delta_total =
        total - state->previous_total;

    state->previous_idle = idle_total;
    state->previous_total = total;

    if (delta_total == 0 || delta_idle > delta_total) {
        return -1;
    }

    info->usage_percent =
        ((double)(delta_total - delta_idle) /
         (double)delta_total) * 100.0;

    return 0;
}
