#!/usr/bin/env python3
"""找 Un1box 里 ipod_touch / hw/ 相关路径"""
import json, subprocess

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
def get(u):
    return subprocess.run(['curl','-sL','-m','120','-x',PROXY,'-A','Mozilla/5.0',u],
                          capture_output=True, text=True).stdout

base = 'https://gh-proxy.com/https://api.github.com/repos/KlugKlugTG/Un1box'
t = json.loads(get(f'{base}/git/trees/main?recursive=1'))
paths = [x['path'] for x in t.get('tree', [])]
print('总条目:', len(paths))

for kw in ('ipod_touch', 'hw/arm', 'qemu', 'submodule'):
    hits = [p for p in paths if kw in p.lower()]
    print(f'\n== 含 {kw!r} 的（前 15）==')
    for p in hits[:15]:
        print(' ', p)
