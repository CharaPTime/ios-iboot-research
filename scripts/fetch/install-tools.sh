#!/bin/bash
set -x
export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
  clang lld llvm build-essential pkg-config ca-certificates \
  gcc-arm-none-eabi binutils-arm-none-eabi libnewlib-arm-none-eabi \
  python3 python3-pip xxd
echo "=== done ==="
clang --version | head -1
arm-none-eabi-gcc --version | head -1
