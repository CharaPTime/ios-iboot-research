#!/bin/bash
# 按 H2fmi_8940regs.h 的位定义实现"完成"语义：
#   FMC_STATUS  : CMD1/2/3DONE | ADDRESSDONE | TRANSDONE
#   FMI_INT_PEND: LAST_FMC_DONE（CONTROL 写 START 后置位，写 1 清除）
#   FMI_STATUS  : 0（空闲）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

# 1) 加 int_pend 字段
old = '''    uint8_t  page[2112];       /* 当前页（2048 数据 + 64 spare） */
    uint32_t page_valid;
    uint32_t last_cmd;'''
new = '''    uint8_t  page[2112];       /* 当前页（2048 数据 + 64 spare） */
    uint32_t page_valid;
    uint32_t last_cmd;
    uint32_t int_pend;         /* FMI_INT_PEND 的挂起位 */'''
assert old in s
s = s.replace(old, new, 1)

# 2) 读：状态与挂起
old_r = '''    case R_FMI_INT_PEND:
        return 0;                     /* 中断已清，无挂起 */'''
new_r = '''    case R_FMI_INT_PEND:
        return s->int_pend;'''
assert old_r in s
s = s.replace(old_r, new_r, 1)

old_s = '''    case R_FMI_STATUS:
        return 0x00000001u;           /* ready / idle */'''
new_s = '''    case R_FMI_STATUS:
        return 0;                     /* 空闲：BUS/DMA/ECC/FMC 都不 active */'''
assert old_s in s
s = s.replace(old_s, new_s, 1)

old_st = '''    case R_FMC_STATUS:
        return 0x00000001u;           /* 命令完成 */'''
new_st = '''    case R_FMC_STATUS:
        /* CMD1DONE|CMD2DONE|CMD3DONE|ADDRESSDONE|TRANSDONE */
        return (0x1u << 0) | (0x1u << 1) | (0x1u << 2) | (0x1u << 3) | (0x1u << 4);'''
assert old_st in s
s = s.replace(old_st, new_st, 1)

# 3) 写：CONTROL 的 START 位 -> 置 LAST_FMC_DONE；INT_PEND 写 1 清除
old_w = '''    switch (off) {
    case R_FMC_CMD:'''
new_w = '''    switch (off) {
    case R_FMI_CONTROL:
        s->regs[off >> 2] = val;
        if (val & 0x1u) {              /* START_BIT */
            s->int_pend |= (0x1u << 1); /* LAST_FMC_DONE */
        }
        return;
    case R_FMI_INT_PEND:
        s->int_pend &= ~val;            /* 写 1 清除 */
        return;
    case R_FMC_CMD:'''
assert old_w in s
s = s.replace(old_w, new_w, 1)
open(p, 'w').write(s)
print('FMI: done/status semantics added')
PY
cd build
make -j"$(nproc)" > /tmp/qb64.log 2>&1 || { echo build FAILED; grep -m8 -E 'error:' /tmp/qb64.log; exit 1; }
echo build OK
