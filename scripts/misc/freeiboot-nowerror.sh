#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
p = 'scons/ARMEnvironment.SConscript'
s = open(p).read()
if '-Wno-error' not in s:
    s = s.replace("env.Append(CPPFLAGS = plat_flags+['-nostdlib'])",
                  "env.Append(CPPFLAGS = plat_flags+['-nostdlib', '-Wno-error', '-fcommon'])", 1)
    open(p, 'w').write(s)
    print('disabled -Werror, added -fcommon')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error|scons: \*\*\*' | head -15
echo "---- 结果文件 ----"
ls -l *.bin 2>/dev/null || echo "(还没有产物)"
