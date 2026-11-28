#!/usr/bin/env python3
"""
source-str-relocs: 从 .o 里还原「每个函数引用了哪些字符串」。
用于把镜像里的字符串锚点反推成 (源码函数 -> 镜像地址) 的锚点。

做法：readelf -sW 拿函数范围，readelf -rW 拿 .rel.text 的每个重定位
（符号是 .rodata.str1.1 之类的节 + addend），再把 addend 映射到该节的字节内容。
"""
import glob, json, os, re, struct, subprocess, sys

def readelf(args):
    return subprocess.run(['arm-none-eabi-readelf', '-W'] + args, capture_output=True, text=True).stdout

def sections(path):
    out = readelf(['-S', path])
    secs = {}
    for line in out.splitlines():
        m = re.match(r'\s*\[\s*\d+\]\s+(\S+)\s+(\S+)\s+([0-9a-f]+)\s+([0-9a-f]+)\s+([0-9a-f]+)', line)
        if m:
            name, typ, addr, off, size = m.groups()
            secs[name] = (int(off, 16), int(size, 16))
    return secs

def data(path):
    return open(path, 'rb').read()

def cstr(buf, off):
    end = buf.find(b'\0', off)
    if end < 0:
        end = len(buf)
    s = buf[off:end]
    return s if 8 <= len(s) <= 120 and all(32 <= c < 127 for c in s) else None

def symbols(path):
    out = readelf(['-s', path])
    funcs = []
    for line in out.splitlines():
        f = line.split()
        if len(f) >= 8 and f[3] == 'FUNC':
            try:
                val = int(f[1], 16); size = int(f[2], 16)
            except ValueError:
                continue
            if size:
                funcs.append((f[7], val, size))
    return funcs

def relocs(path):
    out = readelf(['-r', path])
    res = []
    cursec = None
    for line in out.splitlines():
        m = re.match(r"Relocation section '([^']+)'", line)
        if m:
            cursec = m.group(1)
            continue
        if not (cursec or '').startswith('.rel.text'):
            continue
        f = line.split()
        if len(f) >= 5 and re.match(r'^[0-9a-f]{8}$', f[0]) and f[2].startswith('R_ARM'):
            off = int(f[0], 16)
            sym = f[4]
            addend = 0
            if len(f) >= 6:
                try:
                    addend = int(f[5], 0)
                except ValueError:
                    addend = 0
            res.append((off, sym, addend))
    return res

def main():
    objdir, out_json = sys.argv[1], sys.argv[2]
    result = {}
    for obj in sorted(glob.glob(os.path.join(objdir, '**', '*.o'), recursive=True)):
        secs = sections(obj)
        buf = data(obj)
        funcs = symbols(obj)
        if not funcs:
            continue
        for off, sym, addend in relocs(obj):
            sec = secs.get(sym)
            if not sec:
                continue
            s = cstr(buf, sec[0] + addend)
            if not s:
                continue
            # 找到包含该重定位偏移的函数（.text 内的 offset）
            for name, val, size in funcs:
                if val <= off < val + size:
                    result.setdefault(name, set()).add(s.decode('latin1'))
                    break
    result = {k: sorted(v) for k, v in result.items()}
    json.dump(result, open(out_json, 'w'), indent=1)
    print(f'functions with string refs: {len(result)}  -> {out_json}')
    # 预览
    for k in list(result)[:5]:
        print(' ', k, '->', result[k][:3])

if __name__ == '__main__':
    main()
