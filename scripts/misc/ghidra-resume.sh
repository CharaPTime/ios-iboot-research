#!/bin/bash
# 断点续传直到完成（最多 8 次尝试）
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
cd "$HOME/tools" || exit 1
URL='https://gh-proxy.com/https://github.com/NationalSecurityAgency/ghidra/releases/download/Ghidra_11.3.2_build/ghidra_11.3.2_PUBLIC_20250415.zip'
OUT='ghidra_11.3.2_PUBLIC_20250415.zip'
TOTAL=445644800   # 425 MiB 左右，仅用于判断

for i in $(seq 1 8); do
  sz=$(stat -c%s "$OUT" 2>/dev/null || echo 0)
  if [ "$sz" -ge "$TOTAL" ]; then echo "已达目标大小"; break; fi
  echo "== 尝试 $i（当前 $((sz/1048576)) MB）"
  curl -L --retry 5 --retry-delay 3 -C - -m 1800 -x "$PROXY" -A 'Mozilla/5.0' -o "$OUT" "$URL" >> ghidra-dl.log 2>&1
  rc=$?
  sz=$(stat -c%s "$OUT" 2>/dev/null || echo 0)
  echo "   rc=$rc 现在 $((sz/1048576)) MB"
  [ $rc -eq 0 ] && break
  sleep 3
done

sz=$(stat -c%s "$OUT" 2>/dev/null || echo 0)
echo "最终大小: $((sz/1048576)) MB"
python3 - "$OUT" <<'PY'
import sys, zipfile
p = sys.argv[1]
try:
    z = zipfile.ZipFile(p)
    bad = z.testzip()
    print('zip 完整性:', 'OK' if bad is None else f'损坏于 {bad}')
    print('条目数:', len(z.namelist()))
except Exception as e:
    print('zip 打不开:', e)
PY
