#!/usr/bin/env python3
"""解析 iPad 4 DeviceTree，打印节点名与 nand/fmi 相关属性"""
import struct, sys
sys.path.insert(0, '/mnt/e/iOS/iboot-build/tools')
from dtparse import parse_node

path = '/home/dev/ipsw/ipad4/DeviceTree.bin'
d = open(path, 'rb').read()
root, used = parse_node(d, 0, len(d))
print(f'parsed {used}/{len(d)} bytes')

KEYS = ('name', 'compatible', 'reg', 'interrupts', '#page-bytes', 'page-bits',
        '#block-pages', 'logical-page-size', 'ppn-ftl-ver', 'ce-s',
        'valid-meta-per-logical-page', 'dbg-chipids', 'ppn-spec-version',
        'ppn-features', 'clock-gates')

def name_of(n):
    v = n.prop('name')
    return v.split(b'\0')[0].decode('latin1') if v else '?'

count = 0
def walk(node, depth=0, path=''):
    global count
    nm = name_of(node)
    p = f'{path}/{nm}' if path else nm
    txt = []
    for k in KEYS:
        if k == 'name':
            continue
        v = node.prop(k)
        if v is not None:
            if len(v) == 4:
                txt.append(f'{k}={struct.unpack("<I", v)[0]}')
            else:
                s = v.split(b'\0')[0]
                try:
                    txt.append(f'{k}="{s.decode("latin1")}"')
                except Exception:
                    txt.append(f'{k}[{len(v)}]')
    if txt:
        print(f'{"  "*depth}{nm}: ' + '  '.join(txt))
        count += 1
    for c in node.children:
        walk(c, depth+1, p)

walk(root)
print('有属性的节点数:', count)
