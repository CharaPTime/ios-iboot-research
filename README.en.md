# iOS iBoot Research Repository

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Sponsor](https://img.shields.io/badge/Sponsor-Support%20this%20work-ea4aaa?style=flat-square)](SPONSOR.md)
[![Chinese](https://img.shields.io/badge/README-%E4%B8%AD%E6%96%87-blue.svg)](README.md)

> Starting from [`gitee.com/sunshuyu/iboot`](https://gitee.com/sunshuyu/iboot) (leaked iOS 9 iBoot source):
> **organize & build the source → recover symbols → run real device firmware in QEMU → pull real parameters from a jailbroken iPad 4**.

---

## 1. Three documents

| Document | Content | Lines |
| --- | --- | --- |
| **[docs/01-iboot-and-qemu.md](docs/01-iboot-and-qemu.md)** | source tour, WSL build, symbol recovery, three QEMU machines & device models, fake NAND / fake blockdev, h2fmi sequencer, recovered data structures | 5857 |
| **[docs/02-ipad4-and-device.md](docs/02-ipad4-and-device.md)** | iPad 4 firmware analysis, CP15, signature bypass, FTL divide-by-zero, clock gating; NAND geometry read from the real device | 2439 |
| **[docs/03-references-summary.md](docs/03-references-summary.md)** | FreeiBoot / Un1box analyses, stage summaries, failure logs, capability limits | 2059 |

> All 118 original notes are merged into these three files; each section keeps its original filename.
> Documents are in Chinese.

---

## 2. Ten findings

| # | Result |
| --- | --- |
| 1 | iBoot looks up **two** block devices: `nand_firmware` and `nand_syscfg` |
| 2 | `struct blockdev`: name@0x30, read_hook@0x1C; list head at 0x9FF3C000 |
| 3 | syscfg header @0x4000 (0x18 bytes) + entries @0x4018 + i*0x14, magic `"CNTB"` |
| 4 | NAND special page: nSig = `0x43313130 + epoch`, flags = `0x4` / `0x00010005` |
| 5 | h2fmi sequencer ISA: 12 opcodes, command word `(opcode << 24) \| operand` |
| 6 | Boot failure = 5-second timeout (`0x4C4B40` µs) → PMU power-off |
| 7 | iPad 4 iBoot self-relocates 0x9FF00000 → 0xBFF00000 (0x45880 bytes) |
| 8 | `bx` to a Thumb function needs bit0 set; code caves must avoid .bss/heap/stack |
| 9 | Root cause of FreeiBoot's random jumps: C built `-mthumb` while asm was ARM |
| 10 | iPad 4 real NAND: 16 KiB pages / 64 B spare / 128 pages per block / 4176 blocks per CE / 2 CE / FTL v2 / metadata whitening / epoch = 1 |

---

## 3. What works, what doesn't

| Goal | Status |
| --- | --- |
| Source builds & tests | ✅ 17/19 test binaries build, 13 run |
| Symbol recovery | ✅ 235 symbols (~20 % coverage) |
| iBoot runs in QEMU up to peripheral init | ✅ iPad 2 reaches GPIO, iPad 4 reaches pre-FTL |
| Signature bypass | ✅ via `--rsa` patch |
| NAND driver initialization | ❌ needs a complete peripheral model |
| **Boot to kernel** | ❌ needs signatures + full peripherals; A6X has no public bootrom exploit |

**Under current conditions (no public A6X bootrom exploit, stripped iBoot, no serial output),
booting an iPad 4 to the kernel is not feasible.**

---

## 4. Layout

```
ios-iboot-research/
├── README.md / README.en.md     indexes
├── LICENSE                      MIT (with third-party notice)
├── THIRD_PARTY.md               licenses of referenced projects
├── PUSH.md / SPONSOR.md         push & sponsorship guides
├── docs/                        3 thematic documents
├── artifacts/                   patched iBoot images (~4 MB)
├── ghidra_scripts/              Ghidra headless scripts
└── ipad34-dump/                 real-device device tree export
```

## 5. Key scripts

| Purpose | Script |
| --- | --- |
| Patch an iBoot image | `iboot32patcher/iboot32patcher` + `patch-cp15.py` |
| Generate fake NAND | `make-real-nand.py`, `make-ipad4-nand.py`, `make-nand-sig-page.py` |
| Parse Apple device trees | `dtparse.py`, `dt-nand-raw.py` |
| Pull real-device parameters | `ipad-ioreg-dump.sh`, `ipad-ssh-*.sh` |
| Run QEMU | `qemu-ipad4-realnand.sh`, `qemu-run-rsa.sh` |
| Ghidra analysis | `ghidra-ipad4.sh` |
| Fetch third-party sources | `fetch-references.py` |

---

*Last updated: 2026-11-29*
