#!/usr/bin/env python3
"""
把 117 篇零散 md 合并成 8 篇主题文档（docs/），原文件移到 _archive/（gitignore）。
生成 docs/ 后会自动更新 README 里的索引。
"""
import os, re, shutil

ROOT = '/mnt/e/iOS/iboot-build'
DOCS = os.path.join(ROOT, 'docs')
ARCH = os.path.join(ROOT, '_archive')

GROUPS = [
    ('01-source-and-build.md', '源码、构建与符号恢复', [
        r'^iboot-源码导读', r'^WSL构建报告', r'^符号恢复与测试报告', r'^iOS9\.0-',
        r'^解密与符号化流水线', r'^逆向工具链与分析总览', r'^shape匹配实验结果',
        r'^链接顺序对齐报告', r'^Ghidra装好与NAND路径',
    ]),
    ('02-qemu-and-devices.md', 'QEMU 机器、设备模型与假 NAND', [
        r'^QEMU-', r'^I2C状态机', r'^中断向量修正', r'^除零定位MIU', r'^补丁静默失败',
        r'^PLL值推进', r'^FMI基址修正', r'^最小NAND第一步', r'^NAND上下文为NULL',
        r'^假NAND', r'^双NAND设备打通', r'^假blockdev', r'^字段类型实验',
        r'^安全桩测试', r'^DSIM', r'^CLCD之后', r'^关机', r'^0x3FA00004',
        r'^方案A-没有UART', r'^方案B生效', r'^方案X', r'^方法C', r'^cave挪位成功',
        r'^条目字段验证',
    ]),
    ('03-h2fmi.md', 'h2fmi NAND 控制器专题', [
        r'^sequencer', r'^h2fmi', r'^对照实验-一切卡在h2fmi',
    ]),
    ('04-ipad4.md', 'iPad 4（A6X）专题', [
        r'^iPad4', r'^本轮-时钟门控读回', r'^条目布局还原',
    ]),
    ('05-real-device.md', '真机数据与参数', [
        r'^设备已识别', r'^真机',
    ]),
    ('06-reference-projects.md', '参考项目（FreeiBoot / Un1box / iPad 1 实验）', [
        r'^FreeiBoot', r'^Un1box', r'^iPad1-', r'^追0x4F45FDD0', r'^追到0x5F0',
    ]),
    ('07-data-structures.md', '逆向出的数据结构', [
        r'^syscfg', r'^NAND签名页生成器',
    ]),
    ('08-summary-and-limits.md', '阶段总结、失败记录与边界', [
        r'^项目', r'^止步点说明', r'^真实假NAND实验结果', r'^假NAND数据格式',
        r'^假NAND-收尾', r'^假NAND-阶段总结', r'^假NAND-设计', r'^假NAND-定位进展',
        r'^假NAND-bss', r'^假NAND-nand0',
    ]),
]

KEEP_IN_ROOT = {'README.md', 'README.en.md', 'PUSH.md', 'SPONSOR.md',
                'THIRD_PARTY.md', 'GITHUB-STUDIO-登录步骤.md'}


def group_of(name):
    for out, title, pats in GROUPS:
        for p in pats:
            if re.search(p, name):
                return out, title
    return None, None


def main():
    os.makedirs(DOCS, exist_ok=True)
    os.makedirs(ARCH, exist_ok=True)

    buckets = {g[0]: [] for g in GROUPS}
    leftover = []

    for f in sorted(os.listdir(ROOT)):
        if not f.endswith('.md') or f in KEEP_IN_ROOT:
            continue
        out, _ = group_of(f)
        if out:
            buckets[out].append(f)
        else:
            leftover.append(f)

    print(f'待合并 {sum(len(v) for v in buckets.values())} 篇，未归类 {len(leftover)} 篇')

    for out, title, _ in GROUPS:
        files = buckets[out]
        parts = [f'# {title}\n\n> 本篇由 {len(files)} 篇分析文档合并而成，'
                 f'每节标题保留原文件名，便于与脚本对应。\n']
        for f in files:
            body = open(os.path.join(ROOT, f), encoding='utf-8', errors='replace').read()
            body = re.sub(r'^#\s+', '## ', body, flags=re.M)
            parts.append(f'\n---\n\n<!-- 原文件: {f} -->\n{body}\n')
        open(os.path.join(DOCS, out), 'w', encoding='utf-8').write(''.join(parts))
        print(f'  {out}: {len(files)} 篇')

    # 移走原文件
    moved = 0
    for out in buckets:
        for f in buckets[out]:
            shutil.move(os.path.join(ROOT, f), os.path.join(ARCH, f))
            moved += 1
    for f in leftover:
        shutil.move(os.path.join(ROOT, f), os.path.join(ARCH, f))
        moved += 1
    print(f'共移动 {moved} 篇到 _archive/')


if __name__ == '__main__':
    main()
