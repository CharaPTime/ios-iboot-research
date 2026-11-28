#!/bin/bash
# 给 FMI 模型加"sequencer 解释器"：解析 0xC0000 的命令 FIFO
#   COMMAND_FIFO = 0xC0000, OPERAND_FIFO = 0xC0014, COMMAND_COUNT = 0xC000C
#   操作码：0x08 COMMAND / 0x09 ENABLE_CE / 0x0C SEND_INTERRUPT /
#          0x0F LOAD_NEXT_WORD / 0x10 LOAD_FROM_FIFO / 0x12 POLL
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()

# 1) 状态字段
old = '''    uint8_t  id[8];
    int      id_pos;
    uint32_t data_pos;'''
new = '''    uint8_t  id[8];
    int      id_pos;
    uint32_t data_pos;
    /* sequencer */
    uint32_t cmd_fifo[64];
    int      cmd_head, cmd_tail;
    uint32_t op_fifo[64];
    int      op_head, op_tail;
    uint32_t seq_int_pend;
    uint32_t seq_int_en;'''
assert old in s, 'state anchor'
s = s.replace(old, new, 1)

# 2) 在写处理里加 CMD 块
old_w = '''    switch (off) {
    case R_FMI_CONTROL:'''
new_w = '''    /* ---- CMD 块（sequencer）0xC0000 ---- */
    if (off >= 0xC0000 && off < 0xC1000) {
        switch (off - 0xC0000) {
        case 0x00:   /* COMMAND_FIFO */
            if (s->cmd_head < 64) {
                s->cmd_fifo[s->cmd_head++] = (uint32_t)val;
            }
            return;
        case 0x14:   /* OPERAND_FIFO */
            if (s->op_head < 64) {
                s->op_fifo[s->op_head++] = (uint32_t)val;
            }
            return;
        case 0x24:   /* SEQ_INT_EN */
            s->seq_int_en = (uint32_t)val;
            return;
        case 0x20:   /* SEQ_INT_PEND：写 1 清除 */
            s->seq_int_pend &= ~(uint32_t)val;
            return;
        case 0x0C: {  /* COMMAND_COUNT：开始执行 */
            int ci = 0, oi = 0;
            while (ci < s->cmd_head && val > 0) {
                uint32_t w = s->cmd_fifo[ci++];
                uint32_t opcode = w >> 24;
                uint32_t operand = w & 0xFFFFFF;

                switch (opcode) {
                case 0x08:   /* COMMAND(nand_cmd) */
                    s->last_cmd = operand & 0xFF;
                    s->regs[0x40014 >> 2] = operand & 0xFF;
                    s->regs[0x40044 >> 2] |= (0x1u << 0) | (0x1u << 1) |
                                             (0x1u << 2) | (0x1u << 3);
                    break;
                case 0x10:   /* LOAD_FROM_FIFO(reg) */
                    if (oi < s->op_head) {
                        uint32_t v = s->op_fifo[oi++];
                        s->regs[(operand & 0xFFFFF) >> 2] = v;
                    }
                    break;
                case 0x0F:   /* LOAD_NEXT_WORD(reg) */
                    if (oi < s->op_head) {
                        uint32_t v = s->op_fifo[oi++];
                        s->regs[(operand & 0xFFFFF) >> 2] = v;
                    }
                    break;
                case 0x12:   /* POLL(reg)：随后两个操作数是 mask、value */
                    if (oi + 1 < s->op_head) {
                        oi += 2;      /* 我们的寄存器恒"就绪"，直接通过 */
                    }
                    break;
                case 0x09:   /* ENABLE_CE(mask) */
                    s->regs[0x4000C >> 2] = operand & 0xFF;
                    break;
                case 0x0C:   /* SEND_INTERRUPT(code) */
                    s->seq_int_pend |= 0x1u;   /* SEQUENCER_SIGNAL */
                    if (s->seq_int_en & 0x1u) {
                        qemu_irq_raise(s->irq);
                    }
                    break;
                default:     /* TIMED_WAIT / TX_PAGE / PAUSE / WAIT_* 先当瞬时完成 */
                    break;
                }
                val--;
            }
            s->cmd_head = s->cmd_tail;
            s->op_head = s->op_tail;

            /* 置位驱动的完成标志（等价于 ISR 跑过） */
            {
                uint32_t one = 1;
                int ce;
                for (ce = 0; ce < 4; ce++) {
                    uint64_t base = 0x9FF39E20ull + (uint64_t)ce * 0x54ull;
                    address_space_write(&address_space_memory, base + 0x4Cull,
                                        MEMTXATTRS_UNSPECIFIED, &one, 4);
                    address_space_write(&address_space_memory, base + 0x50ull,
                                        MEMTXATTRS_UNSPECIFIED, &one, 4);
                }
            }
            return;
        }
        default:
            return;
        }
    }

    switch (off) {
    case R_FMI_CONTROL:'''
assert old_w in s, 'write anchor'
s = s.replace(old_w, new_w, 1)

# 3) 读：CMD 块
old_r = '''static uint64_t fmi_read(void *opaque, hwaddr off, unsigned size)
{
    AppleA5FMIState *s = APPLE_A5_FMI(opaque);
    uint32_t v = fmi_read_reg(s, off);'''
new_r = '''static uint64_t fmi_read(void *opaque, hwaddr off, unsigned size)
{
    AppleA5FMIState *s = APPLE_A5_FMI(opaque);
    uint32_t v;

    if (off >= 0xC0000 && off < 0xC1000) {
        switch (off - 0xC0000) {
        case 0x04: return 0;                       /* COMMAND_FIFO_PTR */
        case 0x20: return s->seq_int_pend;         /* SEQ_INT_PEND */
        case 0x24: return s->seq_int_en;
        default:   return 0;
        }
    }

    v = fmi_read_reg(s, off);'''
assert old_r in s, 'read anchor'
s = s.replace(old_r, new_r, 1)
open(p, 'w').write(s)
print('FMI: sequencer interpreter added')
PY
cd build
make -j"$(nproc)" > /tmp/qb80.log 2>&1 || { echo build FAILED; grep -m10 -E 'error:' /tmp/qb80.log; exit 1; }
echo build OK
