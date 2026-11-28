#!/usr/bin/env python3
"""经 gh-proxy 拉 FreeiBoot 仓库信息"""
import json, subprocess

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"

def get(url):
    r = subprocess.run(['curl','-sL','-m','90','-x',PROXY,'-A','Mozilla/5.0',url],
                       capture_output=True, text=True)
    return r.stdout

base = 'https://gh-proxy.com/https://api.github.com/repos/FreeiBoot/FreeiBoot'
meta = get(base)
try:
    m = json.loads(meta)
    print('repo:', m.get('full_name'), '| stars:', m.get('stargazers_count'),
          '| lang:', m.get('language'), '| size:', m.get('size'), 'KB')
    print('desc:', m.get('description'))
    print('default_branch:', m.get('default_branch'))
except Exception as e:
    print('meta 解析失败:', e, meta[:300])

tree = get(base + '/git/trees/master?recursive=1')
try:
    t = json.loads(tree)
    paths = [x['path'] for x in t.get('tree', [])]
    print('文件总数:', len(paths))
    for p in paths[:60]:
        print(' ', p)
except Exception as e:
    print('tree 解析失败:', e, tree[:300])
