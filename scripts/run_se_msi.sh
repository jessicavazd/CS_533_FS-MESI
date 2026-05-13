#!/usr/bin/env bash
# Run a binary under gem5 SE mode using the MSI Ruby protocol
# via gem5/configs/deprecated/example/se.py.
#
# MSI is single-level: unified L1 per CPU, no L2, 3 virtual networks.
# L1 cache uses l1d_size/l1d_assoc as the unified cache parameters.
#
# Usage (inside docker):
#   source setup_env.sh && gem5docker --exec "bash scripts/run_se_msi.sh <binary> [binary_args...]"
#
# Example:
#   OUTDIR=$FSMESI_ROOT/results/msi/false-sharing gem5docker --exec "bash scripts/run_se_msi.sh \
#       $FSMESI_ROOT/benchmarks/build/bin/false-sharing 15"

set -e

# ── defaults ──────────────────────────────────────────────────────────────────
NUM_CPUS="${NUM_CPUS:-5}"
CACHELINE_SIZE="${CACHELINE_SIZE:-64}"
CPU_TYPE="${CPU_TYPE:-X86TimingSimpleCPU}"
MEM_SIZE="${MEM_SIZE:-4GiB}"
L1D_SIZE="${L1D_SIZE:-32KiB}"     # unified L1 cache size (no split I/D in MSI)
L1D_ASSOC="${L1D_ASSOC:-8}"
NUM_DIRS="${NUM_DIRS:-1}"
OUTDIR="${OUTDIR:-$FSMESI_ROOT/results/msi}"
mkdir -p "${OUTDIR}"

# ── binary + args ─────────────────────────────────────────────────────────────
if [ $# -lt 1 ]; then
    echo "Usage: $0 <binary> [binary_args...]"
    exit 1
fi

BINARY="$1"
shift
BINARY_ARGS="$*"   # remaining args passed to the binary via --options

# ── run ───────────────────────────────────────────────────────────────────────
CMD=(
    "${FSMESI_ROOT}/gem5/build/X86_MSI/gem5.opt"
    --outdir="${OUTDIR}"
    "${FSMESI_ROOT}/gem5/configs/deprecated/example/se.py"
    --ruby
    --num-cpus="${NUM_CPUS}"
    --cacheline_size="${CACHELINE_SIZE}"
    --cpu-type="${CPU_TYPE}"
    --mem-size="${MEM_SIZE}"
    --l1d_size="${L1D_SIZE}"
    --l1d_assoc="${L1D_ASSOC}"
    --num-dirs="${NUM_DIRS}"
    --cmd="${BINARY}"
)

if [ -n "${BINARY_ARGS}" ]; then
    CMD+=(--options="${BINARY_ARGS}")
fi

echo "==> Running: ${CMD[*]}"
echo ""
"${CMD[@]}"
