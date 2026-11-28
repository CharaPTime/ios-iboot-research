#!/bin/bash
# 按 FreeiBoot 的 h2fmi 协议实现 FMC 块（Apple A5: FMC = 0x40000）：
#   FMC_ON(0x00) FMC_CMD(0x14) FMC_CTRL(0x10) FMC_STATUS(0x44) FMC_DATA(0x48)
#   0xFF=复位, 0x90=读ID
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

# 1) 状态结构加 ID 缓冲与命令参数
old = '''    uint32_t last_cmd;
    uint32_t int_pend;         /* FMI_INT_PEND 的挂起位 */'''
new = '''    uint32_t last_cmd;
    uint32_t int_pend;         /* FMI_INT_PEND 的挂起位 */
    uint8_t  id[8];
    int      id_pos;
    uint32_t data_pos;'''
assert old in s
s = s.replace(old, new, 1)

# 2) CMD 写：0xFF 复位、0x90 读 ID
old_cmd = '''        switch (val & 0xff) {
        case 0x90: {   /* READ ID：填典型 Samsung ID */
            static const uint8_t id[8] = { 0xec, 0xd7, 0x94, 0x7a, 0x64, 0x00, 0x00, 0x00 };
            memset(s->page, 0, sizeof(s->page));
            memcpy(s->page, id, sizeof(id));
            break;
        }'''
new_cmd = '''        switch (val & 0xff) {
        case 0xff: {   /* NAND 复位 */
            s->id_pos = 0;
            s->data_pos = 0;
            break;
        }
        case 0x90: {   /* READ ID：填典型 Samsung ID */
            static const uint8_t id[8] = { 0xec, 0xd7, 0x94, 0x7a, 0x64, 0x00, 0x00, 0x00 };
            memcpy(s->id, id, sizeof(id));
            s->id_pos = 0;
            s->data_pos = 0;
            memset(s->page, 0, sizeof(s->page));
            memcpy(s->page, id, sizeof(id));
            break;
        }'''
assert old_cmd in s, 'cmd switch anchor'
s = s.replace(old_cmd, new_cmd, 1)

# 3) 读数据寄存器 FMC+0x48：返回 ID 字节
old_read_default = '''    default:
        return s->regs[off >> 2];
    }
}'''
new_read_default = '''    case 0x40048: {           /* FMC 数据寄存器：读 ID 时逐字节返回 */
        uint8_t v = 0;
        if (s->id_pos < 8) {
            v = s->id[s->id_pos++];
        }
        return v;
    }
    default:
        return s->regs[off >> 2];
    }
}'''
assert old_read_default in s, 'read default anchor'
s = s.replace(old_read_default, new_read_default, 1)
open(p, 'w').write(s)
print('FMI: FMC cmd 0xFF/0x90 + data register implemented')
PY
cd build
make -j"$(nproc)" > /tmp/qb71.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb71.log; exit 1; }
echo build OK
