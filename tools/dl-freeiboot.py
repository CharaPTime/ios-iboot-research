#!/usr/bin/env python3
"""下载 FreeiBoot 完整仓库 tarball（经 gh-proxy）"""
import subprocess, os

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
dst = os.path.expanduser('~/freeiboot.tar.gz')
url = 'https://gh-proxy.com/https://github.com/FreeiBoot/FreeiBoot/archive/refs/heads/master.tar.gz'
r = subprocess.run(['curl','-sL','-m','300','-x',PROXY,'-A','Mozilla/5.0','-o',dst,url])
print('curl rc =', r.returncode, 'size =', os.path.getsize(dst) if os.path.exists(dst) else 0)
import gzip, tarfile
try:
    with tarfile.open(dst, 'r:gz') as t:
        names = t.getnames()
    print('条目数:', len(names), '顶层:', names[0] if names else '')
except Exception as e:
    print('解包失败:', e)
