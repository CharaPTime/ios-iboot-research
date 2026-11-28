#!/usr/bin/env python3
"""从 ioreg 导出里提取 iPad 4 NAND 控制器的完整参数（含时序）"""
import re, json

P = '/mnt/e/iOS/iboot-build/ipad34-dump/ioreg_dt.txt'
txt = open(P, encoding='latin1').read()

# 找 controllers 行
m = re.search(r'"controllers" = \((.*)\)\s*$', txt, re.M)
if not m:
    # 可能跨行，退而求其次：抓包含 tRC 的那一段
    i = txt.find('"controllers"')
    seg = txt[i:i+4000]
else:
    seg = m.group(0)

# 抓所有 key=value
pairs = re.findall(r'"([a-zA-Z0-9#_\-]+)"\s*=\s*(\{[^}]*\}|<[^>]*>|"[^"]*"|Yes|No|-?\d+)', seg)
print(f'找到 {len(pairs)} 个键值对（前 40 个）：')
for k, v in pairs[:40]:
    vs = v if len(v) < 60 else v[:57] + '...'
    print(f'  {k:32s} = {vs}')

# 只挑时序相关的存一份
timing = {k: v for k, v in pairs if re.match(r't[A-Z]', k) or 'queue' in k or 'block' in k or 'page' in k}
open('/mnt/e/iOS/iboot-build/ipad34-dump/nand_timing.json', 'w').write(json.dumps(timing, indent=2))
print()
print(f'时序/队列参数已存到 nand_timing.json（{len(timing)} 项）')
