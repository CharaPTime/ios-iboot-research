#!/bin/bash
# Phase B: try to cross-compile the real firmware (iPad2 / LLB) on Linux with clang.
cd "$HOME/iboot" || exit 1

CC_ARM="clang --target=arm-none-eabi -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp"

make -f makefiles/main.mk \
  APPLICATION=iBoot \
  SUB_TARGET=ipad2 \
  PRODUCT=LLB \
  BUILD=DEBUG \
  CONFIG="" \
  CONFIG_FILE="$PWD/apps/iBoot/config/ipad2-config-base.mk" \
  IMAGE_TYPE=illb \
  IMAGE_FORMAT=img3 \
  CRYPTO_HASH=sha1 \
  DEVMAP_EPOCH=1 \
  DEVMAP_PRODUCT_ID=1 \
  XBS_BUILD_TAG='"wsl-localbuild"' \
  OBJROOT="$PWD/build-fw" \
  SYMROOT="$PWD/build-fw" \
  TOOLS_BIN="$PWD/build-fw/build/tools" \
  DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL \
  CC="$CC_ARM" \
  CPP="$CC_ARM" \
  AR=arm-none-eabi-ar \
  NM=arm-none-eabi-nm \
  RANLIB=arm-none-eabi-ranlib \
  build > /tmp/phase-b.log 2>&1
echo "EXIT=$?"
echo "=== error histogram ==="
grep -E 'error:' /tmp/phase-b.log | sed 's/.*error: //' | sort | uniq -c | sort -rn | head -15
echo "=== first errors ==="
grep -E 'error:' /tmp/phase-b.log | head -10
echo "=== counts ==="
echo "objects: $(find build-fw/build -name '*.o' 2>/dev/null | wc -l)   CC lines: $(grep -cE '^CC  ' /tmp/phase-b.log)"
echo "=== tail ==="
tail -8 /tmp/phase-b.log
