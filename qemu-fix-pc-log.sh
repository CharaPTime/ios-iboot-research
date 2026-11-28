#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
s = s.replace("if ((0x3F100000ull + off) == 0x3F103020ull && current_cpu) {",
              "if (off == 0x3F103020ull && current_cpu) {")
open(p, 'w').write(s)
print('fixed address comparison (off is absolute)')
PY
cd build
make -j"$(nproc)" > /tmp/qb87.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb87.log; exit 1; }
echo build OK
