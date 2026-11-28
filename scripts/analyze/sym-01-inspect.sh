#!/bin/bash
# Phase A-1: fingerprint the real iPad2 iOS 4.3 iBoot binary and our iOS 9 objects
BIN=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
echo "== target binary =="
ls -l "$BIN"
xxd -l 64 "$BIN"
python3 - "$BIN" <<'PY'
import struct, sys
d = open(sys.argv[1], 'rb').read()
print('size 0x%x (%d)' % (len(d), len(d)))
for magic, name in ((0xfeedface, 'Mach-O 32'), (0x3gmI'.encode(), 'img3')):
    pass
m = struct.unpack('>I', d[:4])[0]
print('BE 0x%08x  LE 0x%08x' % (m, struct.unpack('<I', d[:4])[0]))
# look for the img3 wrapping
print('first 4 ascii:', d[:4])
PY
echo
echo "== disassembly sanity (thumb) =="
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb --start-address=0 --stop-address=64 "$BIN" | tail -20
echo
echo "== our objects: symbol count =="
cd "$HOME/iboot" || exit 1
arm-none-eabi-nm --defined-only build-fw/build/ipad2-LLB-DEBUG/apps/iBoot/main.o 2>/dev/null | head -5
echo "total functions in all LLB objects:"
for f in build-fw/build/ipad2-LLB-DEBUG/**/*.o; do :; done
arm-none-eabi-nm --defined-only build-fw/build/ipad2-LLB-DEBUG/apps/iBoot/*.o 2>/dev/null | grep -ci " [tT] "
