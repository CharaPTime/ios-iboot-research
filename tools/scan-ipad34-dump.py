#!/usr/bin/env python3
"""在 iPad 4 的 64MB dump 里找结构与签名"""
P = '/mnt/e/iOS/iboot-build/ipad34-dump/first64m.img'
d = open(P, 'rb').read()

sigs = {
    'GPT (EFI PART)': b'EFI PART',
    'HFS+':           b'H+',
    'HFSX':           b'HX',
    'img3 (3gmI)':    b'3gmI',
    'NAND sig C11':   b'C11',
    'ndrG':           b'ndrG',
    'Apple_Boot':     b'Apple_Boot',
    'koly':           b'koly',
}
for name, s in sigs.items():
    hits = []
    start = 0
    while True:
        i = d.find(s, start)
        if i < 0:
            break
        hits.append(i)
        start = i + 1
        if len(hits) >= 6:
            break
    print(f'{name:16s}: ' + (', '.join(hex(h) for h in hits) if hits else '未找到'))

print()
i = d.find(b'C11')
if i >= 0:
    print(f'== 0x{i:x} 附近 64 字节 ==')
    print(d[max(0,i-32):i+64].hex(' '))
    print('ASCII:', ''.join(chr(c) if 32 <= c < 127 else '.' for c in d[max(0,i-32):i+64]))
