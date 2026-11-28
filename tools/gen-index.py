#!/usr/bin/env python3
"""生成最终 README 索引：扫描 iboot-build 下的文档与脚本，分类列出"""
import os, datetime

ROOT = '/mnt/e/iOS/iboot-build'
docs, scripts, others = [], [], []

for f in sorted(os.listdir(ROOT)):
    p = os.path.join(ROOT, f)
    if not os.path.isfile(p):
        continue
    sz = os.path.getsize(p)
    if f.endswith('.md'):
        docs.append((f, sz))
    elif f.endswith(('.sh', '.py', '.ps1')):
        scripts.append((f, sz))

print(f'文档 {len(docs)} 篇，脚本 {len(scripts)} 个')
print()
print('== 文档清单 ==')
for f, sz in docs:
    print(f'  {f}  ({sz//1024} KB)')
