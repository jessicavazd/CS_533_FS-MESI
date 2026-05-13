/**
 * False sharing and true sharing on the same 64-byte cache line,
 * with sector-aware layout so FS-MESI can isolate them.
 *
 * Layout (64-byte cache line, 16-byte sectors):
 *
 *   Sector 0 (bytes  0-15): shared_var only  <- true sharing
 *   Sector 1 (bytes 16-31): shared_arr[0]    <- thread 0 false sharing
 *   Sector 2 (bytes 32-47): shared_arr[1]    <- thread 1 false sharing
 *   Sector 3 (bytes 48-63): shared_arr[2]    <- thread 2 false sharing
 *
 * All 4 threads lock and increment shared_var (sector 0) every iteration.
 * Threads 0/1/2 also increment their private FS counter (sectors 1/2/3).
 * Thread 3 does true sharing only.
 *
 * Under MESI: every FS write invalidates the entire line, including the
 * TS sector, forcing repeated ownership transfers for shared_var.
 * Under FS-MESI: sectors 1/2/3 are owned independently; sector 0 is
 * only disturbed by actual TS writes, not by FS activity in other sectors.
 */
#define _GNU_SOURCE
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <time.h>
#ifdef ROI_TRACING
#include "m5_library/hooks_prospar.h"
#endif
#ifdef SE_MODE_BUILD
#include "gem5/m5ops.h"
#endif

#define NUM_THREADS 4
#define CACHELINE_BYTES 64
#define UINT32_PER_LINE (CACHELINE_BYTES / sizeof(uint32_t))

/* One 64-byte line.  Index map:
 *   [0]  = shared_var  (sector 0, TS)
 *   [4]  = shared_arr[0] (sector 1, thread 0 FS)
 *   [8]  = shared_arr[1] (sector 2, thread 1 FS)
 *   [12] = shared_arr[2] (sector 3, thread 2 FS)
 */
static volatile uint32_t line_data[UINT32_PER_LINE] __attribute__((aligned(64)));

#define SHARED_VAR      line_data[0]
#define FS_SLOT(t)      line_data[4 + (t) * 4]   /* t in {0,1,2} */

static int loop_count __attribute__((aligned(64)));

static void* ts_fs(void* threadId) {
  int currID = (intptr_t)threadId;
  for (int i = 0; i < loop_count; i++) {
    __atomic_fetch_add((uint32_t*)&SHARED_VAR, 1, __ATOMIC_SEQ_CST);  /* true sharing — sector 0 */
    if (currID < 3)
      FS_SLOT(currID) += 1;             /* false sharing — sector currID+1 */
  }
  return NULL;
}

int main(int argc, char* argv[]) {
  if (argc == 2) {
    loop_count = (1 << atoi(argv[1]));
  } else {
    loop_count = (1 << 16);
  }
  pthread_t threads[NUM_THREADS];
  clock_t start_time, end_time;

  printf("shared_var  addr: %p (sector 0)\n", (void*)&SHARED_VAR);
  printf("FS_SLOT(0)  addr: %p (sector 1)\n", (void*)&FS_SLOT(0));
  printf("FS_SLOT(1)  addr: %p (sector 2)\n", (void*)&FS_SLOT(1));
  printf("FS_SLOT(2)  addr: %p (sector 3)\n", (void*)&FS_SLOT(2));
  printf("loop_count      : %d\n", loop_count);

  for (int i = 0; i < UINT32_PER_LINE; i++)
    line_data[i] = 0;

  start_time = clock();
#ifdef ROI_TRACING
  roi_begin();
#endif
#ifdef SE_MODE_BUILD
  m5_reset_stats(0, 0);
#endif
  for (int i = 0; i < NUM_THREADS; i++)
    pthread_create(&threads[i], NULL, &ts_fs, (void*)(intptr_t)i);

  for (int i = 0; i < NUM_THREADS; i++)
    pthread_join(threads[i], NULL);
#ifdef ROI_TRACING
  roi_end();
#endif
  end_time = clock();
  printf("Time to completion: %f seconds\n", (float)(end_time - start_time) / CLOCKS_PER_SEC);
#ifdef SE_MODE_BUILD
  m5_dump_stats(0, 0);
#endif

  // Correctness check
  int ok = 1;
  if (SHARED_VAR != (uint32_t)(NUM_THREADS * loop_count)) {
    printf("MISMATCH shared_var: expected %d got %u\n",
           NUM_THREADS * loop_count, SHARED_VAR);
    ok = 0;
  }
  for (int i = 0; i < 3; i++) {
    if (FS_SLOT(i) != (uint32_t)loop_count) {
      printf("MISMATCH FS_SLOT(%d): expected %d got %u\n",
             i, loop_count, FS_SLOT(i));
      ok = 0;
    }
  }
  if (ok)
    printf("All values correct.\n");
  printf("FS_SUBBLOCK_RESULT=%s\n", ok ? "PASS" : "FAIL");
  return ok ? 0 : 1;
}
