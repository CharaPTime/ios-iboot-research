#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
p = 'SConstruct'
s = open(p).read()
old = "henv = Environment()"
new = "henv = Environment(LINKFLAGS=['-no-pie'], CFLAGS=['-fno-pie'])"
assert old in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('henv: -no-pie')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | tail -8
echo "---- 产物 ----"
ls -l *.bin *.img3 2>/dev/null || echo "(无 bin)"
