#!/usr/bin/env python3
"""打印 nand 节点里那些属性的原始字节（怀疑是 syscfg 占位符）"""
import struct, sys
sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')
from dtparse import parse_node

d = open('/home/dev/ipsw/ipad4/DeviceTree.bin', 'rb').read()
root, _ = parse_node(d, 0, len(d))

def name_of(n):
    v = n.prop('name')
    return v.split(b'\0')[0].decode('latin1') if v else '?'

target = None
def walk(n):
    global target
    if name_of(n) == 'disk' and n.prop('compatible') == b'nand\0':
        target = n
    for c in n.children:
        walk(c)
walk(root)

if target is None:
    print('没找到 disk(nand) 节点')
    sys.exit(1)

print('== disk(nand) 节点的全部属性 ==')
for k, v in target.props:
    raw = v
    s = raw.split(b'\0')[0]
    printable = all(32 <= c < 127 for c in s) and len(s) > 0
    if len(raw) == 4:
        print(f'  {k:32s} u32={struct.unpack("<I", raw)[0]:<10} raw={raw.hex()}')
    elif printable:
        print(f'  {k:32s} str="{s.decode("latin1")}"  raw={raw.hex()}')
    else:
        print(f'  {k:32s} [{len(raw)}] raw={raw.hex()}')
