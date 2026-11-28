#!/usr/bin/env python3
"""
把根目录的 555 个 .sh 按用途归档到 scripts/<分组>/，并生成 scripts/INDEX.md。
.py 文件留在根目录（有些脚本互相 import，按绝对路径引用）。
"""
import os, re, shutil, collections

ROOT = '/mnt/e/iOS/iboot-build'
DEST = os.path.join(ROOT, 'scripts')

GROUPS = [
    ('qemu-run',    '启动 QEMU 跑固件',        [r'^qemu-run', r'^qemu-combo', r'^qemu-ipad', r'^qemu-real',
                                                r'^qemu-dsim', r'^qemu-clcd', r'^qemu-fmi', r'^qemu-safe',
                                                r'^qemu-field', r'^qemu-entry', r'^qemu-fake', r'^qemu-cave',
                                                r'^qemu-lk', r'^qemu-rb', r'^qemu-syscfg', r'^qemu-nand',
                                                r'^qemu-nosig', r'^qemu-reg', r'^qemu-step', r'^qemu-orig',
                                                r'^qemu-int', r'^qemu-fault', r'^qemu-arm', r'^qemu-fb',
                                                r'^qemu-try', r'^qemu-aic', r'^qemu-add',
                                                r'^qemu-pmgr', r'^qemu-dsim', r'^qemu-make']),
    ('gdb',         'gdb 调试脚本',            [r'^gdb-', r'^qemu-gdb-']),
    ('patch',       '打补丁 / 修复镜像',        [r'^patch-', r'^qemu-patch', r'^qemu-nop', r'^qemu-bss',
                                                r'^apply-', r'^fix-', r'^qemu-fix', r'^qemu-epoch']),
    ('analyze',     '静态分析 / 反汇编 / 定位',  [r'^disasm-', r'^find-', r'^sym-', r'^read-', r'^decode-',
                                                r'^check-', r'^resolve-', r'^scan-', r'^trace-', r'^show-',
                                                r'^cmp-', r'^ident-', r'^compare-']),
    ('fetch',       '下载 / 抓密钥 / 装工具',    [r'^dl-', r'^fetch-', r'^probe-', r'^install-', r'^keys-',
                                                r'^fetch-', r'^download-']),
    ('build',       '构建 / 生成 / 打包',        [r'^build-', r'^make-', r'^gen-', r'^verify-', r'^consolidate-',
                                                r'^finalize-', r'^save-', r'^pack-']),
    ('device',      '真机（iPad 4 / SSH / ioreg）', [r'^ipad-', r'^ipad34-', r'^iphone-', r'^device-', r'^ssh-']),
    ('github',      'GitHub 上传相关',          [r'^gh-', r'^git-', r'^github-']),
    ('misc',        '其它一次性脚本',            []),
]


def classify(name):
    for g, _desc, pats in GROUPS[:-1]:
        for p in pats:
            if re.search(p, name):
                return g
    return 'misc'


def main():
    sh = sorted(f for f in os.listdir(ROOT) if f.endswith('.sh') and os.path.isfile(os.path.join(ROOT, f)))
    print(f'待归档 .sh: {len(sh)} 个')

    buckets = collections.defaultdict(list)
    for f in sh:
        buckets[classify(f)].append(f)

    lines = ['# 脚本索引（scripts/）', '',
             f'> 共 {len(sh)} 个 `.sh`，按用途分 {len(buckets)} 组。',
             '> 这些是研究过程中的**一次性历史脚本**，命名即用途；'
             '想复现某个结论时，看 `docs/` 里对应章节引用的脚本名。',
             '',
             '| 分组 | 用途 | 数量 |', '| --- | --- | --- |']
    for g, desc, _ in GROUPS:
        lines.append(f'| [{g}/]({g}/) | {desc} | {len(buckets.get(g, []))} |')
    lines.append('')

    for g, desc, _ in GROUPS:
        files = sorted(buckets.get(g, []))
        if not files:
            continue
        d = os.path.join(DEST, g)
        os.makedirs(d, exist_ok=True)
        for f in files:
            shutil.move(os.path.join(ROOT, f), os.path.join(d, f))
        lines.append(f'## {g} — {desc}（{len(files)} 个）')
        lines.append('')
        lines.append('```')
        for f in files[:40]:
            lines.append(f)
        if len(files) > 40:
            lines.append(f'... 还有 {len(files) - 40} 个')
        lines.append('```')
        lines.append('')
        print(f'  {g}: {len(files)} 个')

    os.makedirs(DEST, exist_ok=True)
    open(os.path.join(DEST, 'INDEX.md'), 'w', encoding='utf-8').write('\n'.join(lines))
    print('已生成 scripts/INDEX.md')


if __name__ == '__main__':
    main()
