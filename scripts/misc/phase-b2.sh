#!/bin/bash
# Phase B2: full two-pass build (app -> library_list, libraries -> libs, app -> link)
cd "$HOME/iboot" || exit 1

CC_ARM="clang --target=arm-none-eabi -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp"
COMMON="APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=LLB BUILD=DEBUG CONFIG= \
CONFIG_FILE=$PWD/apps/iBoot/config/ipad2-config-base.mk IMAGE_TYPE=illb IMAGE_FORMAT=img3 \
CRYPTO_HASH=sha1 DEVMAP_EPOCH=1 DEVMAP_PRODUCT_ID=1 XBS_BUILD_TAG=\"wsl-localbuild\" \
OBJROOT=$PWD/build-fw SYMROOT=$PWD/build-fw TOOLS_BIN=$PWD/build-fw/build/tools \
DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL CC=\"$CC_ARM\" CPP=\"$CC_ARM\" \
AR=arm-none-eabi-ar NM=arm-none-eabi-nm RANLIB=arm-none-eabi-ranlib"

echo "=== pass 1: library_list ==="
eval make -f makefiles/main.mk $COMMON library_list > /tmp/pass1.log 2>&1
echo "EXIT1=$?"; tail -3 /tmp/pass1.log

echo "=== gather $(LIBLIST) ==="
mkdir -p build-fw/build
cat /dev/null $(find build-fw/build -name '*.library_list' 2>/dev/null) | sort | uniq > build-fw/build/library_list
wc -l < build-fw/build/library_list

echo "=== pass 2: libraries ==="
eval make -j4 -f makefiles/libraries.mk build MAKEPHASE=libraries LIBLIST=$PWD/build-fw/build/library_list $COMMON > /tmp/pass2.log 2>&1
echo "EXIT2=$?"
echo "libs built: $(find build-fw/build -name '*.a' | wc -l)"
grep -E 'error:' /tmp/pass2.log | head -10
tail -5 /tmp/pass2.log

echo "=== pass 3: link ==="
eval make -f makefiles/main.mk $COMMON build > /tmp/pass3.log 2>&1
echo "EXIT3=$?"
echo "objects: $(find build-fw/build/ipad2-LLB-DEBUG -name '*.o' | wc -l)"
echo "--- link errors ---"
grep -E 'error:|Error [0-9]|undefined' /tmp/pass3.log | head -10
tail -6 /tmp/pass3.log
