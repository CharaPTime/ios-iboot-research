#!/bin/bash
# Phase E: link the Mach-O objects into an ARMv7 Mach-O executable with ld64.lld.
# Mirrors the intent of Apple's ld64 invocation (-static -e _start -seg1addr ...)
cd "$HOME/iboot" || exit 1
B="${1:-build-macho/build/ipad2-LLB-DEBUG}"
LLD=$(command -v ld64.lld-14 || ls /usr/lib/llvm-14/bin/ld64.lld)
echo "using: $LLD   objects: $B"

OBJS=$(find "$B" -name '*.o' | sort)
PD="$B/platform/defaults/PLATFORM_DEFAULT.a"
LIBS=$(find build-macho/build -name '*.a' | grep -v 'PLATFORM_DEFAULT' | sort)

"$LLD" -arch armv7 \
  -platform_version ios 9.0.0 9.0.0 \
  -static -e _start -seg1addr 0x34000000 \
  -o "$B/LLB.wsl.sys" \
  $OBJS $PD $LIBS > /tmp/pass5.out 2> /tmp/pass5.log
rc=$?
echo "EXIT=$rc"
if [ $rc -eq 0 ]; then
  file "$B/LLB.wsl.sys"; ls -l "$B/LLB.wsl.sys"
  python3 - "$B/LLB.wsl.sys" <<'PY'
import struct, sys
d = open(sys.argv[1], 'rb').read()
m = struct.unpack('<I', d[:4])[0]
print('magic 0x%08x %s, %d bytes' % (m, 'MH_MAGIC' if m == 0xfeedface else '?', len(d)))
PY
  llvm-nm-14 "$B/LLB.wsl.sys" 2>/dev/null | grep -E '^[0-9a-f]+ T _?(start|_main|main_llb)' | head -5
else
  echo "--- errors ---"
  grep -iE 'error|undefined' /tmp/pass5.log | head -12
  tail -4 /tmp/pass5.log
fi
