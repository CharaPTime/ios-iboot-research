#!/usr/bin/env python3
"""
shape-match: 用「指令形状（类别 + 操作数类型序列）」做跨编译器版本的函数匹配。

与 sym-match.py（纯助记符 k-gram）的区别：
  * 助记符归一成家族：mem/br/bl/mov/alu/cmp/mul/vfp/…
  * 操作数归一成类型串：R=寄存器, I=立即数, M=内存[...], L=标签/PC相对
  * 例: `ldr r3, [r0, #0]`      -> "mem:R,M"
        `adds r0, r1, #4`      -> "alu:R,R,I"
        `bl 0x1234`            -> "bl:-"
因此 clang 7 与 clang 14 在寄存器分配/指令选择上的差异不会直接否定匹配。

用法:
  shape-match.py <target.bin> <mode:arm|thumb> <objdir> <out.csv> [text_base] [start]
"""
import csv, os, re, subprocess, sys
from collections import Counter, defaultdict

TEXT_BASE = 0x9FF00000
OBJDUMP = "arm-none-eabi-objdump"
insn_re = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f ]+?)\s{2,}([a-z][a-z0-9\.]*)\s*(.*)$")
sym_re = re.compile(r"^([0-9a-f]+) <([^>]+)>:$")

FAMILY = [
    (("push", "pop", "ldm", "stm", "ldr", "str", "ldrb", "strb", "ldrh", "strh",
      "ldrex", "strex", "ldrd", "strd"), "mem"),
    (("blx",), "bl"),
    (("bl",), "bl"),
    (("bx", "b"), "br"),
    (("movw", "movt", "mov", "mvn"), "mov"),
    (("cmp", "cmn", "tst", "teq"), "cmp"),
    (("mul", "mla", "mls", "umull", "smull", "umlal", "smlal", "sdiv", "udiv"), "mul"),
    (("add", "sub", "rsb", "adc", "sbc", "and", "orr", "eor", "bic", "orn",
      "lsl", "lsr", "asr", "ror"), "alu"),
]

COND = ("eq", "ne", "cs", "hs", "cc", "lo", "mi", "pl", "vs", "vc",
        "hi", "ls", "ge", "lt", "gt", "le", "al")


def family(mn):
    m = mn.lower()
    for suffix in (".w", ".n"):
        if m.endswith(suffix):
            m = m[:-2]
    base = re.split(r"[^a-z]", m)[0]
    if base.startswith("v") and len(base) > 2:
        return "vfp"
    for names, fam in FAMILY:
        for n in names:
            if base == n:
                return fam
    # 去条件后缀再试一次（beq -> b）
    for c in COND:
        if base.endswith(c) and len(base) > len(c):
            b2 = base[: -len(c)]
            for names, fam in FAMILY:
                if b2 in names:
                    return fam
    return base


def shape(mnem, ops):
    fam = family(mnem)
    if not ops:
        return fam + ":-"
    t = []
    for part in re.split(r",(?![^\[]*\])", ops):
        p = part.strip()
        if not p:
            continue
        if p.startswith("["):
            t.append("M")
        elif re.match(r"^[#=]", p) or re.match(r"^-?0x[0-9a-f]+$", p) or re.match(r"^-?\d+$", p):
            t.append("I")
        elif re.match(r"^(r\d+|sp|lr|pc|ip|fp|sb|sl|r1[0-5])$", p):
            t.append("R")
        elif re.match(r"^\{.*\}$", p):
            t.append("L")
        else:
            t.append("L")
    return fam + ":" + ",".join(t)


def target_shapes(binary, mode, start):
    cmd = [OBJDUMP, "-D", "-b", "binary", "-m", "arm"]
    if mode == "thumb":
        cmd += ["-M", "force-thumb"]
    if start:
        cmd += ["--start-address=0x%x" % start]
    out = subprocess.run(cmd + [binary], capture_output=True, text=True).stdout
    seq, addrs = [], []
    for line in out.splitlines():
        m = insn_re.match(line)
        if m:
            seq.append(shape(m.group(3), m.group(4)))
            addrs.append(int(m.group(1), 16))
    return seq, addrs


def source_functions(objdir):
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
                if mi and cur:
                    shp.append(shape(mi.group(3), mi.group(4)))
                    mns.append(mi.group(3).lower())
            if cur and len(shp) >= 10:
                yield cur, path, shp, mns


def main():
    binary, mode, objdir, out_csv = sys.argv[1:5]
    text_base = int(sys.argv[5], 0) if len(sys.argv) > 5 else TEXT_BASE
    start = int(sys.argv[6], 0) if len(sys.argv) > 6 else 0

    seq, addrs = target_shapes(binary, mode, start)
    # 目标侧 BL 标记（用于结构校验）
    print(f"target: {os.path.basename(binary)} mode={mode} start=0x{start:x} insns={len(seq)}")

    K = 5
    index = defaultdict(list)
    for i in range(len(seq) - K + 1):
        index[tuple(seq[i:i + K])].append(i)

    rows = []
    matched = 0
    for name, path, sseq, mns in source_functions(objdir):
        votes = Counter()
        for i in range(len(sseq) - K + 1):
            for pos in index.get(tuple(sseq[i:i + K]), ())[:40]:
                votes[pos - i] += 1
        best = None
        for off, _ in votes.most_common(25):
            if off < 0 or off + len(sseq) > len(seq):
                continue
            win = seq[off:off + len(sseq)]
            same = sum(1 for a, b in zip(sseq, win) if a == b)
            score = same / len(sseq)
            # 结构校验：BL 数量差不超过 1
            bl_src = sum(1 for s in sseq if s.startswith("bl:"))
            bl_tgt = sum(1 for s in win if s.startswith("bl:"))
            if abs(bl_src - bl_tgt) > 1:
                continue
            if best is None or score > best[0]:
                best = (score, off, same)
        if best and best[0] >= 0.85:
            score, off, same = best
            rows.append([name, os.path.relpath(path, objdir), len(sseq), hex(addrs[off]),
                         hex(text_base + addrs[off]), f"{score:.2f}", same, "shape"])
            matched += 1
        else:
            rows.append([name, os.path.relpath(path, objdir), len(sseq), "-", "-",
                         f"{best[0]:.2f}" if best else "0", best[2] if best else 0, "shape"])

    rows.sort(key=lambda r: r[0])
    with open(out_csv, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["symbol", "object", "insns", "file_offset", "va", "score", "matched_insns", "method"])
        w.writerows(rows)
    print(f"functions={len(rows)} matched={matched} ({100*matched/max(len(rows),1):.1f}%) -> {out_csv}")


if __name__ == "__main__":
    main()
