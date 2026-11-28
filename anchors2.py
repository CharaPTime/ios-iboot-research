#!/usr/bin/env python3
"""
anchors2: 从源码对象反推 (源码函数 -> 镜像 VA) 锚点。

相比 source-str-relocs.py，这里补齐了 **字面量池**：
  Thumb/ARM 里字符串地址往往不在函数体里直接重定位，而是
  `ldr rX, [pc, #imm]` 指向函数末尾/段落末尾的池子，池子里的 4 字节才带 R_ARM_ABS32 重定位。
  所以：重定位偏移 = 池子地址 -> 反查"是哪条 ldr 指令引用它" -> 那条指令所属函数才是引用者。

输出 CSV: function, object, string, image_func_va, votes
"""
import csv, os, re, subprocess, sys
from collections import defaultdict

OBJDUMP = "arm-none-eabi-objdump"
insn_re = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f ]+?)\s{2,}([a-z][a-z0-9\.]*)\s*(.*)$")
sym_re = re.compile(r"^([0-9a-f]+) <([^>]+)>:$")
LDR_PC = re.compile(r"^(ldr|ldr\.w)\s+(r\d+|r1[0-5]|ip|sb|sl),\s*\[pc,\s*#?(-?0x[0-9a-f]+|-?\d+)\]", re.I)


def readelf(args):
    return subprocess.run(['arm-none-eabi-readelf', '-W'] + args,
                          capture_output=True, text=True).stdout


def sections(path):
    secs = {}
    for line in readelf(['-S', path]).splitlines():
        m = re.match(r'\s*\[\s*\d+\]\s+(\S+)\s+(\S+)\s+([0-9a-f]+)\s+([0-9a-f]+)\s+([0-9a-f]+)', line)
        if m:
            name, typ, addr, off, size = m.groups()
            secs[name] = (int(off, 16), int(size, 16))
    return secs


def funcsyms(path):
    out = []
    for line in readelf(['-s', path]).splitlines():
        f = line.split()
        if len(f) >= 8 and f[3] == 'FUNC':
            try:
                out.append((f[7], int(f[1], 16), int(f[2], 16)))
            except ValueError:
                pass
    return out


def relocs(path):
    """只取 .rel.text*，返回 (offset_in_text, section_symbol, addend)"""
    out, cur = [], None
    for line in readelf(['-r', path]).splitlines():
        m = re.match(r"Relocation section '([^']+)'", line)
        if m:
            cur = m.group(1)
            continue
        if not (cur or '').startswith('.rel.text'):
            continue
        f = line.split()
        if len(f) >= 5 and re.match(r'^[0-9a-f]{8,}$', f[0]) and f[2].startswith('R_ARM'):
            addend = 0
            if len(f) >= 6:
                try:
                    addend = int(f[5], 0)
                except ValueError:
                    pass
            out.append((int(f[0], 16), f[4], addend))
    return out


def cstr(buf, off):
    if off >= len(buf):
        return None
    end = buf.find(b'\0', off)
    if end < 0:
        end = len(buf)
    s = buf[off:end]
    if 8 <= len(s) <= 120 and all(32 <= c < 127 for c in s):
        return s.decode('latin1')
    return None


def pool_refs(path):
    """池地址 -> 引用它的指令地址"""
    out = subprocess.run([OBJDUMP, '-d', path], capture_output=True, text=True).stdout
    m = {}
    for line in out.splitlines():
        mi = insn_re.match(line)
        if not mi:
            continue
        addr = int(mi.group(1), 16)
        full = mi.group(3) + ' ' + mi.group(4)
        lm = LDR_PC.match(full.strip())
        if lm:
            imm = int(lm.group(3), 0)
            # Thumb: align(addr,4)+4 + imm ; ARM: addr+8+imm  —— 两种都算一遍
            cands = {((addr + 4) & ~3) + imm, addr + 8 + imm}
            for c in cands:
                m.setdefault(c, []).append(addr)
    return m


def image_strings(blob):
    res = {}
    for m in re.finditer(rb'[\x20-\x7e]{8,}', blob):
        res.setdefault(m.group().decode('latin1'), m.start())
    return res


def prologue_before(blob, pos, window=0x1200):
    lo = max(0, pos - window)
    for i in range(pos, lo, -2):
        if i % 2:
            continue
        w = blob[i:i + 4]
        if len(w) < 4:
            break
        if i % 4 == 0 and w[2] == 0x2d and w[3] == 0xe9 and (w[1] & 0xf0) == 0x40:
            return i
        if w[0] == 0x2d and w[1] == 0xe9 and (w[3] & 0xf0) == 0x40:
            return i
        if w[1] == 0xb5:
            return i
    return None


def main():
    objdir, image, text_base, out_csv = sys.argv[1], sys.argv[2], int(sys.argv[3], 0), sys.argv[4]
    blob = open(image, 'rb').read()
    istr = image_strings(blob)

    # 1) 源码侧：函数 -> 字符串集合
    fn_strings = defaultdict(set)
    fn_obj = {}
    for obj in sorted(__import__('glob').glob(os.path.join(objdir, '**', '*.o'), recursive=True)):
        secs = sections(obj)
        buf = open(obj, 'rb').read()
        funcs = funcsyms(obj)
        if not funcs:
            continue
        pools = pool_refs(obj)
        for off, sym, addend in relocs(obj):
            sec = secs.get(sym)
            if not sec:
                continue
            s = cstr(buf, sec[0] + addend)
            if not s:
                continue
            # 谁引用了这个池子？
            for insn_addr in pools.get(off, []):
                for name, val, size in funcs:
                    if val <= insn_addr < val + size:
                        fn_strings[name].add(s)
                        fn_obj[name] = os.path.basename(obj)[:-2]
                        break

    # 2) 字符串 -> 引用它的源码函数数（用于唯一性判断）
    str_owners = defaultdict(set)
    for fn, ss in fn_strings.items():
        for s in ss:
            str_owners[s].add(fn)

    # 3) 镜像侧：字符串 -> 函数 VA
    rows = []
    for fn, ss in sorted(fn_strings.items()):
        votes = defaultdict(int)
        for s in ss:
            if str_owners[s] != {fn} or s not in istr:
                continue
            va = text_base + istr[s]
            needle = va.to_bytes(4, 'little')
            pos, start = [], 0
            while True:
                i = blob.find(needle, start)
                if i < 0:
                    break
                pos.append(i)
                start = i + 1
            for p in pos[:2]:
                f0 = prologue_before(blob, p)
                if f0 is not None:
                    votes[f0] += 1
        if votes:
            f0, v = max(votes.items(), key=lambda kv: kv[1])
            rows.append([fn, fn_obj.get(fn, '?'), hex(text_base + f0), v])

    with open(out_csv, 'w', newline='') as f:
        w = csv.writer(f)
        w.writerow(['function', 'object', 'func_va', 'votes'])
        w.writerows(rows)
    print(f'anchors: {len(rows)} -> {out_csv}')


if __name__ == '__main__':
    main()
