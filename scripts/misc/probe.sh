#!/bin/bash
echo "== kernel =="; uname -r
echo "== distro =="; . /etc/os-release; echo "$PRETTY_NAME"
echo "== tools =="
for c in make gcc g++ clang llvm-config python3 python2 perl git bison flex \
         arm-none-eabi-gcc arm-none-eabi-ld arm-none-eabi-objcopy \
         arm-linux-gnueabi-gcc aarch64-linux-gnu-gcc dtc lzss openssl; do
  printf '%-26s' "$c"
  p=$(command -v "$c" 2>/dev/null) && echo "$p" || echo "MISSING"
done
echo "== versions =="
make --version | head -1
gcc --version | head -1
python3 --version
echo "== resources =="
nproc
free -m | awk 'NR==2{printf "mem total %d MB avail %d MB\n", $2, $7}'
echo "== apt =="
(dpkg -l | grep -c '^ii') 2>/dev/null
echo "== net =="
(timeout 8 curl -sI https://archive.ubuntu.com/ubuntu/ | head -1) 2>&1
