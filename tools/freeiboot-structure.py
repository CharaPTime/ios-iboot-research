#!/usr/bin/env python3
"""看 FreeiBoot 的目录结构：重点 NAND / FMI / 设备驱动"""
import json, subprocess

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"

def get(url):
    r = subprocess.run(['curl','-sL','-m','90','-x',PROXY,'-A','Mozilla/5.0',url],
                       capture_output=True, text=True)
    return r.stdout

base = 'https://gh-proxy.com/https://api.github.com/repos/FreeiBoot/FreeiBoot'
t = json.loads(get(base + '/git/trees/master?recursive=1'))
paths = [x['path'] for x in t.get('tree', []) if x['type'] == 'blob']

print('== 顶层目录 ==')
tops = sorted({p.split('/')[0] for p in paths})
print(', '.join(tops))
print()
print('== NAND / FMI 相关文件 ==')
for p in paths:
    low = p.lower()
    if any(k in low for k in ('nand', 'fmi', 'nor', 'flash', 'vfl', 'wmr')):
        print(' ', p)
print()
print('== 设备相关 ==')
for p in paths:
    if p.startswith('device') or '/device' in p or p.startswith('s5l'):
        print(' ', p)
