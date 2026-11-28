#!/bin/bash
F="$HOME/ipsw/firmware/k93ap"
echo "== 目录 =="
ls -l "$F" | head -16
echo
echo "== DeviceTree 里的字符串（前 25）=="
strings -n 6 "$F/DeviceTree.payload" | head -25
echo
echo "== 关键设备名 =="
for k in aic uart nand pmgr dwi i2c; do
  printf '%-6s ' "$k"
  strings "$F/DeviceTree.payload" | grep -c "$k"
done
echo
echo "== manifest 摘要 =="
python3 - "$F/manifest.json" <<'PY'
import json, sys
m = json.load(open(sys.argv[1]))
print('device:', m['device']['product_type'], m['device']['board'], m['device']['soc'])
for k, v in m['images'].items():
    print(f"  {k:18s} {v['size']:>9d}  {v['file']:24s} magic={v['magic']}  enc={v['encrypted']}")
PY
