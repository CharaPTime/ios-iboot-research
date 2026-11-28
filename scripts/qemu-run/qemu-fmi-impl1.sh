#!/bin/bash
# 给 h2fmi 加最小功能：NAND ID、页数据缓冲、状态就绪
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

# 1) 状态结构体加字段
old_struct = '''    uint32_t regs[FMI_WORDS];
    uint32_t cmd_count;
    uint32_t version;          /* 3 = A5, 5 = A6X */'''
new_struct = '''    uint32_t regs[FMI_WORDS];
    uint32_t cmd_count;
    uint32_t version;          /* 3 = A5, 5 = A6X */
    uint8_t  page[2112];       /* 当前页（2048 数据 + 64 spare） */
    uint32_t page_valid;
    uint32_t last_cmd;'''
assert old_struct in s, 'struct anchor'
s = s.replace(old_struct, new_struct, 1)

# 2) 读：数据缓冲区返回页内容
old_read = '''    if (off >= R_FMI_BUF0) {
        return 0;                     /* 数据缓冲区先返回 0 */
    }'''
new_read = '''    if (off >= R_FMI_BUF0) {
        hwaddr p = off - R_FMI_BUF0;
        uint32_t v = 0;
        if (p + 4 <= sizeof(s->page)) {
            memcpy(&v, &s->page[p], 4);
        }
        return v;
    }'''
assert old_read in s, 'read anchor'
s = s.replace(old_read, new_read, 1)

# 3) 写：命令处理
old_cmd = '''    case R_FMC_CMD:
        s->cmd_count++;
        qemu_log_mask(LOG_UNIMP, "a5-fmi: CMD 0x%02x (addr0=0x%08x datanum=0x%08x)\\n",
                      val & 0xff, s->regs[R_FMC_ADDR0 >> 2],
                      s->regs[R_FMC_DATANUM >> 2]);
        s->regs[off >> 2] = val;
        s->regs[R_FMC_STATUS >> 2] = 1;   /* 立刻完成 */
        return;'''
new_cmd = '''    case R_FMC_CMD:
        s->cmd_count++;
        s->last_cmd = val & 0xff;
        qemu_log_mask(LOG_UNIMP, "a5-fmi: CMD 0x%02x (addr0=0x%08x datanum=0x%08x)\\n",
                      val & 0xff, s->regs[R_FMC_ADDR0 >> 2],
                      s->regs[R_FMC_DATANUM >> 2]);
        s->regs[off >> 2] = val;

        switch (val & 0xff) {
        case 0x90: {   /* READ ID：填典型 Samsung ID */
            static const uint8_t id[8] = { 0xec, 0xd7, 0x94, 0x7a, 0x64, 0x00, 0x00, 0x00 };
            memset(s->page, 0, sizeof(s->page));
            memcpy(s->page, id, sizeof(id));
            break;
        }
        case 0x00:     /* READ：地址随后写入 */
        case 0x30: {   /* READ START：按页号从假 NAND 取数据 */
            uint32_t page = s->regs[R_FMC_ADDR0 >> 2];
            uint64_t src = 0x81000000ull + (uint64_t)page * 2112ull;
            address_space_read(&address_space_memory, src, MEMTXATTRS_UNSPECIFIED,
                               s->page, 2112);
            break;
        }
        default:
            break;
        }
        s->page_valid = 1;
        s->regs[R_FMC_STATUS >> 2] = 1;   /* 立刻完成 */
        return;'''
assert old_cmd in s, 'cmd anchor'
s = s.replace(old_cmd, new_cmd, 1)

# 4) 需要的头文件
if '#include "exec/address-spaces.h"' not in s:
    s = s.replace('#include "hw/sysbus.h"',
                  '#include "hw/sysbus.h"\n#include "exec/address-spaces.h"', 1)
open(p, 'w').write(s)
print('FMI: ID + page buffer + ready status added')
PY
cd build
make -j"$(nproc)" > /tmp/qb62.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb62.log; exit 1; }
echo build OK
