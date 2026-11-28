#!/usr/bin/env python3
"""下载 Un1box 的 FMSS / iPod touch 2G 机器源码"""
import subprocess, os

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
OUT = '/mnt/e/iOS/iboot-build/un1box'
os.makedirs(OUT, exist_ok=True)

files = [
    'hw/arm/ipod_touch_fmss.c',
    'hw/arm/ipod_touch_2g.c',
    'hw/arm/ipod_touch_fmss.h',
]
for f in files:
    url = f'https://gh-proxy.com/https://raw.githubusercontent.com/KlugKlugTG/Un1box/main/{f}'
    dst = os.path.join(OUT, f.replace('/', '_'))
    subprocess.run(['curl','-sL','-m','180','-x',PROXY,'-A','Mozilla/5.0','-o',dst,url])
    sz = os.path.getsize(dst) if os.path.exists(dst) else 0
    print(f'{f}: {sz} bytes')
