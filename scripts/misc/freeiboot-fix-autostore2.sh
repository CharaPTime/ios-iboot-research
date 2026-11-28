#!/bin/bash
set -e
cd "$HOME/FreeiBoot-master"
python3 - <<'PY'
# 1) util.h 恢复普通声明
p2 = 'includes/util.h'
s2 = open(p2).read()
if 'void auto_store(' not in s2:
    s2 = s2.replace('uint32_t next_power_of_two(uint32_t n);',
                    'uint32_t next_power_of_two(uint32_t n);\nvoid auto_store(void *_ptr, size_t _sz, uint32_t _val);')
    open(p2, 'w').write(s2)
    print('util.h: declaration restored')

# 2) util.c 加全局定义
p3 = 'util.c'
s3 = open(p3).read()
if 'void auto_store(' not in s3:
    s3 += '''
void auto_store(void *_ptr, size_t _sz, uint32_t _val)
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
    open(p3, 'w').write(s3)
    print('util.c: definition added')
PY
export PATH="$HOME/.local/bin:$PATH" CROSS=arm-none-eabi-
scons -Q ipad_1g_openiboot.bin 2>&1 | grep -E 'error:|Error [0-9]|scons: \*\*\*|undefined reference' | head -12
echo "---- 产物 ----"
ls -l *.bin *.img3 2>/dev/null || echo "(还没有产物)"
