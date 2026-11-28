# iOS iBoot Research Repository

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Chinese](https://img.shields.io/badge/README-%E4%B8%AD%E6%96%87-blue.svg)](README.md)
[![CI](https://github.com/CharaPTime/ios-iboot-research/actions/workflows/ci.yml/badge.svg)](https://github.com/CharaPTime/ios-iboot-research/actions)

> Starting from [`gitee.com/sunshuyu/iboot`](https://gitee.com/sunshuyu/iboot) (leaked iOS 9 iBoot source):
> **organize & build the source → recover symbols → run real device firmware in QEMU → pull real parameters from a jailbroken iPad 4**.

---

## 1. Nine documents

| Document | Content | Lines |
| --- | --- | --- |
| [01-source-build-symbols.md](docs/01-source-build-symbols.md) | source tour, WSL build, symbol recovery, IPSW analysis, RE toolchain | 1454 |
| [02-qemu-machines.md](docs/02-qemu-machines.md) | three QEMU machines, AIC/I2C/UART, DSIM/CLCD, shutdown paths | 2658 |
| [03-nand-fake-blockdev.md](docs/03-nand-fake-blockdev.md) | minimal NAND, fake NAND, fake blockdev, code caves | 1304 |
| [04-h2fmi.md](docs/04-h2fmi.md) | sequencer ISA, three implementation attempts, control experiment | 508 |
| [05-ipad4.md](docs/05-ipad4.md) | iPad 4 firmware, CP15, signature bypass, FTL, clock gating | 1995 |
| [06-real-device.md](docs/06-real-device.md) | device identification, NAND geometry, verified parameters | 433 |
| [07-data-structures.md](docs/07-data-structures.md) | syscfg header & entries, NAND special page | 268 |
| [08-reference-projects.md](docs/08-reference-projects.md) | FreeiBoot build/debug, Un1box, iPad 1 experiments | 1368 |
| [09-summary-and-limits.md](docs/09-summary-and-limits.md) | stage summaries, failure logs, capability limits | 680 |

> 117 original notes are merged into these nine files. Documents are in Chinese.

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

---

## 4. Layout

```
ios-iboot-research/
├── README.md / README.en.md     indexes
├── LICENSE                      MIT (with third-party notice)
├── THIRD_PARTY.md               licenses of referenced projects
├── docs/                        9 thematic documents
├── tools/                       Python tools (110 files)
│   └── asm/                     ARM assembly stubs (11 .s files)
├── scripts/                     561 historical scripts in 13 groups + INDEX.md
├── analysis/                    Ghidra decompilation & CSV analysis output
├── ghidra/scripts/              Ghidra headless scripts
└── data/device/                 real-device device tree export (sanitized)
```

| Directory | What is inside |
| --- | --- |
| `docs/` | nine research documents merged from 117 notes |
| `tools/` | reusable Python tools: DT parser, fake-NAND generators, patchers, sanitizer |
| `tools/asm/` | ARM assembly stubs (caves, hooks, trampolines) |
| `scripts/` | one-off historical scripts, 13 groups, see [INDEX](scripts/INDEX.md) |
| `analysis/` | Ghidra function dumps, decompiled C, CSV analysis |
| `ghidra/scripts/` | Ghidra headless analysis scripts |
| `data/device/` | device tree read from the real device (identifiers redacted) |

---

## 5. Key tools

| Purpose | Tool |
| --- | --- |
| Parse Apple device trees | `tools/dtparse.py` |
| Generate fake NAND (iPad 2) | `tools/make-real-nand.py`, `tools/make-nand-sig-page.py` |
| Generate fake NAND (iPad 4) | `tools/make-ipad4-nand.py` |
| Patch an iBoot image | `tools/patch-cp15.py` + `iboot32patcher` (fetch it with `fetch-references.py`) |
| Sanitize a device tree | `tools/sanitize-dt.py` |
| Fetch third-party sources | `tools/fetch-references.py` |

---

*Last updated: 2026-11-29*
