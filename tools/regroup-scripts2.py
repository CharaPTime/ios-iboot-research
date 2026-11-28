#!/usr/bin/env python3
"""重新划分 scripts/（先移动，后清空目录）"""
import os, re, shutil, collections

ROOT = '/mnt/e/iOS/iboot-build'
SCRIPTS = os.path.join(ROOT, 'scripts')

GROUPS = [
    ('qemu-run', '启动 QEMU 跑固件', [r'^qemu-']),
    ('gdb', 'gdb 调试', [r'^gdb-']),
    ('ghidra', 'Ghidra 逆向分析', [r'^ghidra-']),
    ('freeiboot', 'FreeiBoot 编译与调试', [r'^freeiboot-']),
    ('ipad4', 'iPad 4 专项实验', [r'^ipad4-', r'^ipad34-']),
    ('patch', '打补丁 / 修镜像', [r'^patch-', r'^apply-', r'^fix-']),
    ('analyze', '静态分析 / 反汇编 / 定位', [
        r'^disasm-', r'^find-', r'^sym', r'^read-', r'^decode-', r'^check-', r'^resolve-',
        r'^scan-', r'^trace', r'^show-', r'^cmp-', r'^ident-', r'^compare-', r'^analyze-',
        r'^dump-', r'^size-', r'^match-', r'^dbg-', r'^inspect-',
    ]),
    ('fetch', '下载 / 抓密钥 / 查 wiki', [
        r'^dl-', r'^fetch-', r'^probe-', r'^install-', r'^keys-', r'^cdx-', r'^wiki-',
        r'^applewiki-', r'^wayback-', r'^phase', r'^proxy-', r'^net-', r'^download-',
    ]),
    ('build', '构建 / 生成 / 打包', [
        r'^build-', r'^make-', r'^gen-', r'^verify-', r'^consolidate', r'^finalize-',
        r'^save-', r'^pack-', r'^audit-', r'^collect-', r'^reclass', r'^organize-',
        r'^remove-', r'^local-', r'^restore-',
    ]),
    ('device', '真机（SSH / ioreg）', [r'^ipad-', r'^device-', r'^ssh-', r'^pmd3-']),
    ('github', 'GitHub 上传', [r'^gh-', r'^git-', r'^github-']),
    ('run', '其它试跑脚本', [r'^run-', r'^try-']),
    ('misc', '其它', []),
]


def classify(name):
    for g, _d, pats in GROUPS[:-1]:
        for p in pats:
            if re.search(p, name):
                return g
    return 'misc'


def main():
    files = []
    for d in os.listdir(SCRIPTS):
        p = os.path.join(SCRIPTS, d)
        if os.path.isdir(p):
            for f in os.listdir(p):
                if f.endswith('.sh'):
                    files.append((f, os.path.join(p, f)))
    print(f'收拢 {len(files)} 个 .sh')

    buckets = collections.defaultdict(list)
    for f, path in files:
        buckets[classify(f)].append((f, path))

    # 先建目录
    for g, _, _ in GROUPS:
        os.makedirs(os.path.join(SCRIPTS, g), exist_ok=True)

    # 再移动
    moved = 0
    for g, _, _ in GROUPS:
        for f, path in buckets.get(g, []):
            dst = os.path.join(SCRIPTS, g, f)
            if os.path.abspath(path) != os.path.abspath(dst):
                shutil.move(path, dst)
                moved += 1
    print(f'移动 {moved} 个')

    # 最后清理空目录
    for d in os.listdir(SCRIPTS):
        p = os.path.join(SCRIPTS, d)
        if os.path.isdir(p) and not os.listdir(p):
            os.rmdir(p)

    counts = {g: len(buckets.get(g, [])) for g, _, _ in GROUPS}
    lines = ['# 脚本索引（scripts/）', '',
             f'> 共 {len(files)} 个 `.sh`，按用途分 {sum(1 for c in counts.values() if c)} 组。',
             '> 这些是研究过程中的一次性历史脚本，命名即用途。', '',
             '| 分组 | 用途 | 数量 |', '| --- | --- | --- |']
    for g, desc, _ in GROUPS:
        lines.append(f'| [{g}/]({g}/) | {desc} | {counts[g]} |')
    lines.append('')
    for g, desc, _ in GROUPS:
        items = sorted(f for f, _ in buckets.get(g, []))
        if not items:
            continue
        lines.append(f'## {g} — {desc}（{len(items)} 个）')
        lines.append('')
        lines.append('```')
        lines += items[:50]
        if len(items) > 50:
            lines.append(f'... 还有 {len(items) - 50} 个')
        lines.append('```')
        lines.append('')
    open(os.path.join(SCRIPTS, 'INDEX.md'), 'w', encoding='utf-8').write('\n'.join(lines))

    for g, desc, _ in GROUPS:
        print(f'  {g:12s} {counts[g]:4d}  {desc}')


if __name__ == '__main__':
    main()
