#!/usr/bin/env python3
"""查 dsh-github-studio 是否存在（npm / GitHub）"""
import subprocess, json, os

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = os.environ.get('HTTPS_PROXY') or f"http://{GW}:7890"

def curl(url, timeout=30):
    r = subprocess.run(['curl','-sL','-m',str(timeout),'-x',PROXY,'-A','Mozilla/5.0',url],
                       capture_output=True, text=True)
    return r.stdout

print('== npm registry ==')
for name in ('dsh-github-studio', '@dsh/github-studio', 'dsh-github-studio-bundle'):
    t = curl(f'https://registry.npmjs.org/{name}')
    if t.strip() in ('', 'Not found', '{"error":"Not found"}'):
        print(f'  {name}: 未找到')
    else:
        try:
            j = json.loads(t)
            print(f'  {name}: 找到，最新版本 {j.get("dist-tags",{}).get("latest")}')
        except Exception:
            print(f'  {name}: 返回非 JSON（前 80 字）{t[:80]!r}')

print()
print('== GitHub 搜索 ==')
t = curl('https://gh-proxy.com/https://api.github.com/search/repositories?q=dsh-github-studio')
try:
    j = json.loads(t)
    print('  匹配数:', j.get('total_count'))
    for it in j.get('items', [])[:5]:
        print(f'   - {it["full_name"]}  ★{it["stargazers_count"]}  {it.get("description","")[:60]}')
except Exception as e:
    print('  搜索失败:', e, t[:120])
