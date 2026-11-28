#!/bin/bash
echo "== 可用的逆向工具 =="
for t in r2 radare2 rizin rz-bin ghidraRun java; do
  printf '%-10s ' "$t"; command -v $t || echo "(无)"
done
echo
echo "== python 库 =="
python3 - <<'PY'
for m in ('capstone', 'elftools', 'angr'):
    try:
        __import__(m)
        print(f'  {m}: OK')
    except Exception as e:
        print(f'  {m}: 缺失')
PY
