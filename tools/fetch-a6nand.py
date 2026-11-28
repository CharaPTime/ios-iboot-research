#!/usr/bin/env python3
"""下载 Un1box 的 a6nand.rs / a6_storage.rs"""
import subprocess, os

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
OUT = '/mnt/e/iOS/iboot-build/un1box'
files = [
    'crates/lighttouch-firmware/src/a6nand.rs',
    'crates/lighttouch-firmware/src/a6_storage.rs',
]
for f in files:
    url = f'https://gh-proxy.com/https://raw.githubusercontent.com/KlugKlugTG/Un1box/main/{f}'
    dst = os.path.join(OUT, f.replace('/', '_'))
    subprocess.run(['curl','-sL','-m','180','-x',PROXY,'-A','Mozilla/5.0','-o',dst,url])
    print(f.split('/')[-1], os.path.getsize(dst) if os.path.exists(dst) else 0)
