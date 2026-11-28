#!/usr/bin/env python3
"""
轮询 GitHub 设备授权结果；成功后把 token 写到 /mnt/e/iOS/iboot-build/.gh_token（600）。
用法: python3 github-poll-token.py <device_code>
"""
import json, os, subprocess, sys, time

DEVICE_CODE = sys.argv[1] if len(sys.argv) > 1 else ''
CLIENT_ID = 'Ov23liAuZCL4A4o5kVQT'
OUT = '/mnt/e/iOS/iboot-build/.gh_token'

GW = subprocess.run(['bash', '-lc', "ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"

def post():
    r = subprocess.run([
        'curl', '-s', '-m', '25', '-x', PROXY,
        '-H', 'Accept: application/json',
        '-d', f'client_id={CLIENT_ID}&device_code={DEVICE_CODE}'
              '&grant_type=urn:ietf:params:oauth:grant-type:device_code',
        'https://github.com/login/oauth/access_token'
    ], capture_output=True, text=True)
    try:
        return json.loads(r.stdout)
    except Exception:
        return {'error': 'parse', 'raw': r.stdout[:200]}

deadline = time.time() + 12 * 60
while time.time() < deadline:
    j = post()
    if 'access_token' in j:
        tok = j['access_token']
        with open(OUT, 'w') as f:
            f.write(tok)
        os.chmod(OUT, 0o600)
        print('OK token 已保存到', OUT)
        # 验证令牌
        who = subprocess.run(['curl', '-s', '-m', '20', '-x', PROXY,
                              '-H', f'Authorization: Bearer {tok}',
                              'https://api.github.com/user'], capture_output=True, text=True)
        try:
            u = json.loads(who.stdout)
            print('登录用户:', u.get('login'), '| 名字:', u.get('name'))
            open('/mnt/e/iOS/iboot-build/.gh_login', 'w').write(u.get('login', ''))
        except Exception:
            print('用户信息解析失败:', who.stdout[:200])
        sys.exit(0)
    err = j.get('error')
    if err == 'authorization_pending':
        time.sleep(5)
        continue
    if err == 'slow_down':
        time.sleep(10)
        continue
    if err in ('expired_token', 'access_denied'):
        print('失败:', err)
        sys.exit(1)
    print('未知响应:', j)
    time.sleep(5)

print('超时：用户未在 12 分钟内授权')
sys.exit(2)
