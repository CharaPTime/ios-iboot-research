#!/usr/bin/env python3
"""等 CI 跑完并汇报三个作业结果"""
import json, os, subprocess, time

ROOT = '/mnt/e/iOS/iboot-build'
TOKEN = open(os.path.join(ROOT, '.gh_token')).read().strip()
LOGIN = open(os.path.join(ROOT, '.gh_login')).read().strip()
GW = subprocess.run(['bash', '-lc', "ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
BASE = f'https://api.github.com/repos/{LOGIN}/ios-iboot-research'

def api(url):
    r = subprocess.run(['curl', '-s', '-m', '40', '-x', PROXY,
                        '-H', f'Authorization: Bearer {TOKEN}',
                        '-H', 'Accept: application/vnd.github+json', url],
                       capture_output=True, text=True)
    try:
        return json.loads(r.stdout)
    except Exception:
        return {}

for attempt in range(20):
    runs = api(f'{BASE}/actions/runs?per_page=1')
    run = (runs.get('workflow_runs') or [None])[0]
    if not run:
        print('还没有 run，等待…'); time.sleep(10); continue
    print(f"run #{run['run_number']} status={run['status']} conclusion={run['conclusion']}")
    if run['status'] == 'completed':
        jobs = api(f'{BASE}/actions/runs/{run["id"]}/jobs')
        print()
        for j in jobs.get('jobs', []):
            print(f"  {j['name']:<28} {j['conclusion']}")
        break
    time.sleep(12)
else:
    print('等待超时')
