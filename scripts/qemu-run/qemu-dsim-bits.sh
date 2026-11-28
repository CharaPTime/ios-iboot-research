#!/bin/bash
# 两个轮询条件的交集：某些位必须为 0，bit20(0x100000) 必须为 1
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old = '''    return 0;   /* 全清：让 "等某位清零" 的轮询立刻通过 */'''
new = '''    /* bit20 置位（表示"就绪"），其余清零（让"等清零"的轮询也能过） */
    return 0x00100000u;'''
assert old in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('DSIM read -> 0x00100000')
PY
cd build
make -j"$(nproc)" > /tmp/qb56.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb56.log; exit 1; }
echo build OK

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/dsim3-serial.txt" \
  -d unimp,in_asm -D "$ART/dsim3.log" 2> "$ART/dsim3-err.txt" || true

echo "串口: $(stat -c%s "$ART/dsim3-serial.txt") bytes"; head -c 100 "$ART/dsim3-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/dsim3.log")  DSIM: $(grep -c 'a5-dsim' "$ART/dsim3.log")"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/dsim3.log" | tail -10
