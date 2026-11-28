#!/bin/bash
# 驱动写完 FMI_CONTROL/INT_EN 就走了：很可能卡在"控制器是否上电"的检查上。
# 让 FMC_ON 读回带 on/ready 位，再看它是否开始发 NAND 命令。
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/misc/apple_a5_fmi.c'
s = open(p).read()
if 'case R_FMC_ON:' not in s:
    s = s.replace('''    case R_FMC_VER:
        return 0x00000001u;''', '''    case R_FMC_ON:
        return 0x00000003u;           /* 控制器已上电 + ready */
    case R_FMC_VER:
        return 0x00000001u;''', 1)
    open(p, 'w').write(s)
    print('FMC_ON now reports powered/ready')
PY
cd build
make -j"$(nproc)" > /tmp/qb35.log 2>&1 || { echo build FAILED; grep -m6 -E 'error:' /tmp/qb35.log; exit 1; }
ART=/mnt/e/iOS/iboot-build/artifacts
timeout 8 ./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial file:"$ART/fmi2-serial.txt" \
  -d unimp,in_asm -D "$ART/fmi2.log" 2> "$ART/fmi2-err.txt" || true
echo "串口: $(stat -c%s "$ART/fmi2-serial.txt" 2>/dev/null) bytes"
echo "MMIO: $(grep -c 'a5-' "$ART/fmi2.log")  FMI: $(grep -c 'a5-fmi' "$ART/fmi2.log")  CMD: $(grep -c 'CMD 0x' "$ART/fmi2.log")"
echo "== FMI 访问样本 =="
grep 'a5-fmi' "$ART/fmi2.log" | head -14
echo "== 最后 6 个块 =="
grep -E '^0x[0-9a-f]+:' "$ART/fmi2.log" | tail -6
