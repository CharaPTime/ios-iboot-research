#!/usr/bin/env python3
"""移除赞助相关内容：SPONSOR.md、.github/FUNDING.yml、README 里的 Sponsor 徽章与链接"""
import os, re

ROOT = '/mnt/e/iOS/iboot-build'

# 1) 删除文件
for f in ('SPONSOR.md', '.github/FUNDING.yml'):
    p = os.path.join(ROOT, f)
    if os.path.exists(p):
        os.remove(p)
        print('删除', f)

# .github 空了就删
gh = os.path.join(ROOT, '.github')
if os.path.isdir(gh) and not os.listdir(gh):
    os.rmdir(gh)
    print('删除空目录 .github/')

# 2) 清理 README
for f in ('README.md', 'README.en.md'):
    p = os.path.join(ROOT, f)
    s = open(p, encoding='utf-8').read()
    before = s
    # 去掉 Sponsor 徽章行
    s = '\n'.join(l for l in s.splitlines()
                  if 'badge/Sponsor' not in l and 'badge/%E8%B5%9E%E5%8A%A9' not in l)
    # 目录树里的提及
    s = s.replace('├── PUSH.md / SPONSOR.md         推送与赞助指南\n', '')
    s = s.replace('├── PUSH.md / SPONSOR.md         push & sponsorship guides\n', '')
    s = s.replace('├── PUSH.md / SPONSOR.md', '├── PUSH.md')
    if s != before:
        open(p, 'w', encoding='utf-8').write(s)
        print('清理', f)
