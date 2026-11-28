#!/usr/bin/env python3
"""调整仓库 Topics"""
import json, os, subprocess

ROOT = '/mnt/e/iOS/iboot-build'
TOKEN = open(os.path.join(ROOT, '.gh_token')).read().strip()
LOGIN = open(os.path.join(ROOT, '.gh_login')).read().strip()
GW = subprocess.run(['bash', '-lc', "ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"

NAMES = ["ios", "iboot", "bootloader", "reverse-engineering",
         "qemu", "arm", "firmware", "nand", "a6x", "ghidra"]

url = f'https://api.github.com/repos/{LOGIN}/ios-iboot-research/topics'
r = subprocess.run(['curl', '-s', '-m', '40', '-x', PROXY, '-X', 'PUT',
                    '-H', f'Authorization: Bearer {TOKEN}',
                    '-H', 'Accept: application/vnd.github+json',
                    '-d', json.dumps({"names": NAMES}), url],
                   capture_output=True, text=True)
try:
    j = json.loads(r.stdout)
    print('设置结果:', j.get('names'))
except Exception:
    print('返回:', r.stdout[:300])

# 复查
r2 = subprocess.run(['curl', '-s', '-m', '40', '-x', PROXY,
                     '-H', f'Authorization: Bearer {TOKEN}',
                     '-H', 'Accept: application/vnd.github+json',
                     f'https://api.github.com/repos/{LOGIN}/ios-iboot-research/topics'],
                    capture_output=True, text=True)
try:
    j2 = json.loads(r2.stdout)
    print('当前 topics:', ', '.join(j2.get('names', [])))
except Exception:
    print('复查失败:', r2.stdout[:200])
