#!/usr/bin/env bash
# Run a binary under gem5 SE mode using the FS_MESI_Two_Level Ruby protocol
# via gem5/configs/deprecated/example/se.py.
#
# Usage (inside docker):
#   source setup_env.sh && gem5docker --exec "bash scripts/run_se_fsmesi.sh <binary> [binary_args...]"
#
# Example:
#   OUTDIR=$FSMESI_ROOT/results/fsmesi/false-sharing gem5docker --exec "bash scripts/run_se_fsmesi.sh \
#       $FSMESI_ROOT/benchmarks/build/bin/false-sharing 15"

set -e

# ── defaults ──────────────────────────────────────────────────────────────────
NUM_CPUS="${NUM_CPUS:-5}"
CACHELINE_SIZE="${CACHELINE_SIZE:-64}"
CPU_TYPE="${CPU_TYPE:-X86TimingSimpleCPU}"
MEM_SIZE="${MEM_SIZE:-4GiB}"
L1D_SIZE="${L1D_SIZE:-32KiB}"
L1D_ASSOC="${L1D_ASSOC:-8}"
L1I_SIZE="${L1I_SIZE:-32KiB}"
L1I_ASSOC="${L1I_ASSOC:-8}"
L2_SIZE="${L2_SIZE:-16MiB}"
L2_ASSOC="${L2_ASSOC:-16}"
NUM_L2="${NUM_L2:-1}"
NUM_DIRS="${NUM_DIRS:-1}"
OUTDIR="${OUTDIR:-$FSMESI_ROOT/results/fsmesi}"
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
    "${FSMESI_ROOT}/gem5/build/X86_FS_MESI/gem5.opt"
    --outdir="${OUTDIR}"
    "${FSMESI_ROOT}/gem5/configs/deprecated/example/se.py"
    --ruby
    --num-cpus="${NUM_CPUS}"
    --cacheline_size="${CACHELINE_SIZE}"
    --cpu-type="${CPU_TYPE}"
    --mem-size="${MEM_SIZE}"
    --l1d_size="${L1D_SIZE}"
    --l1d_assoc="${L1D_ASSOC}"
    --l1i_size="${L1I_SIZE}"
    --l1i_assoc="${L1I_ASSOC}"
    --l2_size="${L2_SIZE}"
    --l2_assoc="${L2_ASSOC}"
    --num-l2caches="${NUM_L2}"
    --num-dirs="${NUM_DIRS}"
    --cmd="${BINARY}"
)

if [ -n "${BINARY_ARGS}" ]; then
    CMD+=(--options="${BINARY_ARGS}")
fi

echo "==> Running: ${CMD[*]}"
echo ""
"${CMD[@]}"
