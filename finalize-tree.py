#!/usr/bin/env python3
"""收尾：.s/.ps1 归位、更新 .gitignore 与新路径、更新 CI 里的必需文件清单"""
import os, re, shutil

ROOT = '/mnt/e/iOS/iboot-build'

# 1) .s 与 .ps1
asm = os.path.join(ROOT, 'tools', 'asm')
os.makedirs(asm, exist_ok=True)
n_s = n_p = 0
for f in list(os.listdir(ROOT)):
    p = os.path.join(ROOT, f)
    if not os.path.isfile(p):
        continue
    if f.endswith('.s'):
        shutil.move(p, os.path.join(asm, f)); n_s += 1
    elif f.endswith('.ps1'):
        shutil.move(p, os.path.join(ROOT, 'tools', f)); n_p += 1
print(f'assembler -> tools/asm/: {n_s} 个; ps1 -> tools/: {n_p} 个')

# 2) .gitignore 路径更新
gi = os.path.join(ROOT, '.gitignore')
s = open(gi).read()
s = s.replace('artifacts/*.log', 'analysis/*.log')
s = s.replace('artifacts/*.txt', 'analysis/*.txt')
s = s.replace('artifacts/*.bin', 'analysis/*.bin')
s = s.replace('artifacts/*.html', 'analysis/*.html')
s = s.replace('!artifacts/iBoot*.bin', '!analysis/iBoot*.bin')
s = s.replace('ipad34-dump/first64m.img', 'data/device/first64m.img')
s = s.replace('ipad34-dump/mbr.bin', 'data/device/mbr.bin')
s = s.replace('ipad34-dump/*.orig', 'data/device/*.orig')
open(gi, 'w').write(s)
print('.gitignore 已更新')

# 3) CI 必需文件清单
ci = os.path.join(ROOT, '.github', 'workflows', 'ci.yml')
c = open(ci).read()
old = """          for f in README.md README.en.md LICENSE THIRD_PARTY.md \\
                   docs/01-iboot-and-qemu.md \\
                   docs/02-ipad4-and-device.md \\
                   docs/03-references-summary.md \\
                   scripts/INDEX.md; do"""
new = """          for f in README.md README.en.md LICENSE THIRD_PARTY.md \\
                   docs/01-source-build-symbols.md \\
                   docs/09-summary-and-limits.md \\
                   scripts/INDEX.md; do"""
assert old in c, 'CI 必需文件清单锚点未找到'
c = c.replace(old, new)
open(ci, 'w').write(c)
print('ci.yml 必需文件清单已更新')
