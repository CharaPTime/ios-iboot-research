#!/usr/bin/env python3
"""重新划分 scripts/ 的分组：从现有子目录全部收拢后按新规则重分。"""
import os, re, shutil, collections

ROOT = '/mnt/e/iOS/iboot-build'
SCRIPTS = os.path.join(ROOT, 'scripts')

GROUPS = [
    ('qemu-run', '启动 QEMU 跑固件', [
        r'^qemu-run', r'^qemu-combo', r'^qemu-ipad', r'^qemu-real', r'^qemu-dsim',
        r'^qemu-clcd', r'^qemu-fmi', r'^qemu-safe', r'^qemu-field', r'^qemu-entry',
        r'^qemu-fake', r'^qemu-cave', r'^qemu-lk', r'^qemu-rb', r'^qemu-syscfg',
        r'^qemu-nand', r'^qemu-nosig', r'^qemu-reg', r'^qemu-step', r'^qemu-orig',
        r'^qemu-int', r'^qemu-fault', r'^qemu-arm', r'^qemu-fb', r'^qemu-try',
        r'^qemu-aic', r'^qemu-add', r'^qemu-pmgr', r'^qemu-make', r'^qemu-',
    ]),
    ('gdb', 'gdb 调试', [r'^gdb-', r'^qemu-gdb-']),
    ('ghidra', 'Ghidra 逆向分析', [r'^ghidra-']),
    ('freeiboot', 'FreeiBoot 编译与调试', [r'^freeiboot-']),
    ('ipad4', 'iPad 4 专项实验', [r'^ipad4-', r'^ipad34-']),
    ('patch', '打补丁 / 修镜像', [r'^patch-', r'^apply-', r'^fix-', r'^qemu-patch', r'^qemu-nop', r'^qemu-bss']),
    ('analyze', '静态分析 / 反汇编 / 定位', [
        r'^disasm-', r'^find-', r'^sym', r'^read-', r'^decode-', r'^check-', r'^resolve-',
        r'^scan-', r'^trace', r'^show-', r'^cmp-', r'^ident-', r'^compare-', r'^analyze-',
        r'^dump-', r'^size-', r'^match-', r'^dbg-',
    ]),
    ('fetch', '下载 / 抓密钥 / 查 wiki', [
        r'^dl-', r'^fetch-', r'^probe-', r'^install-', r'^keys-', r'^cdx-', r'^wiki-',
        r'^applewiki-', r'^wayback-', r'^phase', r'^proxy-', r'^net-', r'^download-',
    ]),
    ('build', '构建 / 生成 / 打包', [
        r'^build-', r'^make-', r'^gen-', r'^verify-', r'^consolidate', r'^finalize-',
        r'^save-', r'^pack-', r'^audit-', r'^collect-', r'^reclass', r'^organize-',
    ]),
    ('device', '真机（SSH / ioreg / 线程）', [r'^ipad-', r'^device-', r'^ssh-', r'^pmd3-']),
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
    # 1) 收拢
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

    # 2) 清空旧目录后重放
    for d in os.listdir(SCRIPTS):
        p = os.path.join(SCRIPTS, d)
        if os.path.isdir(p):
            shutil.rmtree(p)

    lines = ['# 脚本索引（scripts/）', '',
             f'> 共 {len(files)} 个 `.sh`，按用途分 {len(buckets)} 组。',
             '> 这些是研究过程中的一次性历史脚本，命名即用途。', '',
             '| 分组 | 用途 | 数量 |', '| --- | --- | --- |']
    counts = {g: len(buckets.get(g, [])) for g, _, _ in GROUPS}
    for g, desc, _ in GROUPS:
        lines.append(f'| [{g}/]({g}/) | {desc} | {counts[g]} |')
    lines.append('')

    for g, desc, _ in GROUPS:
        items = sorted(buckets.get(g, []))
        if not items:
            continue
        d = os.path.join(SCRIPTS, g)
        os.makedirs(d, exist_ok=True)
        for f, path in items:
            shutil.move(path, os.path.join(d, f))
        lines.append(f'## {g} — {desc}（{len(items)} 个）')
        lines.append('')
        lines.append('```')
        lines += [f for f, _ in items[:50]]
        if len(items) > 50:
            lines.append(f'... 还有 {len(items) - 50} 个')
        lines.append('```')
        lines.append('')
        print(f'  {g:12s} {len(items)}')

    open(os.path.join(SCRIPTS, 'INDEX.md'), 'w', encoding='utf-8').write('\n'.join(lines))
    print('已重写 scripts/INDEX.md')


if __name__ == '__main__':
    main()
