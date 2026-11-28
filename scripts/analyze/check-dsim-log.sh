#!/bin/bash
A=/mnt/e/iOS/iboot-build/artifacts
L="$A/fsm.log"
echo "== DSIM 最后 15 条 =="
grep 'a5-dsim' "$L" | tail -15
echo
echo "== DSIM 写操作 =="
grep -c 'a5-dsim: write' "$L"
grep 'a5-dsim: write' "$L" | tail -5
