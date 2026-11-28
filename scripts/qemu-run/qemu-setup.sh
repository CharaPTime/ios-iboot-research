#!/bin/bash
# 把 qemu-a5 的三个设备模型接进 qemu-ios(8.2) 并构建 arm-softmmu
set -e
export DEBIAN_FRONTEND=noninteractive
sudo apt-get install -y --no-install-recommends \
  ninja-build pkg-config libglib2.0-dev libpixman-1-dev python3-venv \
  libfdt-dev zlib1g-dev libcapstone-dev > /tmp/apt-qemu.log 2>&1 || true

SRC=/mnt/e/iOS/qemu-ios
DST="$HOME/qemu-a5"
if [ ! -d "$DST" ]; then
  echo "== copying qemu-ios (131 MB) =="
  cp -a "$SRC" "$DST"
fi
cd "$DST"

echo "== installing device models =="
cp /mnt/e/iOS/qemu-a5/hw/arm/apple_a5.c       hw/arm/
cp /mnt/e/iOS/qemu-a5/hw/char/apple_a5_uart.c hw/char/
cp /mnt/e/iOS/qemu-a5/hw/intc/apple_a5_aic.c  hw/intc/

# --- Kconfig ---
python3 - <<'PY'
import re
p = 'hw/arm/Kconfig'
s = open(p).read()
if 'APPLE_A5' not in s:
    s += '''
config APPLE_A5
    bool
    select ARM_V7MP
    select PL310
    select APPLE_A5_AIC
    select APPLE_A5_UART

config APPLE_A5_AIC
    bool

config APPLE_A5_UART
    bool
'''
    open(p, 'w').write(s)
    print('patched hw/arm/Kconfig')

# meson
p = 'hw/arm/meson.build'
s = open(p).read()
if 'apple_a5.c' not in s:
    s += "\narm_ss.add(when: 'CONFIG_APPLE_A5', if_true: files('apple_a5.c'))\n"
    open(p, 'w').write(s)
    print('patched hw/arm/meson.build')

p = 'hw/char/meson.build'
s = open(p).read()
if 'apple_a5_uart.c' not in s:
    s += "\nsystem_ss.add(when: 'CONFIG_APPLE_A5_UART', if_true: files('apple_a5_uart.c'))\n"
    open(p, 'w').write(s)
    print('patched hw/char/meson.build')

p = 'hw/intc/meson.build'
s = open(p).read()
if 'apple_a5_aic.c' not in s:
    s += "\nsystem_ss.add(when: 'CONFIG_APPLE_A5_AIC', if_true: files('apple_a5_aic.c'))\n"
    open(p, 'w').write(s)
    print('patched hw/intc/meson.build')

p = 'configs/devices/arm-softmmu/default.mak'
s = open(p).read()
if 'CONFIG_APPLE_A5' not in s:
    s += '\nCONFIG_APPLE_A5=y\n'
    open(p, 'w').write(s)
    print('patched default.mak')
PY

echo "== configure =="
mkdir -p build && cd build
if [ ! -f config-host.mak ]; then
  ../configure --target-list=arm-softmmu --disable-werror --disable-docs \
      --disable-tools --disable-slirp --disable-vnc --disable-sdl --disable-gtk \
      --disable-spice --disable-coreaudio --disable-oss > /tmp/qemu-configure.log 2>&1 || {
        echo "configure FAILED, tail:"; tail -30 /tmp/qemu-configure.log; exit 1; }
fi
echo "== build (this takes a while) =="
make -j"$(nproc)" > /tmp/qemu-build.log 2>&1 || {
  echo "build FAILED, first errors:"; grep -m10 -E 'error:|Error ' /tmp/qemu-build.log; exit 1; }
echo "== build OK =="
ls -l qemu-system-arm
