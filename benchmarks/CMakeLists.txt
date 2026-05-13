cmake_minimum_required(VERSION 3.18 FATAL_ERROR)
project(fs-benchmarks LANGUAGES C ASM)

# ── Build modes ───────────────────────────────────────────────────────────────
# SE mode (gem5 syscall emulation): links against libm5, enables m5ops ROI markers
#   cmake -DSE_MODE=true -DGEM5_PATH=/path/to/gem5 ..
#
# Plain mode (native run, no gem5):
#   cmake ..

option(SE_MODE "Build for gem5 SE mode (links libm5, enables m5ops)" OFF)

set(GEM5_PATH "" CACHE PATH "Path to gem5 source (required for SE_MODE)")

# ── Compiler flags ────────────────────────────────────────────────────────────
set(CMAKE_C_STANDARD 11)
set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -Wall -Werror -g -O0")

if(SE_MODE)
    if("${GEM5_PATH}" STREQUAL "")
        message(FATAL_ERROR "GEM5_PATH must be set when SE_MODE=true")
    endif()
    add_definitions(-DSE_MODE_BUILD)
    set(CMAKE_C_FLAGS "${CMAKE_C_FLAGS} -fno-pie")
    set(CMAKE_EXE_LINKER_FLAGS "${CMAKE_EXE_LINKER_FLAGS} -static -no-pie")
    include_directories(${GEM5_PATH}/include)
    link_directories(${GEM5_PATH}/util/m5/build/x86/out)
endif()

# ── Output directory ──────────────────────────────────────────────────────────
set(CMAKE_RUNTIME_OUTPUT_DIRECTORY ${CMAKE_BINARY_DIR}/bin)
set(CMAKE_EXPORT_COMPILE_COMMANDS ON)

# ── Targets ───────────────────────────────────────────────────────────────────
set(THREADS_PREFER_PTHREAD_FLAG ON)
find_package(Threads REQUIRED)

set(BENCHMARKS
    false-sharing
    false-sharing-two-threads
    no-false-sharing
    subblock-readmostly
    true-sharing
    fs-ts-diffline
    fs-ts-sameline
)

foreach(BENCH ${BENCHMARKS})
    add_executable(${BENCH} ${BENCH}.c)
    if(SE_MODE)
        target_link_libraries(${BENCH} PRIVATE Threads::Threads PRIVATE m5)
    else()
        target_link_libraries(${BENCH} PRIVATE Threads::Threads)
    endif()
endforeach()
