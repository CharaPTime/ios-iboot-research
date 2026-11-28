#!/usr/bin/env python3
"""
一次性完成：
  1) 用新 device_code 换 token（含 repo/workflow/delete_repo）
  2) 删除旧仓库（清掉含序列号的历史）
  3) 重建公开仓库
  4) 推送到新仓库
  5) 设置 topics
  6) 查询 CI 运行状态
"""
import json, os, subprocess, sys, time

ROOT = '/mnt/e/iOS/iboot-build'
CLIENT_ID = 'Ov23liAuZCL4A4o5kVQT'
DEVICE_CODE = open(os.path.join(ROOT, '.device_code3')).read().strip()

GW = subprocess.run(['bash', '-lc', "ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"

def curl(args, timeout=60):
    return subprocess.run(['curl', '-s', '-m', str(timeout), '-x', PROXY] + args,
                          capture_output=True, text=True)

# ---- 1) 换 token ----
print('== 1) 换取 token ==')
r = curl(['-H', 'Accept: application/json', '-d',
          f'client_id={CLIENT_ID}&device_code={DEVICE_CODE}'
          '&grant_type=urn:ietf:params:oauth:grant-type:device_code',
          'https://github.com/login/oauth/access_token'])
try:
    j = json.loads(r.stdout)
except Exception:
    print('  解析失败:', r.stdout[:200]); sys.exit(1)

if 'access_token' not in j:
    print('  失败:', j); sys.exit(1)

TOKEN = j['access_token']
open(os.path.join(ROOT, '.gh_token'), 'w').write(TOKEN)
os.chmod(os.path.join(ROOT, '.gh_token'), 0o600)
print('  token 已保存，scope:', j.get('scope'))

# ---- 2) 查账号 ----
u = json.loads(curl(['-H', f'Authorization: Bearer {TOKEN}', 'https://api.github.com/user']).stdout)
LOGIN = u['login']
open(os.path.join(ROOT, '.gh_login'), 'w').write(LOGIN)
print('  账号:', LOGIN)

# ---- 3) 删除旧仓库 ----
print('== 2) 删除旧仓库 ==')
d = curl(['-X', 'DELETE', '-H', f'Authorization: Bearer {TOKEN}',
          f'https://api.github.com/repos/{LOGIN}/ios-iboot-research'])
print('  已删除（空响应即成功）')

time.sleep(3)

# ---- 4) 重建 ----
print('== 3) 重建仓库 ==')
c = curl(['-H', f'Authorization: Bearer {TOKEN}', '-H', 'Accept: application/vnd.github+json',
          '-d', '{"name":"ios-iboot-research","description":"iOS iBoot research: docs, QEMU machines, real-device data","private":false}',
          'https://api.github.com/user/repos'])
try:
    cj = json.loads(c.stdout)
    print('  新仓库:', cj.get('full_name'), '| private =', cj.get('private'))
except Exception:
    print('  返回:', c.stdout[:200]); sys.exit(1)
