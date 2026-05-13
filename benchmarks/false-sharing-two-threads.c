/**
 * Two-thread false sharing benchmark: each thread writes a different 16B sector
 * of the same 64B cache line.
 *
 * Layout (64-byte cache line, 16-byte subblocks):
 *
 *   Byte:    0        15 16       31 32       47 48       63
 *            [ T0 writes ] [ T1 writes ] [ unused   ] [ unused   ]
 *
 * Thread 0 repeatedly updates index 0  (bytes  0- 3, subblock 0).
 * Thread 1 repeatedly updates index 4  (bytes 16-19, subblock 1).
 *
 * The 2-thread variant of false-sharing (which uses 4 threads). Useful for
 * showing that FS-MESI's benefit is not limited to the 4-thread case.
 * Under MESI the whole line bounces on every write. Under FS-MESI each thread
 * owns its sector independently.
 */

#define _GNU_SOURCE
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#ifdef SE_MODE_BUILD
#include "gem5/m5ops.h"
#endif

#define NUM_THREADS 2
#define CACHELINE_BYTES 64
#define UINT32_PER_LINE (CACHELINE_BYTES / sizeof(uint32_t))

static volatile uint32_t line_data[UINT32_PER_LINE] __attribute__((aligned(64)));
static uint32_t loop_count __attribute__((aligned(64)));
static pthread_barrier_t start_barrier __attribute__((aligned(64)));

static const int thread_index[NUM_THREADS] = {0, 4};

static void* ping_pong_worker(void* arg)
{
    int id = (intptr_t)arg;
    int idx = thread_index[id];
    int sb = (idx * (int)sizeof(uint32_t)) / 16;

    printf("thread %d -> array[%d] (byte %zu, subblock %d)\n",
           id, idx, idx * sizeof(uint32_t), sb);

    pthread_barrier_wait(&start_barrier);

    for (uint32_t i = 0; i < loop_count; i++) {
        line_data[idx] += 1;
    }

    return NULL;
}

int main(int argc, char* argv[])
{
    loop_count = (argc == 2) ? (1U << atoi(argv[1])) : (1U << 16);

    printf("Cache line base : %p\n", (void*)line_data);
    printf("loop_count      : %u\n", loop_count);

    for (int i = 0; i < UINT32_PER_LINE; i++)
        line_data[i] = 0;

    pthread_barrier_init(&start_barrier, NULL, NUM_THREADS);

    pthread_t threads[NUM_THREADS];

#ifdef SE_MODE_BUILD
    m5_reset_stats(0, 0);
#endif

    for (int i = 0; i < NUM_THREADS; i++)
        pthread_create(&threads[i], NULL, ping_pong_worker, (void*)(intptr_t)i);

    for (int i = 0; i < NUM_THREADS; i++)
        pthread_join(threads[i], NULL);

#ifdef SE_MODE_BUILD
    m5_dump_stats(0, 0);
#endif

    pthread_barrier_destroy(&start_barrier);

    int ok = 1;
    for (int i = 0; i < NUM_THREADS; i++) {
        int idx = thread_index[i];
        if (line_data[idx] != loop_count) {
            printf("MISMATCH thread %d: expected %u got %u\n",
                   i, loop_count, line_data[idx]);
            ok = 0;
        }
    }

    if (ok)
        printf("All values correct.\n");

    printf("FS_SUBBLOCK_RESULT=%s\n", ok ? "PASS" : "FAIL");
    return ok ? 0 : 1;
}
