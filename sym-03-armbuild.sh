#!/bin/bash
# Phase S2: rebuild LLB in ARM mode (WITH_THUMB=false) and re-run the matcher,
# to settle whether the iOS 4.3 binary is ARM or Thumb-2 code.
cd "$HOME/iboot" || exit 1

CC_ARM="clang --target=arm-none-eabi -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp"
OBJROOT="$PWD/build-arm"
COMMON="APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=LLB BUILD=DEBUG CONFIG= \
CONFIG_FILE=$PWD/apps/iBoot/config/ipad2-config-base.mk IMAGE_TYPE=illb IMAGE_FORMAT=img3 \
CRYPTO_HASH=sha1 DEVMAP_EPOCH=1 DEVMAP_PRODUCT_ID=1 XBS_BUILD_TAG=\"wsl-localbuild\" \
OBJROOT=$OBJROOT SYMROOT=$OBJROOT TOOLS_BIN=$OBJROOT/build/tools \
DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL CC=\"$CC_ARM\" CPP=\"$CC_ARM\" \
AR=arm-none-eabi-ar NM=arm-none-eabi-nm RANLIB=arm-none-eabi-ranlib \
CHECK_LIBLIST=python3\ $PWD/tools/check_liblist.py WITH_THUMB=false"

mkdir -p "$OBJROOT/build/include/lib/mib"
awk -f lib/mib/mib_gen_hdr.awk "$OBJROOT/build/include/lib/mib" lib/mib/mib.base >/dev/null 2>&1

eval make -f makefiles/main.mk $COMMON library_list > /tmp/s2a.log 2>&1
cat /dev/null $(find "$OBJROOT/build" -name '*.library_list') | sort | uniq > "$OBJROOT/build/library_list"
python3 - "$OBJROOT/build/library_list" <<'PY'
import sys
p = sys.argv[1]
extra = ['-Iarch/arm/include', '-Iplatform/s5l8940x/include', '-Itarget/ipad2/include', '-Ilib/pki']
out = []
for l in open(p):
    l = l.strip()
    if not l: continue
    parts = l.split('~')
    for e in extra:
        if e not in parts: parts.append(e)
    out.append('~'.join(parts))
open(p, 'w').write('\n'.join(out) + '\n')
PY
eval make -j4 -f makefiles/libraries.mk build MAKEPHASE=libraries LIBLIST=$OBJROOT/build/library_list $COMMON > /tmp/s2b.log 2>&1
echo "libs: $(find $OBJROOT/build -name '*.a' | wc -l)"
eval make -f makefiles/main.mk $COMMON build > /tmp/s2c.log 2>&1
echo "objects: $(find $OBJROOT/build/ipad2-LLB-DEBUG -name '*.o' | wc -l)"
file $(find $OBJROOT/build/ipad2-LLB-DEBUG -name 'main.o' | head -1)

BIN=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
for mode in arm thumb; do
  echo "########## ARM-built objects vs target decode=$mode"
  python3 /mnt/e/iOS/iboot-build/sym-match.py "$BIN" "$mode" "$OBJROOT/build/ipad2-LLB-DEBUG" "/tmp/match-armobj-$mode.csv" 0x9FF00000 | tail -2
  awk -F, 'NR>1 && $4 != "-" {print}' "/tmp/match-armobj-$mode.csv" | head -8
done
