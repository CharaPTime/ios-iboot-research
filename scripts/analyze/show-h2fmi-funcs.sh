#!/bin/bash
D=/mnt/e/iOS/iboot-build/freeiboot
echo "== h2fmi.c (s5l8920) 里的关键函数 =="
grep -nE '^[a-zA-Z_].*\(|FMI_|FMC_|wait|reset|init' "$D/plat-s5l8920_h2fmi.c" | grep -E 'static|void|int|bool' | head -40
