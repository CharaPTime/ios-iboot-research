#!/bin/bash
# 编一份 PRODUCT=iBoot 的对象，用于和 9.0 的 iBoot 镜像做同产物匹配
cd "$HOME/iboot" || exit 1
CC_ARM="clang --target=arm-none-eabi -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp"
OBJROOT="$PWD/build-iboot"
COMMON="APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=iBoot BUILD=DEBUG CONFIG= \
CONFIG_FILE=$PWD/apps/iBoot/config/ipad2-config-base.mk IMAGE_TYPE=ibot IMAGE_FORMAT=img3 \
CRYPTO_HASH=sha1 DEVMAP_EPOCH=1 DEVMAP_PRODUCT_ID=1 XBS_BUILD_TAG=\"wsl-localbuild\" \
OBJROOT=$OBJROOT SYMROOT=$OBJROOT TOOLS_BIN=$OBJROOT/build/tools \
DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL CC=\"$CC_ARM\" CPP=\"$CC_ARM\" \
AR=arm-none-eabi-ar NM=arm-none-eabi-nm RANLIB=arm-none-eabi-ranlib \
CHECK_LIBLIST=python3\ $PWD/tools/check_liblist.py"

mkdir -p "$OBJROOT/build/include/lib/mib"
awk -f lib/mib/mib_gen_hdr.awk "$OBJROOT/build/include/lib/mib" lib/mib/mib.base >/dev/null 2>&1

eval make -f makefiles/main.mk $COMMON library_list > /tmp/i1.log 2>&1 || true
cat /dev/null $(find "$OBJROOT/build" -name '*.library_list' 2>/dev/null) | sort | uniq > "$OBJROOT/build/library_list"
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
eval make -j4 -f makefiles/libraries.mk build MAKEPHASE=libraries LIBLIST=$OBJROOT/build/library_list $COMMON > /tmp/i2.log 2>&1 || true
eval make -f makefiles/main.mk $COMMON build > /tmp/i3.log 2>&1 || true
echo "iBoot objects: $(find $OBJROOT/build/ipad2-iBoot-DEBUG -name '*.o' 2>/dev/null | wc -l)"
echo "libs:          $(find $OBJROOT/build -name '*.a' 2>/dev/null | wc -l)"
