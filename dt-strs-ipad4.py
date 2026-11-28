#!/usr/bin/env python3
"""看 iPad 4 DeviceTree 里 nand/fmi/ppn 附近的字符串与结构"""
P = '/home/dev/ipsw/ipad4/DeviceTree.bin'
d = open(P, 'rb').read()

print('前 32 字节:', d[:32].hex(' '))
print('FDT magic 0xd00dfeed:', d.find(bytes.fromhex('d00dfeed')))
print()

def dump_str_region(start, length=0x120):
    seg = d[start:start+length]
    out = []
    cur = []
    for c in seg:
        if 32 <= c < 127:
            cur.append(chr(c))
        else:
            if len(cur) >= 3:
                out.append(''.join(cur))
            cur = []
    if len(cur) >= 3:
        out.append(''.join(cur))
    return out

for start in (0x59c0, 0x5f40, 0x60b0, 0x6190, 0x6330):
    print(f'== 0x{start:x} 附近的字符串 ==')
    for s in dump_str_region(start)[:14]:
        print('   ', s)
    print()
