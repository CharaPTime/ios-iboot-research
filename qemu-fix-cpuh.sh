#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
echo "== cpu.h includes =="
grep -n 'cpu\.h' hw/arm/apple_a5.c hw/char/apple_a5_uart.c hw/intc/apple_a5_aic.c || true
python3 - <<'PY'
import re
for p in ['hw/char/apple_a5_uart.c', 'hw/intc/apple_a5_aic.c']:
    s = open(p).read()
    s2 = re.sub(r'#include [<"](target/arm/)?cpu\.h[>"]\n', '', s)
    if s2 != s:
        open(p, 'w').write(s2)
        print('removed cpu.h from', p)
PY
cd build
make -j"$(nproc)" > /tmp/qb6.log 2>&1 || {
  echo "build FAILED"; grep -m10 -E 'error:|Error [0-9]|fatal' /tmp/qb6.log; exit 1; }
echo "build OK"
ls -l qemu-system-arm
./qemu-system-arm -M help 2>/dev/null | grep -i ipad || echo "(machine not listed!)"
