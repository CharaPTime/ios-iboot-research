#!/usr/bin/env python3
"""
sym-match: 用「助记符 k-gram 投票」把 iOS 9 源码对象（带符号）匹配到
真机 iPad2 iOS 4.3 iBoot 二进制（无符号）上，得到一份符号恢复表。

用法:
  sym-match.py <target.bin> <mode:arm|thumb> <objdir> <out.csv> [text_base]

原理:
  1) objdump 反汇编目标二进制（整体线性反汇编）；
  2) 每个源码函数（objdump -d 的 "<sym>:" 段）取助记符序列；
  3) 用 5-gram 建索引，投票定位候选偏移；
  4) 在候选偏移上逐个助记符比对，得分 >= 0.80 且长度 >= 10 才认。
"""
import csv, os, re, subprocess, sys
from collections import defaultdict, Counter

TEXT_BASE = 0x9FF00000
OBJDUMP = "arm-none-eabi-objdump"

insn_re = re.compile(r"^\s*([0-9a-f]+):\s+([0-9a-f ]+?)\s{2,}(\S+)(.*)$")
sym_re = re.compile(r"^([0-9a-f]+) <([^>]+)>:$")


def norm_mnemonic(m):
    m = m.strip().lower()
    if m.endswith(".w") or m.endswith(".n"):
        m = m[:-2]
    if m in ("b", "bl", "blx") or m.startswith("b") and m[1:] in ("eq", "ne", "cs", "cc", "mi", "pl", "vs", "vc", "hi", "ls", "ge", "lt", "gt", "le", "al"):
        return "branch"
    if m.startswith("ldr") or m.startswith("str"):
        return m
    if m.startswith("v") and len(m) > 2:
        return "vfp"
    return m


def target_stream(binary, mode, start=0):
    cmd = [OBJDUMP, "-D", "-b", "binary", "-m", "arm"]
    if mode == "thumb":
        cmd += ["-M", "force-thumb"]
    if start:
        cmd += ["--start-address=0x%x" % start]
    out = subprocess.run(cmd + [binary], capture_output=True, text=True).stdout
    seq, addrs = [], []
    for line in out.splitlines():
        m = insn_re.match(line)
        if not m:
            continue
        addr, _, mnem, _ = m.groups()
        seq.append(norm_mnemonic(mnem))
        addrs.append(int(addr, 16))
    return seq, addrs


def source_functions(objdir):
    """yield (name, file, [mnemonics]) from every .o under objdir"""
    for root, _, files in os.walk(objdir):
        for f in sorted(files):
            if not f.endswith(".o"):
                continue
            path = os.path.join(root, f)
            out = subprocess.run([OBJDUMP, "-d", path], capture_output=True, text=True).stdout
            cur, seq = None, []
            for line in out.splitlines():
                mm = sym_re.match(line.strip())
                if mm:
                    if cur and len(seq) >= 10:
                        yield cur, path, seq
                    cur, seq = mm.group(2), []
                    continue
                mi = insn_re.match(line)
                if mi and cur:
                    seq.append(norm_mnemonic(mi.group(3)))
            if cur and len(seq) >= 10:
                yield cur, path, seq


def main():
    binary, mode, objdir, out_csv = sys.argv[1:5]
    text_base = int(sys.argv[5], 0) if len(sys.argv) > 5 else TEXT_BASE
    start = int(sys.argv[6], 0) if len(sys.argv) > 6 else 0

    seq, addrs = target_stream(binary, mode, start)
    print(f"target: {binary} mode={mode} start=0x{start:x} insns={len(seq)}")

    K = 5
    index = defaultdict(list)
    for i in range(len(seq) - K + 1):
        index[tuple(seq[i:i + K])].append(i)

    rows = []
    total = matched = 0
    for name, path, sseq in source_functions(objdir):
        total += 1
        votes = Counter()
        for i in range(len(sseq) - K + 1):
            for pos in index.get(tuple(sseq[i:i + K]), ())[:40]:
                votes[pos - i] += 1
        best = None
        for off, _ in votes.most_common(20):
            if off < 0 or off + len(sseq) > len(seq):
                continue
            same = sum(1 for a, b in zip(sseq, seq[off:off + len(sseq)]) if a == b)
            score = same / len(sseq)
            if best is None or score > best[0]:
                best = (score, off, same)
        if best and best[0] >= 0.80:
            score, off, same = best
            rows.append([name, os.path.relpath(path, objdir), len(sseq), hex(addrs[off]),
                         hex(text_base + addrs[off]), f"{score:.2f}", same])
            matched += 1
        else:
            rows.append([name, os.path.relpath(path, objdir), len(sseq), "-", "-",
                         f"{best[0]:.2f}" if best else "0", best[2] if best else 0])

    rows.sort(key=lambda r: r[0])
    with open(out_csv, "w", newline="") as f:
        w = csv.writer(f)
        w.writerow(["symbol", "object", "insns", "file_offset", "va", "score", "matched_insns"])
        w.writerows(rows)
    print(f"functions={total} matched={matched} ({100*matched/total:.1f}%) -> {out_csv}")


if __name__ == "__main__":
    main()
