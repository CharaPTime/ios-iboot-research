#!/bin/bash
# 关键推断：C 代码编译成 Thumb，但 asmhelpers/entry 是 ARM，
# 混用时调用点没有正确切换状态 → ARM 代码被当 Thumb 执行（就是那个"乱码指令"）。
# 修法：全部用 ARM 编译（去掉 -mthumb）。
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
p = 'scons/ARMEnvironment.SConscript'
s = open(p).read()
old = "plat_flags = ['-mcpu=cortex-a8', '-mlittle-endian', '-mfpu=vfp', '-mthumb', '-mthumb-interwork', '-fPIC']"
new = "plat_flags = ['-mcpu=cortex-a8', '-mlittle-endian', '-mfpu=vfp', '-marm', '-fPIC']"
assert old in s, 'flags anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('switched to ARM-only build')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error [0-9]|scons: \*\*\*|undefined reference' | head -10
ls -l ipad_1g_openiboot.bin 2>/dev/null || echo "(无产物)"
