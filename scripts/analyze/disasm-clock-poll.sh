#!/bin/bash
echo "== 0xbff214ee-0xbff21580 反汇编（找轮询）=="
grep -E '^9ff214[fF][0-9a-f]:|^9ff215[0-7][0-9a-f]:' /tmp/i4full.dis | head -40
