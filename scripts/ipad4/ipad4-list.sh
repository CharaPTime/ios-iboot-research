#!/bin/bash
set -e
python3 - <<'PY'
import json
d = json.load(open('/tmp/ipad34.json'))
print('keys of first firmware:', sorted(d['firmwares'][0].keys()))
for f in d['firmwares']:
    if f.get('version') in ('6.1.3', '7.0.4', '10.3.4'):
        size = f.get('filesize') or f.get('size') or 0
        print(f"{f['version']:8s} {f['buildid']:8s} {int(size)//1024//1024:6d} MB")
        print('   ', f['url'])
        print('    sha1:', f.get('sha1sum') or f.get('sha1'))
PY
