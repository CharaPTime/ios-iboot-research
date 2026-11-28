#!/bin/bash
# CLCD：已知两个等待（bit1 要置位、bit8 要清零）可以由同一个值 0x00000002 同时满足
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/arm/apple_a5.c'
s = open(p).read()
old = '''static uint64_t a5_clcd_read(void *opaque, hwaddr off, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-clcd: read 0x%03" HWADDR_PRIx "\\n", off);
    return 0xffffffffu;
}'''
new = '''/* CLCD：bit1 必须为 1（"done"），bit8 必须为 0（"busy"）—— 0x02 同时满足 */
static uint64_t a5_clcd_read(void *opaque, hwaddr off, unsigned size)
{
    qemu_log_mask(LOG_UNIMP, "a5-clcd: read 0x%03" HWADDR_PRIx " -> 0x02\\n", off);
    return 0x00000002u;
}'''
assert old in s
s = s.replace(old, new, 1)
open(p, 'w').write(s)
print('CLCD read -> 0x00000002')
PY
cd build
make -j"$(nproc)" > /tmp/qb61.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb61.log; exit 1; }
echo build OK

ART=/mnt/e/iOS/iboot-build/artifacts
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh3.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/clcd2-serial.txt" \
  -d unimp,in_asm -D "$ART/clcd2.log" 2> "$ART/clcd2-err.txt" || true

echo "串口: $(stat -c%s "$ART/clcd2-serial.txt") bytes"; head -c 100 "$ART/clcd2-serial.txt" | cat -v; echo
echo "MMIO: $(grep -c 'a5-' "$ART/clcd2.log")  CLCD: $(grep -c 'a5-clcd' "$ART/clcd2.log")"
echo "== 最后 12 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/clcd2.log" | tail -12
