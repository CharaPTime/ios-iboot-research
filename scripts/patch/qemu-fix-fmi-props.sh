#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()
if 'hw/qdev-properties.h' not in s:
    s = s.replace('#include "hw/sysbus.h"', '#include "hw/qdev-properties.h"\n#include "hw/sysbus.h"', 1)
    open(p, 'w').write(s)
    print('added qdev-properties.h')
PY
cd build
make -j"$(nproc)" > /tmp/qb38.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb38.log; exit 1; }
echo "build OK"
./qemu-system-arm -M help 2>/dev/null | grep -i ipad
