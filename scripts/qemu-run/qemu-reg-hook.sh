#!/usr/bin/env bash
# 方案 B：启动早期（entry 跳到 main 之前）先 register_blockdev(我们的设备)，再跳回 main
set -e
cd /mnt/e/iOS/iboot-build
arm-none-eabi-as -mthumb -o /tmp/eh.o entry_hook.s
arm-none-eabi-objcopy -O binary -j .text /tmp/eh.o /tmp/eh.bin
echo "entry hook: $(stat -c%s /tmp/eh.bin) bytes"

python3 - <<'PY'
import struct
# 基础镜像：只保留两处等待点 nop（不需要 bss 跳过、也不需要 lookup trampoline）
src = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobss_wait2.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_reghook.bin'
d = bytearray(open(src,'rb').read())

# entry 处的 main 指针（池子 0x9ff0030c，文件偏移 0x30c）改成我们的 hook | thumb
off = 0x30c
old = struct.unpack_from('<I', d, off)[0]
print('main ptr: %#x -> 0x81202001' % old)
struct.pack_into('<I', d, off, 0x81202001)
open(dst,'wb').write(d)
print('wrote', dst)
PY

ART=/mnt/e/iOS/iboot-build/artifacts
cd "$HOME/qemu-8.2.0/build"
timeout 10 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_reghook.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/eh.bin,addr=0x81202000,force-raw=on \
  -device loader,file=/tmp/bdev_safe2.bin,addr=0x81201000,force-raw=on \
  -device loader,file=/tmp/rb4.bin,addr=0x81200200,force-raw=on \
  -device loader,file=/tmp/fake_nand2.bin,addr=0x81000000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/reg-serial.txt" \
  -d int,in_asm -D "$ART/reg.log" 2> "$ART/reg-err.txt" || true

echo "串口: $(stat -c%s "$ART/reg-serial.txt") bytes"; head -c 200 "$ART/reg-serial.txt" | cat -v; echo
echo "Undefined: $(grep -c 'Undefined Instruction' "$ART/reg.log" || echo 0)"
echo "IRQ: $(grep -c 'Taking exception 5' "$ART/reg.log" || echo 0)"
echo "entry hook 执行: $(grep -c '0x812020' "$ART/reg.log" || echo 0)"
echo "读桩执行: $(grep -c '0x812002' "$ART/reg.log" || echo 0)"
echo "== 最后 10 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/reg.log" | tail -10
