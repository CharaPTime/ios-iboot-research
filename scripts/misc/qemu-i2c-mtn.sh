#!/bin/bash
# gdb 显示：轮询的指针不是 NULL，而是 0x33200014（I2C 的 SMSTA）；
# 它在等 bit21（0x200000）。让 I2C 在事务完成后同时置 xen|mtn，再看能不能过。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_iic.c'
s = open(p).read()
if 'SMSTA_MTN;' in s and 'STOP) {' in s:
    s = s.replace('''        if (val & MTXFIFO_STOP) {
            s->smsta = SMSTA_XEN;       /* 事务"完成"：xen 置位、无 NAK */''',
'''        if (val & MTXFIFO_STOP) {
            /* 事务"完成"：xen + mtn（bit21）。iBoot 在 0x9ff0929c 等这一位。 */
            s->smsta = SMSTA_XEN | SMSTA_MTN;''', 1)
    open(p, 'w').write(s)
    print('patched: SMSTA = xen | mtn on STOP')
PY
cd build
make -j"$(nproc)" > /tmp/qb20.log 2>&1 || { echo "build FAILED"; grep -m6 -E 'error:' /tmp/qb20.log; exit 1; }
echo "build OK"

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/mtn-serial.txt" \
  -d unimp,in_asm -D "$ART/mtn.log" 2> "$ART/mtn-err.txt" || true
echo "串口: $(stat -c%s "$ART/mtn-serial.txt" 2>/dev/null) bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/mtn.log" 2>/dev/null)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/mtn.log" | tail -8
