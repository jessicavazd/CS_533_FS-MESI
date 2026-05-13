#!/usr/bin/env bash
# Compile false-sharing microbenchmark for gem5 SE mode.
# Run this inside the gem5 docker container:
#   source setup_env.sh && gem5docker --exec "bash compile_fs.sh"

set -e

GEM5_PATH="$FSMESI_ROOT/gem5"
BENCH_DIR="$FSMESI_ROOT/benchmarks"
BUILD_DIR="$BENCH_DIR/build"

# Step 1: Build libm5.a if not already built
M5_LIB="$GEM5_PATH/util/m5/build/x86/out/libm5.a"
if [ ! -f "$M5_LIB" ]; then
    echo "==> Building libm5.a..."
    cd "$GEM5_PATH/util/m5"
    scons build/x86/out/libm5.a
else
    echo "==> libm5.a already exists, skipping."
fi

# Step 2: Build false-sharing microbenchmarks in SE mode
echo "==> Building false-sharing microbenchmarks (SE mode)..."
mkdir -p "$BUILD_DIR"
cd "$BUILD_DIR"
rm -rf *
cmake \
    -DSE_MODE=true \
    -DGEM5_PATH="$GEM5_PATH" \
    ..
cmake --build . \
    --target false-sharing \
    --target false-sharing-two-threads \
    --target no-false-sharing \
    --target subblock-readmostly \
    --target true-sharing \
    --target fs-ts-diffline \
    --target fs-ts-sameline

echo ""
echo "==> Done. Binaries at:"
echo "    $BUILD_DIR/bin/false-sharing"
echo "    $BUILD_DIR/bin/false-sharing-two-threads"
echo "    $BUILD_DIR/bin/no-false-sharing"
echo "    $BUILD_DIR/bin/subblock-readmostly"
echo "    $BUILD_DIR/bin/true-sharing"
echo "    $BUILD_DIR/bin/fs-ts-diffline"
echo "    $BUILD_DIR/bin/fs-ts-sameline"
