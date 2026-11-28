#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== auto_store 用法 =="
grep -rn "auto_store" --include="*.c" --include="*.h" . | head -10
echo
echo "== util.h 附近 =="
sed -n '288,305p' includes/util.h
