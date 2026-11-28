#!/bin/bash
# 编一份 RELEASE 版 LLB，用来和真机 9.0 的 LLB 体积做对比
cd "$HOME/iboot" || exit 1
CC_ARM="clang --target=arm-none-eabi -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp"
OBJROOT="$PWD/build-rel"
COMMON="APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=LLB BUILD=RELEASE CONFIG= \
CONFIG_FILE=$PWD/apps/iBoot/config/ipad2-config-base.mk IMAGE_TYPE=illb IMAGE_FORMAT=img3 \
CRYPTO_HASH=sha1 DEVMAP_EPOCH=1 DEVMAP_PRODUCT_ID=1 XBS_BUILD_TAG=\"wsl-localbuild\" \
OBJROOT=$OBJROOT SYMROOT=$OBJROOT TOOLS_BIN=$OBJROOT/build/tools \
DEBUG_FILE_HASH=-DDEBUG_FILE_HASH=0x0ULL CC=\"$CC_ARM\" CPP=\"$CC_ARM\" \
AR=arm-none-eabi-ar NM=arm-none-eabi-nm RANLIB=arm-none-eabi-ranlib \
CHECK_LIBLIST=python3\ $PWD/tools/check_liblist.py"

mkdir -p "$OBJROOT/build/include/lib/mib"
awk -f lib/mib/mib_gen_hdr.awk "$OBJROOT/build/include/lib/mib" lib/mib/mib.base >/dev/null 2>&1

eval make -f makefiles/main.mk $COMMON library_list > /tmp/r1.log 2>&1 || true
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
eval make -j4 -f makefiles/libraries.mk build MAKEPHASE=libraries LIBLIST=$OBJROOT/build/library_list $COMMON > /tmp/r2.log 2>&1 || true
eval make -f makefiles/main.mk $COMMON build > /tmp/r3.log 2>&1 || true
echo "objects: $(find $OBJROOT/build/ipad2-LLB-RELEASE -name '*.o' 2>/dev/null | wc -l)"
echo "libs:    $(find $OBJROOT/build -name '*.a' 2>/dev/null | wc -l)"

python3 - "$OBJROOT" <<'PY'
import glob, os, re, subprocess, sys
root = sys.argv[1]
sec_re = re.compile(r'^\s*\d+\s+(\.\S+)\s+([0-9a-f]+)\s+')
def sizes(paths):
    t = r = 0
    for p in paths:
        out = subprocess.run(['arm-none-eabi-objdump', '-h', p], capture_output=True, text=True).stdout
        for line in out.splitlines():
            m = sec_re.match(line)
            if not m: continue
            n, s = m.group(1), int(m.group(2), 16)
            if n.startswith('.text'): t += s
            elif n.startswith('.rodata'): r += s
    return t, r
objs = glob.glob(os.path.join(root, 'build', 'ipad2-LLB-RELEASE', '**', '*.o'), recursive=True)
libs = glob.glob(os.path.join(root, 'build', 'lib-*', '**', '*.a'), recursive=True) + \
       glob.glob(os.path.join(root, 'build', 'ipad2-LLB-RELEASE', '**', '*.a'), recursive=True)
at, ar = sizes(objs); lt, lr = sizes(libs)
print(f'app({len(objs)} obj): text={at} rodata={ar}')
print(f'libs({len(libs)} ar): text={lt} rodata={lr}')
print(f'TOTAL text+rodata = {at+ar+lt+lr} (0x{at+ar+lt+lr:x})   real LLB payload = 151552 (0x25000)')
PY
