#!/bin/bash
# platform_irq 期望的定时器向量是 0x70001（kAIC_INT_PVT_TMR），我们回的是 0x70000
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if '#define AIC_INT_TMR    0x70000u' in s:
    s = s.replace('#define AIC_INT_TMR    0x70000u',
                  '/* iBoot 的 platform_irq 只认 0x70001（per-CPU virtual timer）和 0x70004（SW timer） */\n#define AIC_INT_TMR    0x70001u')
    open(p, 'w').write(s)
    print('IACK vector -> 0x70001')
PY
cd build
make -j"$(nproc)" > /tmp/qb24.log 2>&1 || { echo build FAILED; grep -m5 -E 'error:' /tmp/qb24.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/vec-serial.txt" \
  -d unimp,in_asm -D "$ART/vec.log" 2> "$ART/vec-err.txt" || true
echo "串口: $(stat -c%s "$ART/vec-serial.txt" 2>/dev/null) bytes"; head -c 200 "$ART/vec-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/vec.log" 2>/dev/null)"
echo "timer expired: $(grep -c 'timer expired' "$ART/vec.log")  IACK: $(grep -c 'IACK ->' "$ART/vec.log")"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/vec.log" | tail -10
