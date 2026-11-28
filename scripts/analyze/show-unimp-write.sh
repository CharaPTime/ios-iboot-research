#!/bin/bash
echo "== a5_unimp_write 全文 =="
python3 - <<'PY'
p = '/home/dev/qemu-8.2.0/hw/arm/apple_a5.c'
s = open(p).read()
i = s.find('static void a5_unimp_write')
j = s.find('\n}', i)
print(s[i:j+2])
PY
