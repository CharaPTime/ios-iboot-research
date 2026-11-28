#!/bin/bash
# 修正 qemu-ios 树里的 CRLF（Windows checkout 导致的），再继续构建
set -e
cd "$HOME/qemu-a5"
echo "== converting CRLF -> LF for text files =="
grep -rlI $'\r' . --exclude-dir=build --exclude-dir=.git 2>/dev/null | while read -r f; do
  sed -i 's/\r$//' "$f"
done
echo "done"
head -1 configure | od -c | head -2
