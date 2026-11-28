#!/usr/bin/env python3
"""
把 docs/ 下 8 篇再合并成 3 篇：
  01-iboot-and-qemu.md   ← 01 + 02 + 03 + 07（源码/构建/符号恢复/QEMU/设备/h2fmi/数据结构）
  02-ipad4-and-device.md ← 04 + 05（iPad 4 + 真机）
  03-references-summary.md ← 06 + 08（参考项目 + 总结/边界）
原 8 篇移到 _archive/docs8/
"""
import os, shutil

ROOT = '/mnt/e/iOS/iboot-build'
DOCS = os.path.join(ROOT, 'docs')
ARCH = os.path.join(ROOT, '_archive', 'docs8')

MERGES = [
    ('01-iboot-and-qemu.md', 'iBoot 源码、QEMU 模拟与数据结构', [
        ('01-source-and-build.md', '源码、构建与符号恢复'),
        ('02-qemu-and-devices.md', 'QEMU 机器、设备模型与假 NAND'),
        ('03-h2fmi.md', 'h2fmi NAND 控制器专题'),
        ('07-data-structures.md', '逆向出的数据结构'),
    ]),
    ('02-ipad4-and-device.md', 'iPad 4（A6X）与真机数据', [
        ('04-ipad4.md', 'iPad 4 专题'),
        ('05-real-device.md', '真机数据与参数'),
    ]),
    ('03-references-summary.md', '参考项目、阶段总结与边界', [
        ('06-reference-projects.md', '参考项目（FreeiBoot / Un1box / iPad 1）'),
        ('08-summary-and-limits.md', '阶段总结、失败记录与边界'),
    ]),
]


def main():
    os.makedirs(ARCH, exist_ok=True)

    for out, title, parts in MERGES:
        buf = [f'# {title}\n\n> 本篇由 {len(parts)} 个章节合并而成。\n']
        for fname, sec in parts:
            src = os.path.join(DOCS, fname)
            if not os.path.exists(src):
                print('  跳过（不存在）:', fname)
                continue
            body = open(src, encoding='utf-8', errors='replace').read()
            # 把原有的一级标题降为二级
            lines = body.splitlines()
            if lines and lines[0].startswith('# '):
                lines[0] = '## ' + lines[0][2:]
            buf.append(f'\n---\n\n## 【{sec}】\n\n' + '\n'.join(lines[1:]) + '\n')
            shutil.move(src, os.path.join(ARCH, fname))
        open(os.path.join(DOCS, out), 'w', encoding='utf-8').write(''.join(buf))
        print(f'  生成 {out}')

    print('\n== docs/ 现在 ==')
    for f in sorted(os.listdir(DOCS)):
        p = os.path.join(DOCS, f)
        print(f'  {f}  ({os.path.getsize(p)//1024} KB, {sum(1 for _ in open(p, encoding="utf-8", errors="replace"))} 行)')


if __name__ == '__main__':
    main()
