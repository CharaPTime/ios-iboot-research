#!/usr/bin/env python3
"""查 FreeiBoot 支持的平台，以及和 A5/A4 的关系"""
import json, subprocess

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
def get(u):
    return subprocess.run(['curl','-sL','-m','90','-x',PROXY,'-A','Mozilla/5.0',u],
                          capture_output=True, text=True).stdout

t = json.loads(get('https://gh-proxy.com/https://api.github.com/repos/FreeiBoot/FreeiBoot/git/trees/master?recursive=1'))
paths = [x['path'] for x in t['tree'] if x['type'] == 'blob']

print('== plat- 目录 ==')
print(sorted({p.split('/')[0] for p in paths if p.startswith('plat-')}))
print()
print('== 提到 8940/8950/8955 的文件名 ==')
print([p for p in paths if any(k in p for k in ('8940','8950','8955','s5l89'))][:20])
print()
print('== README 摘要 ==')
print(get('https://gh-proxy.com/https://raw.githubusercontent.com/FreeiBoot/FreeiBoot/master/README.md')[:1500])
