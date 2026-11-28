#!/bin/bash
# 放弃 qemu-ios（仓库里有 LFS/残缺文件），改用官方 QEMU 8.2.0 源码 + 我们的三个设备模型
set -e
cd "$HOME"
if [ ! -d qemu-8.2.0 ]; then
  if [ ! -f qemu-8.2.0.tar.xz ]; then
    echo "== downloading QEMU 8.2.0 =="
    curl -L --retry 3 --max-time 900 -o qemu-8.2.0.tar.xz \
      https://download.qemu.org/qemu-8.2.0.tar.xz || \
    curl -L --retry 3 --max-time 900 -x http://172.19.224.1:7890 -o qemu-8.2.0.tar.xz \
      https://download.qemu.org/qemu-8.2.0.tar.xz
  fi
  ls -l qemu-8.2.0.tar.xz
  tar xf qemu-8.2.0.tar.xz
fi
cd qemu-8.2.0

echo "== install A5 device models =="
cp /mnt/e/iOS/qemu-a5/hw/arm/apple_a5.c       hw/arm/
cp /mnt/e/iOS/qemu-a5/hw/char/apple_a5_uart.c hw/char/
cp /mnt/e/iOS/qemu-a5/hw/intc/apple_a5_aic.c  hw/intc/

python3 - <<'PY'
p = 'hw/arm/Kconfig'
s = open(p).read()
if 'APPLE_A5' not in s:
    s += '''
config APPLE_A5
    bool
    select PL310
    select APPLE_A5_AIC
    select APPLE_A5_UART

config APPLE_A5_AIC
    bool

config APPLE_A5_UART
    bool
'''
    open(p, 'w').write(s)
p = 'hw/arm/meson.build'
s = open(p).read()
if 'apple_a5.c' not in s:
    open(p, 'w').write(s + "\narm_ss.add(when: 'CONFIG_APPLE_A5', if_true: files('apple_a5.c'))\n")
p = 'hw/char/meson.build'
s = open(p).read()
if 'apple_a5_uart.c' not in s:
    open(p, 'w').write(s + "\nsystem_ss.add(when: 'CONFIG_APPLE_A5_UART', if_true: files('apple_a5_uart.c'))\n")
p = 'hw/intc/meson.build'
s = open(p).read()
if 'apple_a5_aic.c' not in s:
    open(p, 'w').write(s + "\nsystem_ss.add(when: 'CONFIG_APPLE_A5_AIC', if_true: files('apple_a5_aic.c'))\n")
p = 'configs/devices/arm-softmmu/default.mak'
s = open(p).read()
if 'CONFIG_APPLE_A5' not in s:
    open(p, 'w').write(s + '\nCONFIG_APPLE_A5=y\n')
print('patched')
PY

grep -n -A6 '^config APPLE_A5$' hw/arm/Kconfig

mkdir -p build && cd build
if [ ! -f config-host.mak ]; then
  ../configure --target-list=arm-softmmu --disable-werror --disable-docs \
      --disable-tools --disable-slirp --disable-vnc --disable-sdl --disable-gtk \
      --disable-spice --disable-coreaudio --disable-oss > /tmp/qc4.log 2>&1 || {
        echo "configure FAILED"; tail -15 /tmp/qc4.log; exit 1; }
fi
echo "configure OK"
make -j"$(nproc)" > /tmp/qb4.log 2>&1 || {
  echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]|fatal' /tmp/qb4.log; exit 1; }
echo "build OK"
ls -l qemu-system-arm
