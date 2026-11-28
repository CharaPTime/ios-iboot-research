#!/bin/bash
# 第三轮：关掉 vhost-user（qemu-ios 里该子项目的 include 路径有问题），继续构建
set -e
cd "$HOME/qemu-a5"
rm -rf build && mkdir -p build && cd build
../configure --target-list=arm-softmmu --disable-werror --disable-docs \
    --disable-tools --disable-slirp --disable-vnc --disable-sdl --disable-gtk \
    --disable-spice --disable-coreaudio --disable-oss \
    --disable-vhost-user --disable-vhost-vdpa --disable-vhost-kernel --disable-vhost-net \
    --disable-linux-user > /tmp/qemu-configure3.log 2>&1 || {
      echo "configure FAILED"; tail -20 /tmp/qemu-configure3.log; exit 1; }
echo "configure OK"
make -j"$(nproc)" > /tmp/qemu-build3.log 2>&1 || {
  echo "build FAILED"; grep -m8 -E 'error:|Error [0-9]|fatal' /tmp/qemu-build3.log; exit 1; }
echo "build OK"
ls -l qemu-system-arm
