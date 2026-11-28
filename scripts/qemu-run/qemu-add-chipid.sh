#!/bin/bash
# 按源码 platform/s5l8940x/chipid 补齐 0x3F500000 的 chipid 寄存器，
# 让 iBoot 的 fuse / chip revision 检查通过（否则会进 0x9ff17c86 的 b . 死循环）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'A5_CHIPID' not in s:
    s = s.replace('''#define A5_BOOTROM_SIZE 0x40000''', '''#define A5_BOOTROM_SIZE 0x40000
#define A5_CHIPID_BASE  0x3F500000ULL

/* 源码 platform/s5l8940x/include/platform/soc/chipid.h：
 *   +0x00 CFG_FUSE0  bit0 production, bit1 secure, bit2-3 security domain,
 *                    bit4-5 board id, bit7 ecid-valid, bit9-15 min epoch
 *   +0x10 ECIDLO     +0x14 ECIDHI（chip revision 在 ECIDHI 的 bit10-15）
 * 这里给一台"生产模式、安全启动已开、Darwin 域、A5 rev 0x21"的机器。 */
#define A5_FUSE0_VALUE  0x00000007u          /* prod=1 secure=1 domain=1(Darwin) */
#define A5_ECIDLO_VALUE 0x12345678u
#define A5_ECIDHI_VALUE (((2u) << 13) | ((1u) << 10))   /* revision = 0x21 */''', 1)
    s = s.replace('''    uint64_t v = 0;
    qemu_log_mask''', '''    uint64_t v = 0;
    if (off >= A5_CHIPID_BASE && off < A5_CHIPID_BASE + 0x1000) {
        hwaddr r = off - A5_CHIPID_BASE;
        switch (r) {
        case 0x00: v = A5_FUSE0_VALUE; break;
        case 0x10: v = A5_ECIDLO_VALUE; break;
        case 0x14: v = A5_ECIDHI_VALUE; break;
        default:   v = 0; break;
        }
    }
    qemu_log_mask''', 1)
    open(p, 'w').write(s)
    print('patched chipid')
PY
cd build
make -j"$(nproc)" > /tmp/qb11.log 2>&1 || { echo "build FAILED"; grep -m6 -E 'error:|Error [0-9]' /tmp/qb11.log; exit 1; }
echo "build OK"
