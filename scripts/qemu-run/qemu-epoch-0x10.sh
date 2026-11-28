#!/bin/bash
# epoch 实测是 0x10（不是 0x11），把 SCRATCH0 的预置值改成 0x10000000 后再跑
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
s = s.replace('[0] = 0x11000000u', '[0] = 0x10000000u')
open(p, 'w').write(s)
print('seed -> 0x10000000')
PY
grep -n 'A5_SECURITY_EPOCH\|a5_pmgr_scratch\[8\]' hw/arm/apple_a5.c | head -3
cd build
make -j"$(nproc)" > /tmp/qb14.log 2>&1 || { echo build FAILED; grep -m5 -E 'error:' /tmp/qb14.log; exit 1; }
echo "build OK"

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/qemu-a5/iBoot_patched.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/epoch-serial.txt" \
  -d unimp -D "$ART/epoch-mmio.log" 2> "$ART/epoch-err.txt"
echo "exit=$?"
echo "MMIO 行数: $(wc -l < "$ART/epoch-mmio.log" 2>/dev/null)"
echo "串口字节: $(stat -c%s "$ART/epoch-serial.txt" 2>/dev/null)"
echo "== 访问统计（前 15）=="
grep 'a5-unimp' "$ART/epoch-mmio.log" | sed -E 's/.*(read|write) ([0-9a-f]+).*/\1 \2/' | sort | uniq -c | sort -rn | head -15
echo "== 尾部 =="
tail -6 "$ART/epoch-mmio.log"
