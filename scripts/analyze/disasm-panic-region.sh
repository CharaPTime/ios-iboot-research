#!/bin/bash
echo "== 0xbff21f80-0xbff22020 反汇编（找 panic 函数入口）=="
grep -E '^9ff21f[8-9a-f][0-9a-f]:|^9ff220[0-2][0-9a-f]:' /tmp/i4full.dis | head -45
