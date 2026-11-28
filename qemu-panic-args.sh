#!/bin/bash
# 1) 重新打开 AIC 节拍（去掉对照用的 A5_NO_TICK）
# 2) gdb 断在 panic(0x9ff180cc)，读 r0/r1（函数名/消息）和 lr（调用点）
set -e
cd "$HOME/qemu-8.2.0"
python3 - <<'PY'
p = 'hw/intc/apple_a5_aic.c'
s = open(p).read()
if 'A5_NO_TICK' in s:
    s = s.replace('    /* A5_NO_TICK: 对照实验用，临时禁用节拍 */\n    if (1) { timer_del(s->tmr); return; }\n', '')
    open(p, 'w').write(s)
    print('tick re-enabled')
else:
    print('tick already enabled')
PY
cd build
make -j"$(nproc)" > /tmp/qb23.log 2>&1 || { echo "build FAILED"; grep -m5 -E 'error:' /tmp/qb23.log; exit 1; }
echo "build OK"

cd "$HOME/qemu-8.2.0/build"
IMG=/mnt/e/iOS/ipad2-4.3/out/iBoot.bin
./qemu-system-arm -M ipad2 -m 512 \
  -device loader,file="$IMG",addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -display none -monitor none -serial none -S -gdb tcp::12352 > /dev/null 2>&1 &
QPID=$!
sleep 2
cat > /tmp/panic.gdb <<'EOF'
set pagination off
set confirm off
target remote :12352
break *0x9ff180cc
continue
printf "PANIC r0=%08x r1=%08x lr=%08x sp=%08x\n", $r0, $r1, $lr, $sp
x/8wx $sp
kill
quit
EOF
timeout 90 gdb-multiarch -q -batch -x /tmp/panic.gdb 2>&1 | grep -E '^PANIC' -A2
kill $QPID 2>/dev/null || true
wait $QPID 2>/dev/null || true
