#!/bin/bash
# 用 iPhone Wiki(经 Wayback) 上的 9.0 (13A344) iPad2,1 iBoot/LLB 密钥解密并做符号化
set -e
OUT="$HOME/ipsw/dec"
mkdir -p "$OUT"
IBOOT_IV=686f5ce901b9815e839751e0058be643
IBOOT_KEY=17379d4bca825afad99bbb08658ca07124738307420e16047a56087444e59c1f
LLB_IV=2e98fad2c9c1a50c6fc0b48344c354ec
LLB_KEY=684b8ed4e32ca4c8cfbaa09e3a630582a13bd774daa634444c71c3c376b2e365

echo "########## iBoot"
python3 /mnt/e/iOS/iboot-build/decrypt-iboot.py "$HOME/ipsw/x/iBoot.k93.RELEASE.img3" \
        "$IBOOT_KEY" "$IBOOT_IV" "$OUT/iBoot.k93.9.0.bin"

echo
echo "########## LLB"
python3 /mnt/e/iOS/iboot-build/decrypt-iboot.py "$HOME/ipsw/x/LLB.k93.RELEASE.img3" \
        "$LLB_KEY" "$LLB_IV" "$OUT/LLB.k93.9.0.bin"
