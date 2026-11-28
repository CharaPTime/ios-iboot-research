#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
p = 'scons/ARMEnvironment.SConscript'
s = open(p).read()
old = "env.Append(LINKFLAGS = plat_flags+['-nostdlib', '--nostdlib', '-Ttext=0x0'])"
new = "env.Append(LINKFLAGS = plat_flags+['-nostdlib', '-Ttext=0x0'])"
assert old in s, 'linkflags anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('removed --nostdlib')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error [0-9]|scons: \*\*\*|undefined reference' | head -15
echo "---- 产物 ----"
ls -l *.bin *.img3 2>/dev/null || echo "(还没有产物)"
