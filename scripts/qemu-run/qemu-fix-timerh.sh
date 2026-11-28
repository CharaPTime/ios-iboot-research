#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if 'qemu/timer.h' not in s:
    s = s.replace('#include "qemu/log.h"', '#include "qemu/log.h"\n#include "qemu/timer.h"', 1)
    open(p, 'w').write(s)
    print('added qemu/timer.h')
PY
cd build
make -j"$(nproc)" > /tmp/qb10.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb10.log; exit 1; }
echo "build OK"
