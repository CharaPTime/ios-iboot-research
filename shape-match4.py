#!/usr/bin/env python3
"""
shape-match v4 —— 修正 v1~v3 的根本问题：

v3 里 boot_set_stage 明明在 0x908（k-gram 精确命中 1.00），shape 却对不上，原因是
   源码侧 objdump 把分支目标打印成 "bl 0 <symbol>"（-> L）
   镜像侧（无符号）打印成 "bl 0x..."（-> I）
于是 bl/cbnz 的形状串不一致。

v4 的归一规则：
  * bl / blx            -> "bl"        （忽略目标类型）
  * b / b<cond> / cbz / cbnz -> "br"    （条件分支再细分 R/T）
  * push/pop/ldm/stm    -> "mem:list"  （寄存器列表差异不算差异）
  * ldr/str 家族        -> "mem:<寻址形态>"（有立即数偏移 / 只有基址 / 写回）
  * mov/cmp/alu/mul     -> 家族 + 操作数类型串（R/I）
  * vfp                 -> "vfp"
"""
import csv, os, re, subprocess, sys
from collections import Counter, defaultdict

OBJDUMP = "arm-none-eabi-objdump"
insn_re = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f ]+?)\s{2,}([a-z][a-z0-9\.]*)\s*(.*)$")
sym_re = re.compile(r"^([0-9a-f]+) <([^>]+)>:$")
MAX_POSTINGS = 60

COND = ("eq", "ne", "cs", "hs", "cc", "lo", "mi", "pl", "vs", "vc",
        "hi", "ls", "ge", "lt", "gt", "le", "al")

LOADSTORE = ("ldr", "str", "ldrb", "strb", "ldrh", "strh", "ldrsb", "ldrsh",
             "ldrex", "strex", "ldrd", "strd", "ldrt", "strt")
MULTI = ("push", "pop", "ldm", "stm", "ldmia", "stmia", "ldmdb", "stmdb")
MOVE = ("mov", "movs", "movw", "movt", "mvn", "mvns")
CMPX = ("cmp", "cmn", "tst", "teq")
ALU = ("add", "adds", "sub", "subs", "rsb", "adc", "sbc", "and", "ands", "orr",
       "orrs", "eor", "bic", "orn", "lsl", "lsls", "lsr", "lsrs", "asr", "asrs",
       "ror", "rors", "neg")
MUL = ("mul", "muls", "mla", "mls", "umull", "smull", "umlal", "smlal", "sdiv", "udiv")


def strip_width(m):
    for s in (".w", ".n"):
        if m.endswith(s):
            return m[:-len(s)]
    return m


def base_of(m):
    b = re.split(r"[^a-z]", strip_width(m))[0]
    if b in COND and len(b) == 2:
        return "b"
    for c in COND:
        if b.endswith(c) and len(b) > len(c):
            cand = b[:-len(c)]
            if cand in ("b", "bl", "blx", "bx", "cbz", "cbnz"):
                return cand
            return cand
    return b


def op_types(ops):
    t = []
    for part in re.split(r",(?![^\[]*\])", ops or ""):
        p = part.strip()
        if not p:
            continue
        if p.startswith("["):
            t.append("M")
        elif re.match(r"^[#=]", p) or re.match(r"^-?0x[0-9a-f]+$", p) or re.match(r"^-?\d+$", p):
            t.append("I")
        elif re.match(r"^(r\d+|sp|lr|pc|ip|fp|sb|sl|r1[0-5])$", p):
            t.append("R")
        else:
            t.append("T")          # 标签/符号/其它
    return t


def shape(mnem, ops):
    m = strip_width(mnem.lower())
    b = base_of(m)
    if b in ("bl", "blx"):
        return "bl"
    if b in ("b", "bx", "cbz", "cbnz"):
        t = op_types(ops)
        return "br:R" if t and t[0] == "R" else "br"
    if b in MULTI:
        return "mem:list"
    if b in LOADSTORE:
        o = ops or ""
        if "[" not in o:
            return "mem:x"
        inner = o[o.index("["):]
        if "!" in inner:
            return "mem:wb"
        if re.search(r"#|0x[0-9a-f]+", inner):
            return "mem:off"
        return "mem:base"
    if b in MOVE:
        return "mov:" + ",".join(op_types(ops))
    if b in CMPX:
        return "cmp:" + ",".join(op_types(ops))
    if b in ALU:
        t = op_types(ops)
        # 只保留 寄存器数 + 是否有立即数
        return "alu:%d%s" % (t.count("R"), "I" if "I" in t else "")
    if b in MUL:
        return "mul:%d" % op_types(ops).count("R")
    if b.startswith("v") and len(b) > 2:
        return "vfp"
    return b + ":" + ",".join(op_types(ops))


def target(binary, mode, start):
    cmd = [OBJDUMP, "-D", "-b", "binary", "-m", "arm"]
    if mode == "thumb":
        cmd += ["-M", "force-thumb"]
    if start:
        cmd += ["--start-address=0x%x" % start]
    out = subprocess.run(cmd + [binary], capture_output=True, text=True).stdout
    shp, mns, addrs = [], [], []
    for line in out.splitlines():
        m = insn_re.match(line)
        if m:
            shp.append(shape(m.group(3), m.group(4)))
            mns.append(strip_width(m.group(3).lower()))
            addrs.append(int(m.group(1), 16))
    return shp, mns, addrs


def sources(objdir):
    for root, _, files in os.walk(objdir):
        for f in sorted(files):
            if not f.endswith(".o"):
                continue
            path = os.path.join(root, f)
            out = subprocess.run([OBJDUMP, "-d", path], capture_output=True, text=True).stdout
            cur, shp, mns = None, [], []
            for line in out.splitlines():
                mm = sym_re.match(line.strip())
                if mm:
                    if cur and len(shp) >= 10:
                        yield cur, path, shp, mns
                    cur, shp, mns = mm.group(2), [], []
                    continue
                mi = insn_re.match(line)
                if mi:
                    shp.append(shape(mi.group(3), mi.group(4)))
                    mns.append(strip_width(mi.group(3).lower()))
            if cur and len(shp) >= 10:
                yield cur, path, shp, mns


def main():
    binary, mode, objdir, out_csv = sys.argv[1:5]
    text_base = int(sys.argv[5], 0) if len(sys.argv) > 5 else 0x9FF00000
    start = int(sys.argv[6], 0) if len(sys.argv) > 6 else 0
    tshp, tmn, taddr = target(binary, mode, start)

    K = 6
    idx = defaultdict(list)
    for i in range(len(tshp) - K + 1):
        idx[tuple(tshp[i:i + K])].append(i)
    rare = {g: pos for g, pos in idx.items() if len(pos) <= MAX_POSTINGS}
    print(f"target: {os.path.basename(binary)} insns={len(tshp)} grams={len(idx)} rare={len(rare)}")

    rows, matched = [], 0
    for name, path, s_shp, s_mn in sources(objdir):
        votes = Counter()
        for i in range(len(s_shp) - K + 1):
            pos = rare.get(tuple(s_shp[i:i + K]))
            if pos:
                for p in pos:
                    votes[p - i] += 1
        best = None
        for off, _ in votes.most_common(40):
            if off < 0 or off + len(s_shp) > len(tshp):
                continue
            ws, wm = tshp[off:off + len(s_shp)], tmn[off:off + len(s_shp)]
            ss = sum(1 for a, b in zip(s_shp, ws) if a == b) / len(s_shp)
            es = sum(1 for a, b in zip(s_mn, wm) if a == b) / len(s_mn)
            if best is None or ss > best[0]:
                best = (ss, es, off)
        if best and best[0] >= 0.90 and best[1] >= 0.30:
            ss, es, off = best
            rows.append([name, os.path.relpath(path, objdir), len(s_shp), hex(taddr[off]),
                         hex(text_base + taddr[off]), f"{ss:.2f}", f"{es:.2f}", "shape"])
            matched += 1
        else:
            rows.append([name, os.path.relpath(path, objdir), len(s_shp), "-", "-",
                         f"{best[0]:.2f}" if best else "0", f"{best[1]:.2f}" if best else "0", "shape"])

    rows.sort(key=lambda r: r[0])
    with open(out_csv, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["symbol", "object", "insns", "file_offset", "va", "shape_score",
                    "exact_score", "method"])
        w.writerows(rows)
    print(f"functions={len(rows)} matched={matched} ({100*matched/max(len(rows),1):.1f}%) -> {out_csv}")


if __name__ == "__main__":
    main()
