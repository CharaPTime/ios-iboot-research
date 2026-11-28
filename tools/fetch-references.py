#!/usr/bin/env python3
"""
按需拉取第三方参考项目（不随本仓库分发，避免许可证冲突）：
  - FreeiBoot (GPL-3.0)  : h2fmi / nand / vfl / bdev 参考
  - Un1box    (GPL-2.0)  : NAND 格式、iBoot32Patcher

用法：
    python3 fetch-references.py            # 全部下载
    python3 fetch-references.py freeiboot  # 只下 FreeiBoot
"""
import os
import subprocess
import sys

GW = subprocess.run(['bash', '-lc', "ip route | awk '/default/ {print $3; exit}'"],
                    capture_output=True, text=True).stdout.strip()
PROXY = os.environ.get('HTTPS_PROXY') or f"http://{GW}:7890"
MIRROR = 'https://gh-proxy.com/https://raw.githubusercontent.com'

FREEIBOOT = [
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

UN1BOX = [
    'crates/lighttouch-firmware/src/k48nand.rs',
    'crates/lighttouch-firmware/src/a6nand.rs',
    'crates/lighttouch-firmware/src/nand_disk.rs',
    'crates/lighttouch-firmware/src/a6_storage.rs',
    'Portable/firmware/NAND-IO-AUDIT.md',
]

IBOOT32PATCHER = [
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/src/iBoot32Patcher.c',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/src/patchers.c',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/src/finders.c',
    'crates/lighttouch-firmware/vendor/iBoot32Patcher/src/functions.c',
]


def fetch(repo, branch, files, outdir):
    os.makedirs(outdir, exist_ok=True)
    for f in files:
        url = f'{MIRROR}/{repo}/{branch}/{f}'
        dst = os.path.join(outdir, f.replace('/', '_'))
        r = subprocess.run(['curl', '-sL', '-m', '180', '-x', PROXY,
                            '-A', 'Mozilla/5.0', '-o', dst, url])
        size = os.path.getsize(dst) if os.path.exists(dst) else 0
        state = 'OK' if size > 100 else 'FAIL'
        print(f'  [{state:4s}] {f} ({size} bytes)')


if __name__ == '__main__':
    want = sys.argv[1] if len(sys.argv) > 1 else 'all'
    here = os.path.dirname(os.path.abspath(__file__))

    if want in ('all', 'freeiboot'):
        print('== FreeiBoot (GPL-3.0) ==')
        fetch('FreeiBoot/FreeiBoot', 'master', FREEIBOOT,
              os.path.join(here, 'freeiboot'))
    if want in ('all', 'un1box'):
        print('== Un1box (GPL-2.0) ==')
        fetch('KlugKlugTG/Un1box', 'main', UN1BOX,
              os.path.join(here, 'un1box'))
        print('== iBoot32Patcher (GPL-2.0, from Un1box) ==')
        fetch('KlugKlugTG/Un1box', 'main', IBOOT32PATCHER,
              os.path.join(here, 'iboot32patcher'))

    print('\n完成。这些目录已在 .gitignore 中排除，不会进入 git 仓库。')
