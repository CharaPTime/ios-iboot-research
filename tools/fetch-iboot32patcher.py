#!/usr/bin/env python3
"""下载 Un1box 内置的 iBoot32Patcher 源码"""
import subprocess, os

GW = subprocess.run(['bash','-lc',"ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = f"http://{GW}:7890"
OUT = '/mnt/e/iOS/iboot-build/iboot32patcher'
os.makedirs(OUT, exist_ok=True)

files = [
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/src/iBoot32Patcher.c',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/src/patchers.c',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/src/finders.c',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/src/functions.c',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/include/iBoot32Patcher.h',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/include/patchers.h',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/include/finders.h',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/include/functions.h',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/include/arm32_defs.h',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/include/rsa_result.h',
]
for f in files:
    url = f'https://gh-proxy.com/https://raw.githubusercontent.com/KlugKlugTG/Un1box/main/{f}'
    dst = os.path.join(OUT, f.split('/')[-1])
    subprocess.run(['curl','-sL','-m','120','-x',PROXY,'-A','Mozilla/5.0','-o',dst,url])
    print(f.split('/')[-1], os.path.getsize(dst) if os.path.exists(dst) else 0)
