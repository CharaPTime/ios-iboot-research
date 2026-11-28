#!/usr/bin/env python3
"""下载 Un1box 里最相关的几个文件"""
import subprocess, os

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
OUT = '/mnt/e/iOS/iboot-build/un1box'
os.makedirs(OUT, exist_ok=True)

files = [
    'tests/camera/stub/hw/arm/s5l8930.h',
    'Portable/firmware/NAND-IO-AUDIT.md',
    'crates/lighttouch-firmware/src/nand_disk.rs',
    'crates/lighttouch-firmware/src/k48nand.rs',
]
for f in files:
    url = f'https://gh-proxy.com/https://raw.githubusercontent.com/KlugKlugTG/Un1box/main/{f}'
    dst = os.path.join(OUT, f.replace('/', '_'))
    subprocess.run(['curl','-sL','-m','120','-x',PROXY,'-A','Mozilla/5.0','-o',dst,url])
    print(f, os.path.getsize(dst) if os.path.exists(dst) else 0)
