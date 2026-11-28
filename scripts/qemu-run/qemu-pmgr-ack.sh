#!/bin/bash
# 0x9ff17740 的循环在等 PMGR+0x1080 这类"时钟门控/power state"寄存器的 bit4-7 = 0xF（ack）。
# 让 PMGR 的 0x1000-0x1FFF 页读回 0x000000FF（ack 位已置），看能否过。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
if 'A5_PMGR_ACK' not in s:
    anchor = '''    } else if (off >= 0x3F100000ULL && off < 0x3F100000ULL + 0x40) {
        v = a5_pmgr_clock_read(off - 0x3F100000ULL);'''
    assert anchor in s, 'anchor missing'
    add = anchor + '''
    } else if (off >= 0x3F101000ULL && off < 0x3F102000ULL) {
        /* A5_PMGR_ACK: 时钟门控/电源状态寄存器，bit4-7 是 ack 字段 */
        v = 0x000000FFu;'''
    s = s.replace(anchor, add, 1)
    open(p, 'w').write(s)
    print('added PMGR ack page')
PY
grep -n "A5_PMGR_ACK" hw/arm/apple_a5.c
cd build
make -j"$(nproc)" > /tmp/qb30.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb30.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/ack-serial.txt" \
  -d unimp,in_asm -D "$ART/ack.log" 2> "$ART/ack-err.txt" || true
echo "串口: $(stat -c%s "$ART/ack-serial.txt" 2>/dev/null) bytes"; head -c 300 "$ART/ack-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/ack.log")"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/ack.log" | tail -8
