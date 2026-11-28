#!/bin/bash
echo "== 0xbff21480-0xbff21510 反汇编（循环热点）=="
grep -E '^9ff214[89a-f][0-9a-f]:|^9ff215[0-1][0-9a-f]:' /tmp/i4full.dis | head -35
