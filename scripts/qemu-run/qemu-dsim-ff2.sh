#!/bin/bash
# 完成态把低 24 位全置起（0x00FFFFFF），覆盖已知的 bit20/0x10F/0x2F0/0x400000
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
s = s.replace('case 2:  v = 0x001003ffu; break;            /* 0x10F + 0x2F0 + bit20 全置 */',
              'case 2:  v = 0x00ffffffu; break;            /* 完成态：低 24 位全置 */')
s = s.replace('default: v = 0x001003ffu; break;', 'default: v = 0x00ffffffu; break;')
open(p, 'w').write(s)
print('DSIM complete -> 0x00FFFFFF')
PY
cd build
make -j"$(nproc)" > /tmp/qb59.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb59.log; exit 1; }
echo build OK

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fsm3-serial.txt" \
  -d unimp,in_asm -D "$ART/fsm3.log" 2> "$ART/fsm3-err.txt" || true

echo "串口: $(stat -c%s "$ART/fsm3-serial.txt") bytes"; head -c 100 "$ART/fsm3-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/fsm3.log")  DSIM: $(grep -c 'a5-dsim' "$ART/fsm3.log")"
echo "== 最后 12 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fsm3.log" | tail -12
