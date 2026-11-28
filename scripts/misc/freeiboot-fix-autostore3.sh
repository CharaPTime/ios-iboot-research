#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
# 去掉 plat-a4/h2fmi.c 里刚加的 static inline 定义（改用 util.c 的全局版）
p = 'plat-a4/h2fmi.c'
s = open(p).read()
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
if defn in s:
    s = s.replace(defn, '', 1)
    open(p, 'w').write(s)
    print('removed static inline from plat-a4')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error [0-9]|scons: \*\*\*|undefined reference' | head -12
echo "---- 产物 ----"
ls -l *.bin *.img3 2>/dev/null || echo "(还没有产物)"
