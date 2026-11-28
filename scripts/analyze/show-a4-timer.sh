#!/bin/bash
cd "$HOME/FreeiBoot-master"
echo "== plat-a4/timer.c 用的寄存器偏移 =="
grep -nE 'TIMER|SET_REG|GET_REG|0x[0-9A-Fa-f]+\)' plat-a4/timer.c | head -20
echo
echo "== clock.c 里 PMGR 的偏移 =="
grep -nE 'SET_REG|GET_REG|PMGR' plat-a4/clock.c | head -15
