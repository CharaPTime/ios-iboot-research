#!/usr/bin/env python3
"""经 gh-proxy 看 Un1box 仓库结构"""
import json, subprocess

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
def get(u):
    return subprocess.run(['curl','-sL','-m','90','-x',PROXY,'-A','Mozilla/5.0',u],
                          capture_output=True, text=True).stdout

base = 'https://gh-proxy.com/https://api.github.com/repos/KlugKlugTG/Un1box'
try:
    m = json.loads(get(base))
    print('repo:', m.get('full_name'), '| size:', m.get('size'), 'KB | lang:', m.get('language'))
    print('desc:', m.get('description'))
    br = m.get('default_branch', 'main')
except Exception as e:
    print('meta fail:', e); br = 'main'

t = get(f'{base}/git/trees/{br}?recursive=1')
try:
    tree = json.loads(t)
    paths = [x['path'] for x in tree.get('tree', []) if x['type'] == 'blob']
    print('文件数:', len(paths))
    for p in paths[:80]:
        print(' ', p)
except Exception as e:
    print('tree fail:', e, t[:300])
