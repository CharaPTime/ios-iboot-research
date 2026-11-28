#!/bin/bash
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a4.c'
s = open(p).read()
s = s.replace('''        cpu->env.cpsr = CPSR_M_SVC | CPSR_I | CPSR_F;
''', '')
open(p, 'w').write(s)
print('removed cpsr line')
PY
cd build
make -j"$(nproc)" > /tmp/qb75.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb75.log; exit 1; }
echo build OK
