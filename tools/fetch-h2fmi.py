#!/usr/bin/env python3
"""下载 FreeiBoot 的 h2fmi 实现与相关头文件"""
import subprocess, os

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
OUT = '/mnt/e/iOS/iboot-build/freeiboot'
os.makedirs(OUT, exist_ok=True)

files = [
    'plat-s5l8920/h2fmi.c',
    'plat-s5l8920/includes/hardware/h2fmi.h',
    'plat-s5l8920/includes/h2fmi.h',
    'plat-a4/h2fmi.c',
    'includes/nand.h',
    'nand.c',
    'vfl.c',
    'bdev.c',
    'README.md',
]

for f in files:
    url = f'https://gh-proxy.com/https://raw.githubusercontent.com/FreeiBoot/FreeiBoot/master/{f}'
    dst = os.path.join(OUT, f.replace('/', '_'))
    r = subprocess.run(['curl','-sL','-m','120','-x',PROXY,'-A','Mozilla/5.0','-o',dst,url])
    sz = os.path.getsize(dst) if os.path.exists(dst) else 0
    print(f'{f}: {sz} bytes')
