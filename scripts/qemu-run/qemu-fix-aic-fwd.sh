#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if 'static void aic_update(AppleA5AICState *s);' not in s:
    s = s.replace('static void aic_tmr_expire(void *opaque)',
                  'static void aic_update(AppleA5AICState *s);\n\nstatic void aic_tmr_expire(void *opaque)', 1)
    open(p, 'w').write(s)
    print('added forward declaration')
PY
cd build
make -j"$(nproc)" > /tmp/qb19.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qb19.log; exit 1; }
echo "build OK"
