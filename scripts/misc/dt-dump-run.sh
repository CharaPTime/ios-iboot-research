#!/bin/bash
python3 /mnt/e/iOS/iboot-build/dt-nand-dump.py > /tmp/dt_dump.txt 2>&1
echo "总行数: $(wc -l < /tmp/dt_dump.txt)"
echo "== 含 nand/ppn/fmi/page 的行 =="
grep -i -e nand -e ppn -e fmi -e page /tmp/dt_dump.txt | head -25
echo
echo "== 前 25 行（看节点树）=="
head -25 /tmp/dt_dump.txt
