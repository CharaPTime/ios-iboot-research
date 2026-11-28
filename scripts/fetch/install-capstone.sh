#!/bin/bash
GW=$(ip route | awk '/default/ {print $3; exit}')
PROXY="http://$GW:7890"
echo "== 试装 capstone（经代理）=="
pip3 install --quiet --proxy "$PROXY" capstone 2>&1 | tail -3
python3 - <<'PY'
try:
    import capstone
    print('capstone OK', capstone.__version__)
except Exception as e:
    print('capstone 仍不可用:', e)
PY
