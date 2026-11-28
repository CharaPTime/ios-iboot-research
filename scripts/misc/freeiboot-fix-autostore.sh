#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
# 1) 在 plat-a4/h2fmi.c 里补 auto_store 定义（放在第一个使用之前：文件开头附近）
p = 'plat-a4/h2fmi.c'
s = open(p).read()
if 'static inline void auto_store' not in s:
    anchor = 'void h2fmi_set_key('
    assert anchor in s
    defn = '''static inline void auto_store(void *_ptr, size_t _sz, uint32_t _val)
{
	switch(_sz)
	{
	case 0: return;
	case 1: *((uint8_t*)_ptr) = _val; return;
	case 2: *((uint16_t*)_ptr) = _val; return;
	case 4: *((uint32_t*)_ptr) = _val; return;
	}
}

'''
    s = s.replace(anchor, defn + anchor, 1)
    open(p, 'w').write(s)
    print('added auto_store to plat-a4/h2fmi.c')

# 2) util.h 的 inline 声明去掉，避免冲突
p2 = 'includes/util.h'
s2 = open(p2).read()
s2 = s2.replace('inline void auto_store(void *_ptr, size_t _sz, uint32_t _val);\n', '')
open(p2, 'w').write(s2)
print('removed util.h declaration')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error [0-9]|scons: \*\*\*|undefined reference' | head -12
echo "---- 产物 ----"
ls -l *.bin *.img3 2>/dev/null || echo "(还没有产物)"
