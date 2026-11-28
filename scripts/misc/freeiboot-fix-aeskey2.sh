#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
# 头文件与定义统一成 uint32_t
p = 'plat-a4/includes/h2fmi.h'
s = open(p).read()
s = s.replace("void h2fmi_set_key(uint32_t enable, void* key, AESKeyLen length, uint32_t sha, uint32_t offset);",
              "void h2fmi_set_key(uint32_t enable, void* key, uint32_t length, uint32_t sha, uint32_t offset);")
open(p, 'w').write(s)

p2 = 'plat-a4/h2fmi.c'
s2 = open(p2).read()
old = "void h2fmi_set_key(uint32_t enable, void* key, AESKeyLen keyLen, uint32_t sha, uint32_t offset) {"
new = "void h2fmi_set_key(uint32_t enable, void* key, uint32_t keyLen, uint32_t sha, uint32_t offset) {"
assert old in s2, 'def anchor'
s2 = s2.replace(old, new, 1)
open(p2, 'w').write(s2)
print('unified to uint32_t')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error [0-9]|scons: \*\*\*' | head -12
echo "---- 产物 ----"
ls -l *.bin *.img3 2>/dev/null || echo "(还没有产物)"
