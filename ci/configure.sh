#!/usr/bin/env bash
# Configure the build for phones with a Dimensity 7200 (Cortex-A715 and A510).
# Usage: configure.sh <source directory> <build directory>
set -euo pipefail
source_dir="$1"
build_dir="$2"

# Everything here has been required of ARM processors since 2017 to 2018, besides this phone it
# includes nearly all that can run EEVEE.
cpu_flags="-march=armv8.2-a+fp16+dotprod+rcpc -mtune=cortex-a715"

# For the configuration files, which are loaded before the toolchain.
export BLENDER_TARGET_ANDROID=ON

cmake -S "$source_dir" -B "$build_dir" -G Ninja \
  -C "$source_dir/build_files/cmake/config/blender_release.cmake" \
  -DCMAKE_TOOLCHAIN_FILE="$source_dir/build_files/cmake/platform/platform_android_toolchain.cmake" \
  -DANDROID_ABI=arm64-v8a \
  -DANDROID_NDK_ROOT="$ANDROID_NDK_ROOT" \
  -DCMAKE_BUILD_TYPE=Release \
  -DCMAKE_C_FLAGS="$cpu_flags" \
  -DCMAKE_CXX_FLAGS="$cpu_flags" \
  -DHOST_C_COMPILER="$HOST_CC" \
  -DHOST_CXX_COMPILER="$HOST_CXX" \
  -DWITH_COMPILER_CCACHE=ON \
  -DWITH_COMPILER_PRECOMPILED_HEADERS=OFF
