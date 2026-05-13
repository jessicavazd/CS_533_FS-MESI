#!/usr/bin/env bash
# Run all microbenchmarks under gem5 SE mode with FS_MESI_Two_Level protocol.
# Usage (inside docker):
#   source setup_env.sh && gem5docker --exec "bash scripts/run_benchmarks_fsmesi.sh"

set -e

BIN_DIR="$FSMESI_ROOT/benchmarks/build/bin"
LOOP_SHIFT="${LOOP_SHIFT:-16}"   # 1 << 16 = 65,536 iterations (keep sim fast)
RESULTS_DIR="$FSMESI_ROOT/results/fsmesi"

mkdir -p "$RESULTS_DIR"

BENCHMARKS=(
    "false-sharing"
    "false-sharing-two-threads"
    "no-false-sharing"
    "subblock-readmostly"
    "true-sharing"
    "fs-ts-diffline"
    "fs-ts-sameline"
)

for BENCH in "${BENCHMARKS[@]}"; do
    echo "========================================================"
    echo "==> Running: $BENCH (loop_shift=$LOOP_SHIFT) [FS_MESI_Two_Level]"
    echo "========================================================"
    OUTDIR="$RESULTS_DIR/$BENCH-shift${LOOP_SHIFT}-clean"
    rm -rf "$OUTDIR"
    OUTDIR="$OUTDIR" \
        bash "$FSMESI_ROOT/scripts/run_se_fsmesi.sh" "$BIN_DIR/$BENCH" "$LOOP_SHIFT"
    echo ""
done

echo "==> All benchmarks done. Results in $RESULTS_DIR/"
