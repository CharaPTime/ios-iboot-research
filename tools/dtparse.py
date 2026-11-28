#!/usr/bin/env python3
"""
Apple DeviceTree 解析器（按 iBoot 的 lib/devicetree/devicetree.c 的格式）：
  node:  u32 nprops ; u32 nchildren
         nprops × { char name[32] ; u32 size ; data[size] 4 字节对齐 }
         nchildren × node(递归)
"""
import struct, sys

def align4(n):
    return (n + 3) & ~3

class Node:
    def __init__(self, name=''):
        self.name = name
        self.props = []      # (name, bytes)
        self.children = []

    def prop(self, name):
        for n, v in self.props:
            if n == name:
                return v
        return None

    def find(self, path):
        cur = self
        for part in [p for p in path.split('/') if p]:
            nxt = None
            for c in cur.children:
                if c.name == part:
                    nxt = c
                    break
            if nxt is None:
                return None
            cur = nxt
        return cur

def parse_node(d, off, end):
    if off + 8 > end:
        raise ValueError('node header out of range')
    nprops, nchildren = struct.unpack_from('<II', d, off)
    off += 8
    node = Node()
    for _ in range(nprops):
        if off + 36 > end:
            raise ValueError('prop header out of range')
        name = d[off:off+32].split(b'\0')[0].decode('latin1')
        size = struct.unpack_from('<I', d, off+32)[0]
        off += 36
        data = d[off:off+size]
        off += align4(size)
        node.props.append((name, data))
    for _ in range(nchildren):
        child, off = parse_node(d, off, end)
        node.children.append(child)
    return node, off

def u32(b):
    return struct.unpack('<I', b[:4])[0] if b and len(b) >= 4 else None

def show(node, depth=0, maxdepth=6, filt=None):
    pad = '  ' * depth
    line = f'{pad}{node.name or "<root>"}'
    if filt:
        for n, v in node.props:
            if filt in n:
                line += f'  [{n}={v.hex()}]'
    print(line)
    if depth >= maxdepth:
        return
    for c in node.children:
        show(c, depth+1, maxdepth, filt)

if __name__ == '__main__':
    path = sys.argv[1] if len(sys.argv) > 1 else '/home/dev/ipsw/ipad4/DeviceTree.bin'
    d = open(path, 'rb').read()
    root, used = parse_node(d, 0, len(d))
    print(f'parsed: {used} / {len(d)} bytes')
    print(f'root: {len(root.props)} props, {len(root.children)} children')
    print()
    show(root, maxdepth=3)
