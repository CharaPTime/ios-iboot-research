#!/bin/bash
# Phase B4: add lib/pki to the library include paths (lib/ticket includes libDER
# headers as <libDER/libDER.h>), rerun libraries, then retry the link.
cd "$HOME/iboot" || exit 1

CC_ARM="clang --target=arm-none-eabi -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp"
COMMON="APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=LLB BUILD=DEBUG CONFIG= \
CONFIG_FILE=$PWD/apps/iBoot/config/ipad2-config-base.mk IMAGE_TYPE=illb IMAGE_FORMAT=img3 \
CRYPTO_HASH=sha1 DEVMAP_EPOCH=1 DEVMAP_PRODUCT_ID=1 XBS_BUILD_TAG=\"wsl-localbuild\" \
OBJROOT=$PWD/build-fw SYMROOT=$PWD/build-fw TOOLS_BIN=$PWD/build-fw/build/tools \
DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL CC=\"$CC_ARM\" CPP=\"$CC_ARM\" \
AR=arm-none-eabi-ar NM=arm-none-eabi-nm RANLIB=arm-none-eabi-ranlib \
CHECK_LIBLIST=python3\ $PWD/tools/check_liblist.py"

LIBLIST_FILE="$PWD/build-fw/build/library_list"
python3 - "$LIBLIST_FILE" <<'PY'
import sys
p = sys.argv[1]
lines = [l.rstrip('\n') for l in open(p) if l.strip()]
extra = ['-Iarch/arm/include', '-Iplatform/s5l8940x/include', '-Itarget/ipad2/include', '-Ilib/pki']
out = []
for l in lines:
    parts = l.split('~')
    for e in extra:
        if e not in parts:
            parts.append(e)
    out.append('~'.join(parts))
open(p, 'w').write('\n'.join(out) + '\n')
print('specs patched', len(out))
PY

echo "=== pass 2: libraries ==="
eval make -j4 -f makefiles/libraries.mk build MAKEPHASE=libraries LIBLIST=$LIBLIST_FILE $COMMON > /tmp/pass2.log 2>&1
echo "EXIT2=$?"
echo "libs: $(find build-fw/build -name '*.a' | wc -l)"
grep -E 'error:' /tmp/pass2.log | head -5

echo "=== pass 3: link ==="
eval make -f makefiles/main.mk $COMMON build > /tmp/pass3.log 2>&1
echo "EXIT3=$?"
echo "--- link stage output ---"
grep -E "^(LD|CC|CP|AR)|error|Error|undefined|No rule" /tmp/pass3.log | head -12
tail -5 /tmp/pass3.log
