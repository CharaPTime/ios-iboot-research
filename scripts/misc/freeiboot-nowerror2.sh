#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
p = 'SConstruct'
s = open(p).read()
old = "env.Append(CPPFLAGS = ['-Wall', '-Werror', '-O2', '-Ttext=0x0'])"
new = "env.Append(CPPFLAGS = ['-Wall', '-Wno-error', '-O2', '-Ttext=0x0', '-fcommon'])"
assert old in s, 'cppflags anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('SConstruct: -Werror removed')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error [0-9]|scons: \*\*\*' | head -12
echo "---- 产物 ----"
ls -l *.bin *.img3 2>/dev/null || echo "(还没有产物)"
