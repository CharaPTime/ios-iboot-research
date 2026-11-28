#!/usr/bin/env python3
"""Un1box 里与 NAND/FMI/SoC/启动 相关的文件"""
import json, subprocess

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
def get(u):
    return subprocess.run(['curl','-sL','-m','120','-x',PROXY,'-A','Mozilla/5.0',u],
                          capture_output=True, text=True).stdout

base = 'https://gh-proxy.com/https://api.github.com/repos/KlugKlugTG/Un1box'
t = json.loads(get(f'{base}/git/trees/main?recursive=1'))
paths = [x['path'] for x in t.get('tree', []) if x['type'] == 'blob']

keys = ('fmi', 'nand', 's5l89', 's5l8723', 'aic', 'bootrom', 'iboot', 'soc', 'device')
hits = [p for p in paths if any(k in p.lower() for k in keys)]
print('相关文件数:', len(hits))
for p in hits[:60]:
    print(' ', p)
