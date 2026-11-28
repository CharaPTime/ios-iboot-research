#!/usr/bin/env python3
"""查参考项目的许可证"""
import subprocess, os

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"

def get(u):
    return subprocess.run(['curl','-sL','-m','60','-x',PROXY,'-A','Mozilla/5.0',u],
                          capture_output=True, text=True).stdout

for name, repo, br in (('Un1box', 'KlugKlugTG/Un1box', 'main'),
                       ('FreeiBoot', 'FreeiBoot/FreeiBoot', 'master')):
    for f in ('LICENSE', 'LICENSE.txt', 'LICENSE.md', 'COPYING'):
        u = f'https://gh-proxy.com/https://raw.githubusercontent.com/{repo}/{br}/{f}'
        t = get(u)
        if t and '404' not in t[:20] and len(t) > 50:
            first = ' '.join(t.split()[:12])
            print(f'{name}: {f} -> {first[:80]}')
            break
    else:
        print(f'{name}: 未找到 LICENSE 文件')
