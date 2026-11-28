#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== s5l8920 的 auto_store 定义 =="
sed -n '1625,1650p' plat-s5l8920/h2fmi.c
