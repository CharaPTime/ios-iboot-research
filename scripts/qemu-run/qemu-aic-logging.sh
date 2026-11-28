#!/bin/bash
# 恢复 AIC 的访问日志（重写时丢掉了，导致 MMIO 行数从 12k 掉到 531，误判为行为回退）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if 'a5-aic: read' in s:
    print('already logs'); raise SystemExit

# 读日志：在 aic_read 的默认返回处加
old = '''    if (off >= AIC_EIR_INT_RO && off < AIC_EIR_INT_RO + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_INT_RO) / 4;
        return s->pending[n] & ~s->mask[n];
    }
    return s->regs[off >> 2];'''
new = '''    if (off >= AIC_EIR_INT_RO && off < AIC_EIR_INT_RO + 4 * AIC_NUM_WORDS) {
        int n = (off - AIC_EIR_INT_RO) / 4;
        return s->pending[n] & ~s->mask[n];
    }
    if (off >= 0x1000) {   /* 高频的 TIME 读不记，其余记 */
        qemu_log_mask(LOG_UNIMP, "a5-aic: read  0x%04" HWADDR_PRIx "\\n", off);
    }
    return s->regs[off >> 2];'''
assert old in s
s = s.replace(old, new, 1)

# 写日志
old_w = '''    s->regs[off >> 2] = v;
}

static const MemoryRegionOps aic_ops'''
new_w = '''    qemu_log_mask(LOG_UNIMP, "a5-aic: write 0x%04" HWADDR_PRIx " = 0x%08x\\n",
                  off, v);
    s->regs[off >> 2] = v;
}

static const MemoryRegionOps aic_ops'''
assert old_w in s
s = s.replace(old_w, new_w, 1)
open(p, 'w').write(s)
print('AIC logging restored')
PY
cd build
make -j"$(nproc)" > /tmp/qb48.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb48.log; exit 1; }
echo "build OK"
