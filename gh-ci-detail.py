#!/usr/bin/env python3
"""查看 CI 失败的具体作业与步骤"""
import json, os, subprocess

ROOT = '/mnt/e/iOS/iboot-build'
TOKEN = open(os.path.join(ROOT, '.gh_token')).read().strip()
LOGIN = open(os.path.join(ROOT, '.gh_login')).read().strip()
GW = subprocess.run(['bash', '-lc', "ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"

def api(url):
    r = subprocess.run(['curl', '-s', '-m', '40', '-x', PROXY,
                        '-H', f'Authorization: Bearer {TOKEN}',
                        '-H', 'Accept: application/vnd.github+json', url],
                       capture_output=True, text=True)
    return json.loads(r.stdout)

runs = api(f'https://api.github.com/repos/{LOGIN}/ios-iboot-research/actions/runs?per_page=1')
run = runs['workflow_runs'][0]
print('run:', run['run_number'], run['conclusion'], '| id:', run['id'])

jobs = api(f'https://api.github.com/repos/{LOGIN}/ios-iboot-research/actions/runs/{run["id"]}/jobs')
for j in jobs.get('jobs', []):
    print(f"\n作业: {j['name']}  -> {j['conclusion']}")
    for s in j.get('steps', []):
        mark = 'OK ' if s.get('conclusion') == 'success' else s.get('conclusion', '?')
        print(f"  [{mark:>9}] {s['name']}")

print('\n下载失败作业日志（截取最后 40 行）：')
for j in jobs.get('jobs', []):
    if j.get('conclusion') == 'failure':
        r = subprocess.run(['curl', '-sL', '-m', '60', '-x', PROXY,
                            '-H', f'Authorization: Bearer {TOKEN}',
                            f'https://api.github.com/repos/{LOGIN}/ios-iboot-research/actions/jobs/{j["id"]}/logs'],
                           capture_output=True, text=True)
        lines = [l for l in r.stdout.splitlines() if l.strip()]
        for l in lines[-40:]:
            print('   ', l[:160])
        break
