#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
p = 'scons/ARMEnvironment.SConscript'
s = open(p).read()
old = "plat_flags = ['-mlittle-endian', '-mfpu=vfp', '-mthumb', '-mthumb-interwork', '-fPIC']"
new = "plat_flags = ['-mcpu=cortex-a8', '-mlittle-endian', '-mfpu=vfp', '-mthumb', '-mthumb-interwork', '-fPIC']"
assert old in s, 'flags anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('added -mcpu=cortex-a8')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | tail -20
