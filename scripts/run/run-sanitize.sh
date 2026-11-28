#!/bin/bash
python3 /mnt/e/iOS/iboot-build/sanitize-dt.py
echo
echo "== 复查敏感串 =="
F=/mnt/e/iOS/iboot-build/ipad34-dump/ioreg_dt.txt
if grep -qi 'DMQL5MPZF185' "$F"; then echo "  ⚠️ 序列号仍存在"; else echo "  ✅ 序列号已清除"; fi
if grep -qi '2B0A86FF' "$F"; then echo "  ⚠️ UUID 仍存在"; else echo "  ✅ UUID 已清除"; fi
echo
echo "== 抽样看脱敏效果 =="
grep -m3 -E 'IOPlatformSerialNumber|IOPlatformUUID' "$F"
grep -m2 -E 'die-unique-id|device-readid' "$F"
