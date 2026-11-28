#!/usr/bin/env python3
"""
shape-match v2: 形状 k-gram 定位候选 + 形状/助记符双分数确认。

改进点（v1 只有 1.7%，比纯助记符还差）：
  * 形状 5-gram 太粗、碰撞太多 -> 用 K=7 的形状 gram，并且每个 gram 只取前 24 个位置
  * 去掉 BL 数量硬过滤（编译器内联会大幅改变 BL 数）
  * 接受条件改为：shape_score >= 0.90 且 exact_score >= 0.35（双门槛防误报）
"""
import csv, os, re, subprocess, sys
from collections import Counter, defaultdict

OBJDUMP = "arm-none-eabi-objdump"
insn_re = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f ]+?)\s{2,}([a-z][a-z0-9\.]*)\s*(.*)$")
sym_re = re.compile(r"^([0-9a-f]+) <([^>]+)>:$")

FAMILY = [
    (("push", "pop", "ldm", "stm", "ldr", "str", "ldrb", "strb", "ldrh", "strh",
      "ldrex", "strex", "ldrd", "strd"), "mem"),
    (("blx", "bl"), "bl"),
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
    for s in (".w", ".n"):
        if m.endswith(s):
            m = m[:-2]
    base = re.split(r"[^a-z]", m)[0]
    if base.startswith("v") and len(base) > 2:
        return "vfp"
    for names, fam in FAMILY:
        if base in names:
            return fam
    for c in COND:
        if base.endswith(c) and len(base) > len(c):
            b2 = base[:-len(c)]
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
        else:
            t.append("L")
    return fam + ":" + ",".join(t)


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
            mn, ops = m.group(3), m.group(4)
            shp.append(shape(mn, ops))
            mns.append(mn.lower())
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
                    mns.append(mi.group(3).lower())
            if cur and len(shp) >= 10:
                yield cur, path, shp, mns


def main():
    binary, mode, objdir, out_csv = sys.argv[1:5]
    text_base = int(sys.argv[5], 0) if len(sys.argv) > 5 else 0x9FF00000
    start = int(sys.argv[6], 0) if len(sys.argv) > 6 else 0
    tshp, tmn, taddr = target(binary, mode, start)
    print(f"target: {os.path.basename(binary)} mode={mode} insns={len(tshp)}")

    K = 7
    idx = defaultdict(list)
    for i in range(len(tshp) - K + 1):
        idx[tuple(tshp[i:i + K])].append(i)

    rows, matched = [], 0
    for name, path, s_shp, s_mn in sources(objdir):
        votes = Counter()
        for i in range(len(s_shp) - K + 1):
            for pos in idx.get(tuple(s_shp[i:i + K]), ())[:24]:
                votes[pos - i] += 1
        best = None
        for off, _ in votes.most_common(40):
            if off < 0 or off + len(s_shp) > len(tshp):
                continue
            win_s = tshp[off:off + len(s_shp)]
            win_m = tmn[off:off + len(s_shp)]
            ss = sum(1 for a, b in zip(s_shp, win_s) if a == b) / len(s_shp)
            es = sum(1 for a, b in zip(s_mn, win_m) if a == b) / len(s_mn)
            if best is None or ss > best[0]:
                best = (ss, es, off)
        if best and best[0] >= 0.90 and best[1] >= 0.35:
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
