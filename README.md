# iOS iBoot 研究仓库

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![English](https://img.shields.io/badge/README-English-blue.svg)](README.en.md)
[![CI](https://github.com/CharaPTime/ios-iboot-research/actions/workflows/ci.yml/badge.svg)](https://github.com/CharaPTime/ios-iboot-research/actions)

> 从 [`gitee.com/sunshuyu/iboot`](https://gitee.com/sunshuyu/iboot)（iOS 9 iBoot 源码）出发：
> **源码整理与构建 → 符号恢复 → 在 QEMU 里运行真机固件 → 从越狱真机读取参数**。

---

## 一、九篇文档

| 文档 | 内容 | 行数 |
| --- | --- | --- |
| [01-source-build-symbols.md](docs/01-source-build-symbols.md) | 源码导读、WSL 构建、符号恢复、IPSV 分析、逆向工具链 | 1454 |
| [02-qemu-machines.md](docs/02-qemu-machines.md) | QEMU 三台机器、AIC/I2C/UART、DSIM/CLCD、关机链路 | 2658 |
| [03-nand-fake-blockdev.md](docs/03-nand-fake-blockdev.md) | 最小 NAND、假 NAND、假 blockdev、cave 挪位 | 1304 |
| [04-h2fmi.md](docs/04-h2fmi.md) | sequencer ISA、三轮实现、对照实验 | 508 |
| [05-ipad4.md](docs/05-ipad4.md) | iPad 4 固件剖析、CP15、验签、FTL、时钟门控 | 1995 |
| [06-real-device.md](docs/06-real-device.md) | 设备识别、NAND 几何、真机参数 | 433 |
| [07-data-structures.md](docs/07-data-structures.md) | syscfg 头与条目、NAND 签名页 | 268 |
| [08-reference-projects.md](docs/08-reference-projects.md) | FreeiBoot 编译调试、Un1box、iPad 1 实验 | 1368 |
| [09-summary-and-limits.md](docs/09-summary-and-limits.md) | 阶段总结、失败记录、能力边界 | 680 |

> 117 篇原始笔记已全部合并进这九篇，每节标题保留原文件名。

---

## 二、十句话结论

| # | 结论 |
| --- | --- |
| 1 | iBoot 用 `nand_firmware` + `nand_syscfg` 两个块设备 |
| 2 | blockdev：name@0x30、read_hook@0x1C、链表头 0x9FF3C000 |
| 3 | syscfg：头 @0x4000（0x18 字节）+ 条目 @0x4018+i*0x14，魔数 `"CNTB"` |
| 4 | NAND 特殊页：nSig=`0x43313130+epoch`、flags=`0x4` / `0x00010005` |
| 5 | h2fmi sequencer ISA：12 个操作码，命令字 `(opcode<<24)\|operand` |
| 6 | 启动失败 = 5 秒超时（`0x4C4B40` µs）→ PMU 断电 |
| 7 | iPad 4 自搬迁 0x9FF00000 → 0xBFF00000（0x45880 字节） |
| 8 | `bx` 到 Thumb 必须带最低位；cave 要避开 .bss/堆/栈 |
| 9 | FreeiBoot 乱跳根因：C 用 `-mthumb`、汇编是 ARM |
| 10 | iPad 4 真机 NAND：16K 页 / 64B spare / 128 页每块 / 4176 块每 CE / 2 CE / FTL v2 / 元数据加扰 / epoch=1 |

---

## 三、能做到什么、做不到什么

| 目标 | 状态 |
| --- | --- |
| 源码可构建可测试 | ✅ 17/19 通过 |
| 符号恢复 | ✅ 235 个（~20% 覆盖） |
| iBoot 在 QEMU 里执行到外设初始化 | ✅ iPad 2 到 GPIO，iPad 4 到 FTL 前 |
| 绕过验签 | ✅ `--rsa` 生效 |
| NAND 驱动初始化 | ❌ 需要完整外设模型 |
| **启动到内核** | ❌ 缺签名 + 外设模型；A6X 无 bootrom 漏洞 |

---

## 四、目录结构

```
ios-iboot-research/
├── README.md / README.en.md     中英文索引
├── LICENSE                      MIT（含第三方声明）
├── THIRD_PARTY.md               第三方许可证说明
├── docs/                        9 篇主题文档
├── tools/                       Python 工具（110 个）
│   └── asm/                     汇编桩（11 个 .s）
├── scripts/                     561 个历史脚本，13 组 + INDEX.md
├── analysis/                    Ghidra 反编译与 CSV 分析产物
├── ghidra/scripts/              Ghidra 无头脚本
└── data/device/                 真机设备树导出（已脱敏）
```

### 各目录说明

| 目录 | 里面是什么 |
| --- | --- |
| `docs/` | 九篇研究文档（合并自 117 篇原始笔记） |
| `tools/` | 可复用的 Python 工具：设备树解析、假 NAND 生成、补丁、脱敏 |
| `tools/asm/` | ARM 汇编桩（cave、hook、trampoline） |
| `scripts/` | 一次性历史脚本，按用途分 13 组，见 [INDEX](scripts/INDEX.md) |
| `analysis/` | Ghidra 导出的函数表、反编译 C 代码、CSV 分析结果 |
| `ghidra/scripts/` | Ghidra 无头分析脚本（DumpFuncs / DumpStrRefs / DumpDecomp） |
| `data/device/` | 从真机读出的设备树（序列号等已脱敏） |

---

## 五、关键工具

| 用途 | 工具 |
| --- | --- |
| 解析苹果设备树 | `tools/dtparse.py` |
| 生成假 NAND（iPad 2） | `tools/make-real-nand.py`、`tools/make-nand-sig-page.py` |
| 生成假 NAND（iPad 4） | `tools/make-ipad4-nand.py` |
| 打补丁 | `tools/patch-cp15.py` + `iboot32patcher`（用 `fetch-references.py` 拉取） |
| 设备树脱敏 | `tools/sanitize-dt.py` |
| 拉取第三方源码 | `tools/fetch-references.py` |

---

*最后更新：2026-11-29*
