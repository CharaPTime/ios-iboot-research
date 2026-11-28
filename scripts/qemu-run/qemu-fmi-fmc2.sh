#!/bin/bash
# 修正：0x40048 已存在（R_FMC_NAND_STATUS），直接改它来充当数据寄存器
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

# 去掉重复的新 case
old_dup = '''    case 0x40048: {           /* FMC 数据寄存器：读 ID 时逐字节返回 */
        uint8_t v = 0;
        if (s->id_pos < 8) {
            v = s->id[s->id_pos++];
        }
        return v;
    }
'''
assert old_dup in s
s = s.replace(old_dup, '', 1)

# 改已有的 NAND_STATUS 分支：读 ID 时逐字节返回
old = '''    case R_FMC_NAND_STATUS:
        return 0x00000040u;           /* ready busy 位 */'''
new = '''    case R_FMC_NAND_STATUS: {
        /* FreeiBoot 里 0x448 是数据寄存器：读 ID 时逐字节返回 */
        uint32_t v;
        if (s->last_cmd == 0x90 && s->id_pos < 8) {
            v = s->id[s->id_pos++];
        } else {
            v = 0x00000040u;          /* ready busy 位 */
        }
        return v;
    }'''
assert old in s, 'nand_status anchor'
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('FMI: 0x40048 serves ID bytes after 0x90')
PY
cd build
make -j"$(nproc)" > /tmp/qb72.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb72.log; exit 1; }
echo build OK
