#!/bin/bash
# 对照实验：临时关掉 AIC 定时器（不产生 IRQ），看 I2C 状态机是否让 iBoot 推进得更远
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if 'A5_NO_TICK' not in s:
    s = s.replace('static void aic_tmr_arm(AppleA5AICState *s)\n{',
                  'static void aic_tmr_arm(AppleA5AICState *s)\n{\n    /* A5_NO_TICK: 对照实验用，临时禁用节拍 */\n    if (1) { timer_del(s->tmr); return; }', 1)
    open(p, 'w').write(s)
    print('tick disabled')
PY
cd build
make -j"$(nproc)" > /tmp/qb22.log 2>&1 || { echo build FAILED; grep -m5 -E 'error:' /tmp/qb22.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/notick-serial.txt" \
  -d unimp,in_asm -D "$ART/notick.log" 2> "$ART/notick-err.txt" || true
echo "串口: $(stat -c%s "$ART/notick-serial.txt" 2>/dev/null) bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/notick.log" 2>/dev/null)"
echo "== 最后 8 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/notick.log" | tail -8
