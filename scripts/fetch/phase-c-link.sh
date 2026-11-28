#!/bin/bash
# Phase C: link the compiled objects into a real ARM Mach-O using ld64.lld
# (Ubuntu ships it as ld64.lld-14, not ld64.lld).
cd "$HOME/iboot" || exit 1
B=build-fw/build/ipad2-LLB-DEBUG
LLD=$(command -v ld64.lld-14 || command -v ld64.lld || ls /usr/lib/llvm-14/bin/ld64.lld)
echo "using: $LLD"

OBJS=$(find "$B" -name '*.o' | sort)
PD="$B/platform/defaults/PLATFORM_DEFAULT.a"
LIBS=$(find build-fw/build -name '*.a' | grep -v 'PLATFORM_DEFAULT' | sort)

"$LLD" -arch armv7 \
  -platform_version ios 9.0.0 9.0.0 \
  -static -e _start -seg1addr 0x34000000 \
  -o "$B/LLB.wsl.sys" \
  $OBJS $PD $LIBS > /tmp/pass4.out 2> /tmp/pass4.log
rc=$?
echo "EXIT4=$rc"
if [ $rc -eq 0 ]; then
  file "$B/LLB.wsl.sys"; ls -l "$B/LLB.wsl.sys"
  python3 - "$B/LLB.wsl.sys" <<'PY'
import struct, sys
d = open(sys.argv[1], 'rb').read()
m = struct.unpack('<I', d[:4])[0]
names = {0xfeedface: 'MH_MAGIC (32-bit Mach-O)', 0xfeedfacf: 'MH_MAGIC_64'}
print('magic 0x%08x %s, size %d bytes' % (m, names.get(m, '?'), len(d)))
PY
else
  echo "--- errors (first 12) ---"
  grep -iE 'error|undefined|duplicate' /tmp/pass4.log | head -12
  echo "--- log tail ---"
  tail -6 /tmp/pass4.log
fi
