#!/bin/bash
OUT=/mnt/e/iOS/iboot-build/artifacts/wiki
python3 - "$OUT/monarch.html" <<'PY'
import re, sys
d = open(sys.argv[1], encoding='utf-8', errors='replace').read()
d = re.sub('<script.*?</script>', ' ', d, flags=re.S)
d = re.sub('<style.*?</style>', ' ', d, flags=re.S)
text = re.sub('<[^>]+>', '\n', d)
lines = [l.strip() for l in text.split('\n')]
lines = [l for l in lines if l]
print('\n'.join(lines[:160]))
PY
