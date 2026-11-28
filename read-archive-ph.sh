#!/bin/bash
cd /mnt/e/iOS/iboot-build/artifacts/wiki || exit 1
python3 - <<'PY'
import glob, re
for p in sorted(glob.glob('4*.html')) + sorted(glob.glob('8*.html')):
    d = open(p, encoding='utf-8', errors='replace').read()
    text = ' '.join(re.sub('<[^>]+>', ' ', d).split())
    print('=' * 20, p, len(d), 'bytes')
    print(text[:700])
    print('hex32+ :', re.findall(r'[0-9a-fA-F]{32,64}', d)[:5])
    print()
PY
