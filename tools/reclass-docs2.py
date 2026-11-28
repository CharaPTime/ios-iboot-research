#!/usr/bin/env python3
"""补上遗漏的 5 篇，重新生成 docs（在 reclass-docs 基础上加规则）"""
import os, re

ROOT = '/mnt/e/iOS/iboot-build'
ARCH = os.path.join(ROOT, '_archive')
DOCS = os.path.join(ROOT, 'docs')

GROUPS = [
    ('01-source-build-symbols.md', '源码、构建与符号恢复', [
        r'^iboot-源码导读', r'^WSL构建报告', r'^iOS9\.0-', r'^符号恢复',
        r'^解密与符号化流水线', r'^逆向工具链', r'^shape匹配', r'^链接顺序对齐',
        r'^Ghidra装好', r'^iBoot32Patcher', r'^固件',
    ]),
    ('02-qemu-machines.md', 'QEMU 机器与设备模型', [
        r'^QEMU', r'^I2C状态机', r'^PLL值', r'^除零定位MIU', r'^中断向量修正',
        r'^补丁静默失败', r'^FMI基址修正', r'^0x3FA00004', r'^DSIM', r'^CLCD之后',
        r'^关机', r'^方案A-没有UART', r'^方案B生效', r'^方案X', r'^方法C',
        r'^cave挪位成功', r'^字段类型实验', r'^安全桩测试',
    ]),
    ('03-nand-fake-blockdev.md', 'NAND 假设备与假 blockdev', [
        r'^最小NAND第一步', r'^NAND上下文', r'^假NAND', r'^双NAND设备打通',
        r'^假blockdev', r'^条目字段验证',
    ]),
    ('04-h2fmi.md', 'h2fmi NAND 控制器', [r'^sequencer', r'^h2fmi', r'^对照实验']),
    ('05-ipad4.md', 'iPad 4（A6X）', [r'^iPad4', r'^本轮-时钟门控', r'^条目布局还原']),
    ('06-real-device.md', '真机数据与参数', [r'^设备已识别', r'^真机']),
    ('07-data-structures.md', '逆向出的数据结构', [r'^syscfg', r'^NAND签名页生成器']),
    ('08-reference-projects.md', '参考项目与 FreeiBoot 实操',
     [r'^FreeiBoot', r'^Un1box', r'^iPad1-', r'^追']),
    ('09-summary-and-limits.md', '总结、失败记录与边界',
     [r'^项目', r'^止步点', r'^真实假NAND实验结果']),
]

SKIP = {'PUSH.md', 'GITHUB-STUDIO-登录步骤.md', '仓库体检与优化建议.md',
        'GitHub上传完成.md', 'SPONSOR.md', 'README.md', 'README.en.md', 'THIRD_PARTY.md'}


def main():
    if os.path.isdir(DOCS):
        for f in os.listdir(DOCS):
            os.remove(os.path.join(DOCS, f))
    os.makedirs(DOCS, exist_ok=True)

    pool = [f for f in sorted(os.listdir(ARCH)) if f.endswith('.md') and f not in SKIP]
    buckets, used = {g[0]: [] for g in GROUPS}, set()
    for f in pool:
        for g, _t, pats in GROUPS:
            if any(re.search(p, f) for p in pats):
                buckets[g].append(f)
                used.add(f)
                break
    leftover = [f for f in pool if f not in used]
    print(f'候选 {len(pool)} 篇，未归类 {len(leftover)}: {leftover}')

    total = 0
    for g, title, _ in GROUPS:
        files = sorted(buckets[g])
        parts = [f'# {title}\n\n> 由 {len(files)} 篇原始笔记合并而成；每节标题保留原文件名。\n']
        for f in files:
            body = open(os.path.join(ARCH, f), encoding='utf-8', errors='replace').read()
            body = re.sub(r'^#\s+', '## ', body, flags=re.M)
            parts.append(f'\n---\n\n<!-- {f} -->\n{body}\n')
        text = ''.join(parts)
        open(os.path.join(DOCS, g), 'w', encoding='utf-8').write(text)
        lines = text.count('\n')
        total += lines
        print(f'  {g:34s} {len(files):3d} 篇  {lines:5d} 行')


if __name__ == '__main__':
    main()
