#!/bin/bash
# 修设备模型缺的 include（qapi/error.h 提供 error_fatal / error_abort），然后继续编译
set -e
cd "$HOME/qemu-8.2.0"
for f in hw/arm/apple_a5.c hw/char/apple_a5_uart.c hw/intc/apple_a5_aic.c; do
  if ! grep -q 'qapi/error.h' "$f"; then
    python3 - "$f" <<'PY'
import sys
p = sys.argv[1]
s = open(p).read()
anchor = '#include "qemu/osdep.h"'
if anchor in s:
    s = s.replace(anchor, anchor + '\n#include "qapi/error.h"', 1)
else:
    s = '#include "qapi/error.h"\n' + s
open(p, 'w').write(s)
print('patched', p)
PY
  fi
done
cd build
make -j"$(nproc)" > /tmp/qb5.log 2>&1 || {
  echo "build FAILED"; grep -m10 -E 'error:|Error [0-9]|fatal' /tmp/qb5.log; exit 1; }
echo "build OK"
ls -l qemu-system-arm
./qemu-system-arm -M help | grep -i ipad || true
