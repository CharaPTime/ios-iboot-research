#!/usr/bin/env python3
"""通过 gh-proxy 拉 GitHub API，找支持 JDK17 的 Ghidra 版本（11.3.2）并打印 zip URL"""
import json, subprocess, sys, os

GW = subprocess.run(['bash', '-lc', "ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"

def get(url):
    r = subprocess.run(['curl', '-sL', '-m', '90', '-x', PROXY, '-A', 'Mozilla/5.0', url],
                       capture_output=True, text=True)
    return r.stdout

api = 'https://gh-proxy.com/https://api.github.com/repos/NationalSecurityAgency/ghidra/releases?per_page=30'
txt = get(api)
try:
    rels = json.loads(txt)
except Exception as e:
    print('API 解析失败:', e, txt[:200]); sys.exit(1)

for rel in rels:
    tag = rel.get('tag_name', '')
    if tag.startswith('Ghidra_11.3.2') or tag.startswith('Ghidra_11.3.1') or tag.startswith('Ghidra_11.2'):
        for a in rel.get('assets', []):
            if a['name'].endswith('.zip'):
                print('tag:', tag)
                print('asset:', a['name'], a['size'] // 1024 // 1024, 'MB')
                print('url:', a['browser_download_url'])
                open('/tmp/ghidra_url.txt', 'w').write(a['browser_download_url'])
                sys.exit(0)
print('没找到 11.x；现有 tags:', [r['tag_name'] for r in rels][:8])
