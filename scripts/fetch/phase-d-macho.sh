#!/bin/bash
# Phase D: build the same LLB with clang targeting armv7-apple-ios so the objects
# are Mach-O, then link them with ld64.lld into a real ARMv7 Mach-O executable.
# (Apple's build does exactly this with Xcode's clang + ld64; we substitute LLD.)
cd "$HOME/iboot" || exit 1

CC_APPLE="clang --target=armv7-apple-ios9.0.0 -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp -mthumb"
OBJROOT="$PWD/build-macho"
COMMON="APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=LLB BUILD=DEBUG CONFIG= \
CONFIG_FILE=$PWD/apps/iBoot/config/ipad2-config-base.mk IMAGE_TYPE=illb IMAGE_FORMAT=img3 \
CRYPTO_HASH=sha1 DEVMAP_EPOCH=1 DEVMAP_PRODUCT_ID=1 XBS_BUILD_TAG=\"wsl-localbuild\" \
OBJROOT=$OBJROOT SYMROOT=$OBJROOT TOOLS_BIN=$OBJROOT/build/tools \
DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL CC=\"$CC_APPLE\" CPP=\"$CC_APPLE\" \
AR=llvm-ar-14 NM=llvm-nm-14 RANLIB=llvm-ranlib-14 \
CHECK_LIBLIST=python3\ $PWD/tools/check_liblist.py"

mkdir -p "$OBJROOT/build/include/lib/mib"
awk -f lib/mib/mib_gen_hdr.awk "$OBJROOT/build/include/lib/mib" lib/mib/mib.base

echo "=== pass 1: app objects ==="
eval make -f makefiles/main.mk $COMMON library_list > /tmp/d1.log 2>&1
echo "EXIT1=$?"; grep -E 'error:' /tmp/d1.log | head -5; tail -2 /tmp/d1.log

LIBLIST_FILE="$OBJROOT/build/library_list"
cat /dev/null $(find "$OBJROOT/build" -name '*.library_list' 2>/dev/null) | sort | uniq > "$LIBLIST_FILE"
python3 - "$LIBLIST_FILE" <<'PY'
import sys
p = sys.argv[1]
extra = ['-Iarch/arm/include', '-Iplatform/s5l8940x/include', '-Itarget/ipad2/include', '-Ilib/pki']
out = []
for l in open(p):
    l = l.strip()
    if not l:
        continue
    parts = l.split('~')
    for e in extra:
        if e not in parts:
            parts.append(e)
    out.append('~'.join(parts))
open(p, 'w').write('\n'.join(out) + '\n')
print('lib specs:', len(out))
PY

echo "=== pass 2: libraries (Mach-O objects) ==="
eval make -j4 -f makefiles/libraries.mk build MAKEPHASE=libraries LIBLIST=$LIBLIST_FILE $COMMON > /tmp/d2.log 2>&1
echo "EXIT2=$?"; grep -E 'error:' /tmp/d2.log | head -5
echo "libs: $(find $OBJROOT/build -name '*.a' | wc -l)"

echo "=== pass 3: app objects again (after libs) ==="
eval make -f makefiles/main.mk $COMMON build > /tmp/d3.log 2>&1
echo "EXIT3=$?"
grep -E 'error:' /tmp/d3.log | head -5
echo "objects: $(find $OBJROOT/build/ipad2-LLB-DEBUG -name '*.o' | wc -l)"
file "$(find $OBJROOT/build/ipad2-LLB-DEBUG -name 'boot.o' | head -1)" 2>/dev/null
