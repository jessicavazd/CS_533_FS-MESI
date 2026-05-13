/**
 * Read-mostly cross-subblock benchmark for FS-MESI.
 *
 * Layout (64-byte line, 16-byte subblocks):
 *   - Thread 0 repeatedly writes subblock 0.
 *   - Threads 1-3 repeatedly read subblocks 2 and 3.
 *
 * This isolates the case FS-MESI should help most: writes to one sector of a
 * line should not force readers in other sectors to refetch.
 */

#define _GNU_SOURCE
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#ifdef SE_MODE_BUILD
#include "gem5/m5ops.h"
#endif

#define NUM_THREADS 4
#define CACHELINE_BYTES 64
#define UINT32_PER_LINE (CACHELINE_BYTES / sizeof(uint32_t))

static volatile uint32_t shared_line[UINT32_PER_LINE] __attribute__((aligned(64)));
static uint32_t loop_count __attribute__((aligned(64)));
static volatile uint64_t reader_sink[NUM_THREADS] __attribute__((aligned(64)));
static pthread_barrier_t start_barrier __attribute__((aligned(64)));

static void* writer_reader_mix(void* arg)
{
    int id = (intptr_t)arg;

    pthread_barrier_wait(&start_barrier);

    if (id == 0) {
        uint32_t value = 0;
        for (uint32_t i = 0; i < loop_count; i++) {
            value += 1;
            shared_line[0] = value; /* pure store into bytes 0-3, subblock 0 */
        }
    } else {
        uint64_t sum = 0;
        for (uint32_t i = 0; i < loop_count; i++) {
            sum += shared_line[8];  /* bytes 32-35, subblock 1 */
            sum += shared_line[12]; /* bytes 48-51, subblock 1 */
        }
        reader_sink[id] = sum;
    }

    return NULL;
}

int main(int argc, char* argv[])
{
    loop_count = (argc == 2) ? (1U << atoi(argv[1])) : (1U << 18);

    printf("Cache line base : %p\n", (void*)shared_line);
    printf("writer slot     : shared_line[0] @ %p\n", (void*)&shared_line[0]);
    printf("reader slots    : shared_line[8] @ %p, shared_line[12] @ %p\n",
           (void*)&shared_line[8], (void*)&shared_line[12]);
    printf("loop_count      : %u\n", loop_count);

    for (int i = 0; i < UINT32_PER_LINE; i++)
        shared_line[i] = 0;

    shared_line[8] = 0x11111111;
    shared_line[12] = 0x22222222;

    for (int i = 0; i < NUM_THREADS; i++)
        reader_sink[i] = 0;

    pthread_barrier_init(&start_barrier, NULL, NUM_THREADS);

    pthread_t threads[NUM_THREADS];

#ifdef SE_MODE_BUILD
    m5_reset_stats(0, 0);
#endif

    for (int i = 0; i < NUM_THREADS; i++)
        pthread_create(&threads[i], NULL, writer_reader_mix, (void*)(intptr_t)i);

    for (int i = 0; i < NUM_THREADS; i++)
        pthread_join(threads[i], NULL);

#ifdef SE_MODE_BUILD
    m5_dump_stats(0, 0);
#endif

    pthread_barrier_destroy(&start_barrier);

    if (shared_line[0] != loop_count) {
        printf("MISMATCH writer: expected %u got %u\n", loop_count, shared_line[0]);
        return 1;
    }

    if (shared_line[8] != 0x11111111 || shared_line[12] != 0x22222222) {
        printf("MISMATCH readers: unexpected data %u %u\n",
               shared_line[8], shared_line[12]);
        return 1;
    }

    printf("All values correct. reader sinks: %llu %llu %llu\n",
           (unsigned long long)reader_sink[1],
           (unsigned long long)reader_sink[2],
           (unsigned long long)reader_sink[3]);

    return 0;
}
