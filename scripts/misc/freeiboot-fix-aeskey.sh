#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
p = 'plat-a4/includes/h2fmi.h'
s = open(p).read()
old = "void h2fmi_set_key(uint32_t enable, void* key, uint32_t length, uint32_t sha, uint32_t offset);"
new = "void h2fmi_set_key(uint32_t enable, void* key, AESKeyLen length, uint32_t sha, uint32_t offset);"
assert old in s, 'decl anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('h2fmi.h: AESKeyLen fixed')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error [0-9]|scons: \*\*\*' | head -12
echo "---- 产物 ----"
ls -l *.bin *.img3 2>/dev/null || echo "(还没有产物)"
