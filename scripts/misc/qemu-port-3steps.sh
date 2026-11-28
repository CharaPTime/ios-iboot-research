#!/bin/bash
# 三步平移：
#  1) SCRATCH13 按 SoC 给内存大小（a6x = 1 GiB）
#  2) FMI：INT_PEND 读回 0、STATUS 报 ready
#  3) AIC：EIR 恢复真实语义，但复位时全部掩码、IEN=0（等 iBoot 自己打开）
set -e
cd "$HOME/qemu-8.2.0"

python3 - <<'PY'
# ---- 1) 内存大小按 SoC ----
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'a6x_mem_seeded' not in s:
    anchor = '''    memory_region_init_ram(ram, NULL, "a5.ram.0", machine->ram_size, &error_fatal);'''
    assert anchor in s
    add = '''    /* a6x: iPad 4 是 1 GiB；SCRATCH13 低 16 位是容量(MB) */
    a5_pmgr_scratch[13] = (1u << 28) | (g_soc_a6x ? 1024u : 512u);
    /* a6x_mem_seeded */
'''
    s = s.replace(anchor, add + anchor, 1)
    open(p, 'w').write(s)
    print('1) SCRATCH13 soc-dependent')

# ---- 2) FMI：INT_PEND 读 0、STATUS ready ----
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()
if 'case R_FMI_INT_PEND' not in s:
    anchor = '''    case R_FMI_STATUS:
        return 0x00000001u;           /* ready / idle */'''
    assert anchor in s
    add2 = '''    case R_FMI_INT_PEND:
        return 0;                     /* 中断已清，无挂起 */
    case R_FMI_STATUS:
        return 0x00000001u;           /* ready / idle */'''
    s = s.replace(anchor, add2, 1)
    open(p, 'w').write(s)
    print('2) FMI INT_PEND reads 0')

# ---- 3) AIC：EIR 真实语义 + 复位全掩码 ----
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if 'EIR writes are now record-only' in s:
    old = '''    /* EIR 掩码/软件置起：只记录（真机语义尚未完全对齐），不产生中断 */
    if (off >= AIC_EIR_SW_SET && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        s->regs[off >> 2] = v;
        return;
    }'''
    new = '''    if (off >= AIC_EIR_SW_SET && off < AIC_EIR_SW_SET + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_SW_SET) / 4;
        s->pending[n] |= v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_SW_CLR && off < AIC_EIR_SW_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_SW_CLR) / 4;
        s->pending[n] &= ~v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_MASK_SET && off < AIC_EIR_MASK_SET + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_SET) / 4;
        s->mask[n] |= v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    }
    if (off >= AIC_EIR_MASK_CLR && off < AIC_EIR_MASK_CLR + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_MASK_CLR) / 4;
        s->mask[n] &= ~v;
        s->regs[off >> 2] = v;
        aic_update(s);
        return;
    }'''
    assert old in s
    s = s.replace(old, new, 1)

    old_i = '''    s->glb_cfg = AIC_GLBCFG_IEN;'''
    new_i = '''    for (int i = 0; i < AIC_NUM_WORDS; i++) {
        s->mask[i] = 0xffffffffu;   /* 复位：外部源全掩码 */
    }
    s->glb_cfg = 0;                 /* 复位：全局中断关闭，等 iBoot 打开 */'''
    assert old_i in s
    s = s.replace(old_i, new_i, 1)
    open(p, 'w').write(s)
    print('3) AIC EIR real + masked reset')
PY

cd build
make -j"$(nproc)" > /tmp/qb49.log 2>&1 || { echo "build FAILED"; grep -m8 -E 'error:' /tmp/qb49.log; exit 1; }
echo "build OK"
