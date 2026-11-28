#!/bin/bash
# 轮询条件其实是 "等到 (r2 & status) == 0"，所以 DSIM 读应返回 0（全清），不是全 1
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old = '''static uint64_t a5_dsim_read(void *opaque, hwaddr off, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-dsim: read 0x%03" HWADDR_PRIx "\\n", off);
    return 0xffffffffu;
}'''
new = '''static uint64_t a5_dsim_read(void *opaque, hwaddr off, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-dsim: read 0x%03" HWADDR_PRIx "\\n", off);
    return 0;   /* 全清：让 "等某位清零" 的轮询立刻通过 */
}'''
assert old in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('DSIM read -> 0')
PY
cd build
make -j"$(nproc)" > /tmp/qb55.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb55.log; exit 1; }
echo build OK

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/dsim2-serial.txt" \
  -d unimp,in_asm -D "$ART/dsim2.log" 2> "$ART/dsim2-err.txt" || true

echo "串口: $(stat -c%s "$ART/dsim2-serial.txt") bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/dsim2.log")  DSIM 访问: $(grep -c 'a5-dsim' "$ART/dsim2.log")"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/dsim2.log" | tail -10
