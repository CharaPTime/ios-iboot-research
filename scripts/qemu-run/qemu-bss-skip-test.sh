#!/usr/bin/env bash
# 验证：把入口的 .bss 清零循环 patch 掉，预载到 .bss 里的内容能否存活
set -e
python3 - <<'PY'
import struct
src = '/mnt/e/iOS/ipad2-4.3/out/iBoot.bin'
dst = '/mnt/e/iOS/iboot-build/artifacts/iBoot_nobsszero.bin'
d = bytearray(open(src, 'rb').read())
# 0x9ff000a0: cmp r0,r1 / strlt r2,[r0],#4 / blt 0xa0
# 改成 ARM 的 b 0x9ff000ac（跳过整个清零循环）
off = 0xa0
print('before:', d[off:off+8].hex())
d[off:off+4] = struct.pack('<I', 0xEA000001)   # b +4 -> 0x9ff000ac
print('after :', d[off:off+8].hex())
open(dst, 'wb').write(d)
print('wrote', dst)
PY

# 造一个标记文件放到 0x9ff39e20
python3 - <<'PY'
import struct
open('/tmp/marker.bin', 'wb').write(struct.pack('<8I', 0x11111111, 0x22222222, 0x33333333,
                                                0x44444444, 0x55555555, 0x66666666,
                                                0x77777777, 0x88888888))
PY

cd "$HOME/qemu-8.2.0/build"
ART=/mnt/e/iOS/iboot-build/artifacts
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$ART/iBoot_nobsszero.bin",addr=0x9FF00000,force-raw=on \
  -device loader,file=/tmp/marker.bin,addr=0x9FF39E20,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12380 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/bss.gdb <<'EOF'
set pagination off
set confirm off
target remote :12380
# 断在跳转到 main 之后（0x9ff000ac 之后的 bx r0 目标不确定），这里直接断在清零循环后面
hbreak *0x9ff000ac
continue
printf "到达 0x9ff000ac，检查标记:\n"
x/8wx 0x9ff39e20
kill
quit
EOF
timeout 120 gdb-multiarch -q -batch -x /tmp/bss.gdb 2>&1 | tail -10
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
