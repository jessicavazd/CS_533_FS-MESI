# FS-MESI

A sectored cache coherence protocol that extends MESI with subblock-level coherence to eliminate false-sharing invalidations. Implemented in gem5 Ruby/SLICC and evaluated against standard MESI_Two_Level.

## Overview

Standard MESI treats the entire cache line as the unit of coherence. When one thread writes a single word, all other caches holding that line receive an invalidation — even if they only care about a different part of the line. This is false sharing, and it is the dominant source of coherence overhead in multi-threaded workloads where threads write to adjacent data on the same cache line.

FS-MESI (False-Sharing MESI) divides each 64B cache line into four 16B **subblocks**, each tracked with its own MESI state (Invalid, Exclusive, Shared, Dirty). A write to subblock k only invalidates caches that hold subblock k — caches holding other subblocks of the same line are unaffected.

The protocol is based on Liu & King (1997), *"Implementing Coherence in Sectored Caches"*, adapted for a directory-based two-level hierarchy in gem5.

**Key results (LOOP_SHIFT=16):**

| Benchmark | MESI simTicks | FS-MESI simTicks | Speedup |
|---|---:|---:|---:|
| `false-sharing` | 4,361,449,500 | 1,745,828,000 | **60.0%** |
| `false-sharing-two-threads` | 2,942,083,000 | 1,469,124,500 | **50.1%** |
| `subblock-readmostly` | 2,709,380,000 | 1,596,740,000 | **41.1%** |
| `true-sharing` | 9,323,857,500 | 9,341,860,000 | ~0% |
| `no-false-sharing` | 1,809,361,500 | 1,811,256,000 | ~0% |

See [`docs/results.md`](docs/results.md) for the full comparison.

---

## Documentation

| Document | Description |
|---|---|
| [`docs/design_implementation.md`](docs/design_implementation.md) | Full protocol design, state machines, transition tables, end-to-end message traces, and performance analysis |
| [`docs/results.md`](docs/results.md) | Benchmark results comparing MESI vs FS-MESI across all 7 workloads |
| `docs/sectored_caches.pdf` | Liu & King 1997 reference paper |

---

## Setup

### Prerequisites

- Docker (with the Docker CLI available in your shell)
- git (with submodule support)

### 1. Clone the repository

```bash
git clone --recurse-submodules git@github.com:jessicavazd/FS-MESI.git
cd FS-MESI
```

If you already cloned without `--recurse-submodules`:

```bash
git submodule update --init --recursive
```

### 2. Build the Docker image

```bash
source setup_env.sh
gem5docker --build
```

This builds the `gem5-env` Docker image from the local `Dockerfile` (extending `ghcr.io/gem5/devcontainer:bootcamp-2024`). A persistent `ccache` directory is mounted at `.ccache-gem5/` so repeated builds are faster.

### 3. Apply gem5 patches

The FS-MESI protocol files and base gem5 modifications are stored as a patch (not committed directly into the submodule):

```bash
source setup_env.sh
./scripts/gem5_patch.sh apply
```

To regenerate the patch after modifying files inside `gem5/`:

```bash
./scripts/gem5_patch.sh generate
```

> Do not commit the `gem5/` directory directly — only commit `patches/gem5.patch`.

### 4. Build gem5

Build the three protocol targets inside the container:

```bash
# FS-MESI Two Level (this project's protocol)
gem5docker --exec "scons defconfig build/X86_FS_MESI/ build_opts/X86_FS_MESI"
scons menuconfig build/X86_FS_MESI/
# Check in TUI: Ruby  ---> Enable  ---> Ruby protocols  ---> FS_MESI two level
gem5docker --exec "scons build/X86_FS_MESI/gem5.opt -j\$(( \$(nproc) - 4 ))"
```

```bash
# MESI Two Level (baseline for comparison)
gem5docker --exec "scons defconfig build/X86_MESI/ build_opts/X86_MESI_Two_Level"
scons menuconfig build/X86_MESI/
# Check in TUI: Ruby  ---> Enable  ---> Ruby protocols  ---> MESI two level
gem5docker --exec "scons build/X86_MESI/gem5.opt -j\$(( \$(nproc) - 4 ))"
```

```bash
# MSI (optional additional baseline)
gem5docker --exec "scons defconfig build/X86_MSI/ build_opts/X86_MSI"
scons menuconfig build/X86_MSI/
# Check in TUI: Ruby  ---> Enable  ---> Ruby protocols  ---> MSI
gem5docker --exec "scons build/X86_MSI/gem5.opt -j\$(( \$(nproc) - 4 ))"
```

### 5. Compile the benchmarks

```bash
gem5docker --exec "bash scripts/compile_fs.sh"
```

Binaries are written to `benchmarks/build/bin/`.

### 6. Run the benchmarks

**FS-MESI Two Level:**

```bash
gem5docker --exec "bash scripts/run_benchmarks_fsmesi.sh"
# Results → results/fsmesi/<benchmark>-shift16-clean/
```

**MESI Two Level:**

```bash
gem5docker --exec "bash scripts/run_benchmarks_mesi.sh"
# Results → results/mesi/<benchmark>-shift16-clean/
```

**MSI:**

```bash
gem5docker --exec "bash scripts/run_benchmarks_msi.sh"
# Results → results/msi/<benchmark>-shift16-clean/
```

`LOOP_SHIFT` controls workload size — each benchmark runs `1 << LOOP_SHIFT` iterations (default: `16` = 65,536 iterations):

```bash
gem5docker --exec "LOOP_SHIFT=15 bash scripts/run_benchmarks_fsmesi.sh"
```

To run a single benchmark directly:

```bash
OUTDIR=results/fsmesi/false-sharing \
  gem5docker --exec "bash scripts/run_se_fsmesi.sh \
    benchmarks/build/bin/false-sharing 16"
```

---

## Benchmarks

| Benchmark | Description |
|---|---|
| `false-sharing` | 4 threads each write a different 16B sector of the same 64B line — canonical false sharing |
| `false-sharing-two-threads` | Same as above with 2 threads (sectors 0 and 1) |
| `no-false-sharing` | Each thread writes its own private cache line — no sharing, lower-bound control |
| `subblock-readmostly` | Thread 0 writes sector 0 while threads 1–3 repeatedly read sector 2 |
| `true-sharing` | Thread 0 writes a shared variable under a mutex while threads 1–3 read it — pure true sharing |
| `fs-ts-diffline` | Threads interleave false-sharing writes with true-sharing on a separate line |
| `fs-ts-sameline` | Threads interleave false-sharing writes (sectors 1–3) with atomic true-sharing on sector 0 of the same line |

---

## Configuration

The run scripts respect the following environment variables:

| Variable | Default | Description |
|---|---|---|
| `NUM_CPUS` | `5` | Number of simulated CPUs (1 main + 4 worker threads) |
| `CACHELINE_SIZE` | `64` | Cache line size in bytes |
| `CPU_TYPE` | `X86TimingSimpleCPU` | gem5 CPU model |
| `MEM_SIZE` | `4GiB` | Simulated memory size |
| `L1D_SIZE` | `32KiB` | L1 data cache size |
| `L1D_ASSOC` | `8` | L1 data cache associativity |
| `L1I_SIZE` | `32KiB` | L1 instruction cache size |
| `L1I_ASSOC` | `8` | L1 instruction cache associativity |
| `L2_SIZE` | `16MiB` | L2 cache size |
| `L2_ASSOC` | `16` | L2 cache associativity |
| `LOOP_SHIFT` | `16` | Benchmark iteration count as `1 << LOOP_SHIFT` |
| `OUTDIR` | `results/` | Output directory for gem5 stats |
