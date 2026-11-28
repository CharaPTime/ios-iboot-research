#!/bin/bash
# 修正 Kconfig（QEMU 8.2 没有 ARM_V7MP 这个符号），然后重新 configure + build
set -e
cd "$HOME/qemu-a5"
python3 - <<'PY'
p = 'hw/arm/Kconfig'
s = open(p).read()
s = s.replace("""config APPLE_A5
    bool
    select ARM_V7MP
    select PL310""", """config APPLE_A5
    bool
    select PL310""")
open(p, 'w').write(s)
PY
grep -n -A6 "^config APPLE_A5$" hw/arm/Kconfig
rm -rf build
mkdir -p build && cd build
../configure --target-list=arm-softmmu --disable-werror --disable-docs \
    --disable-tools --disable-slirp --disable-vnc --disable-sdl --disable-gtk \
    --disable-spice --disable-coreaudio --disable-oss > /tmp/qemu-configure.log 2>&1 || {
      echo "configure FAILED"; tail -20 /tmp/qemu-configure.log; exit 1; }
echo "configure OK"
make -j"$(nproc)" > /tmp/qemu-build.log 2>&1 || {
  echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]' /tmp/qemu-build.log; exit 1; }
echo "build OK"
ls -l qemu-system-arm
