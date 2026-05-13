#!/usr/bin/env bash
# Run all microbenchmarks under gem5 SE mode with MSI protocol.
# Usage (inside docker):
#   source setup_env.sh && gem5docker --exec "bash scripts/run_benchmarks_msi.sh"

set -e

BIN_DIR="$FSMESI_ROOT/benchmarks/build/bin"
LOOP_SHIFT="${LOOP_SHIFT:-16}"   # 1 << 16 = 65,536 iterations
RESULTS_DIR="$FSMESI_ROOT/results/msi"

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
    echo "==> Running: $BENCH (loop_shift=$LOOP_SHIFT) [MSI]"
    echo "========================================================"
    OUTDIR="$RESULTS_DIR/$BENCH-shift${LOOP_SHIFT}-clean"
    rm -rf "$OUTDIR"
    OUTDIR="$OUTDIR" \
        bash "$FSMESI_ROOT/scripts/run_se_msi.sh" "$BIN_DIR/$BENCH" "$LOOP_SHIFT"
    echo ""
done

echo "==> All benchmarks done. Results in $RESULTS_DIR/"
