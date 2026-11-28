#!/bin/bash
# 构建 iBoot RELEASE 对象（与真机 iBoot 镜像同为 RELEASE），供链接顺序对齐使用
cd "$HOME/iboot" || exit 1
CC_ARM="clang --target=arm-none-eabi -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp"
OBJROOT="$PWD/build-iboot-rel"
COMMON="APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=iBoot BUILD=RELEASE CONFIG= \
CONFIG_FILE=$PWD/apps/iBoot/config/ipad2-config-base.mk IMAGE_TYPE=ibot IMAGE_FORMAT=img3 \
CRYPTO_HASH=sha1 DEVMAP_EPOCH=1 DEVMAP_PRODUCT_ID=1 XBS_BUILD_TAG=\"wsl-localbuild\" \
OBJROOT=$OBJROOT SYMROOT=$OBJROOT TOOLS_BIN=$OBJROOT/build/tools \
DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL CC=\"$CC_ARM\" CPP=\"$CC_ARM\" \
AR=arm-none-eabi-ar NM=arm-none-eabi-nm RANLIB=arm-none-eabi-ranlib \
CHECK_LIBLIST=python3\ $PWD/tools/check_liblist.py"

mkdir -p "$OBJROOT/build/include/lib/mib"
awk -f lib/mib/mib_gen_hdr.awk "$OBJROOT/build/include/lib/mib" lib/mib/mib.base >/dev/null 2>&1

eval make -f makefiles/main.mk $COMMON library_list > /tmp/ir1.log 2>&1 || true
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
eval make -j4 -f makefiles/libraries.mk build MAKEPHASE=libraries LIBLIST=$OBJROOT/build/library_list $COMMON > /tmp/ir2.log 2>&1 || true
eval make -f makefiles/main.mk $COMMON build > /tmp/ir3.log 2>&1 || true
echo "objects: $(find $OBJROOT/build/ipad2-iBoot-RELEASE -name '*.o' 2>/dev/null | wc -l)"
echo "libs:    $(find $OBJROOT/build -name '*.a' 2>/dev/null | wc -l)"
