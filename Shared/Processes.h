#pragma once
#include <libproc.h>
#include <sys/resource.h>
#include <malloc/malloc.h>
#include <mach/mach_time.h>
static inline int usageForPID(int pid, struct rusage_info_v2 *usage) {
  return proc_pid_rusage(pid, RUSAGE_INFO_V2, (rusage_info_t *)usage);
}
static inline void releaseIdleMemory(void) { malloc_zone_pressure_relief(NULL, 0); }
