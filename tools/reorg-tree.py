#!/usr/bin/env python3
"""顶层目录重排：
   *.py            -> tools/
   ipad34-dump/    -> data/device/
   artifacts/      -> analysis/
   ghidra_scripts/ -> ghidra/scripts/
并修正 Python 之间的 import 路径。
"""
import os, re, shutil

ROOT = '/mnt/e/iOS/iboot-build'

def move_tree(src, dst):
    if not os.path.isdir(src):
        return 0
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if os.path.exists(dst):
        shutil.rmtree(dst)
    shutil.move(src, dst)
    return sum(len(f) for _, _, f in os.walk(dst))

def main():
    # 1) .py -> tools/
    tools = os.path.join(ROOT, 'tools')
    os.makedirs(tools, exist_ok=True)
    n = 0
    for f in list(os.listdir(ROOT)):
        if f.endswith('.py') and os.path.isfile(os.path.join(ROOT, f)):
            shutil.move(os.path.join(ROOT, f), os.path.join(tools, f))
            n += 1
    print(f'tools/: {n} 个 .py')

    # 2) 数据/分析/ghidra
    cnt = move_tree(os.path.join(ROOT, 'ipad34-dump'), os.path.join(ROOT, 'data', 'device'))
    print(f'data/device/: {cnt} 个文件')
    cnt = move_tree(os.path.join(ROOT, 'artifacts'), os.path.join(ROOT, 'analysis'))
    print(f'analysis/: {cnt} 个文件')
    cnt = move_tree(os.path.join(ROOT, 'ghidra_scripts'), os.path.join(ROOT, 'ghidra', 'scripts'))
    print(f'ghidra/scripts/: {cnt} 个文件')

    # 3) 修正 tools/ 里的 import 路径（原来指向仓库根）
    fixed = 0
    for f in os.listdir(tools):
        if not f.endswith('.py'):
            continue
        p = os.path.join(tools, f)
        s = open(p, encoding='utf-8', errors='replace').read()
        orig = s
        s = s.replace("sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')",
                      "sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')")
        s = s.replace("sys.path.insert(0, \"/mnt/e/iOS/iboot-build\")",
                      "sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')")
        s = s.replace("sys.path.insert(0, '/mnt/e/iOS/iboot-build/')\n",
                      "sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')\n")
        if s != orig:
            open(p, 'w', encoding='utf-8').write(s)
            fixed += 1
    print(f'修正 sys.path 的 .py: {fixed} 个')

if __name__ == '__main__':
    main()
