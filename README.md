# iOS iBoot 研究仓库

[![License: MIT](https://img.shields.io/badge/License-MIT-yellow.svg)](LICENSE)
[![Sponsor](https://img.shields.io/badge/Sponsor-%E8%B5%9E%E5%8A%A9-ea4aaa?style=flat-square)](SPONSOR.md)
[![English](https://img.shields.io/badge/README-English-blue.svg)](README.en.md)

> 从 [`gitee.com/sunshuyu/iboot`](https://gitee.com/sunshuyu/iboot)（iOS 9 iBoot 源码）出发：
> **源码整理与构建 → 符号恢复 → 在 QEMU 里运行真机固件 → 从越狱真机读取参数**。

---

## 一、三篇文档

| 文档 | 内容 | 行数 |
| --- | --- | --- |
| **[docs/01-iboot-and-qemu.md](docs/01-iboot-and-qemu.md)** | 源码导读、WSL 构建、符号恢复、QEMU 三台机器与设备模型、假 NAND/假 blockdev、h2fmi sequencer、逆向出的数据结构 | 5857 |
| **[docs/02-ipad4-and-device.md](docs/02-ipad4-and-device.md)** | iPad 4 固件剖析、CP15、验签绕过、FTL 除零、时钟门控；从真机读到的 NAND 几何与参数 | 2439 |
| **[docs/03-references-summary.md](docs/03-references-summary.md)** | FreeiBoot / Un1box 参考分析、阶段总结、失败记录、能力边界 | 2059 |

> 原始 118 篇独立文档已全部合并进这三篇（每节保留原文件名，便于与脚本对应）。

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

**在现有条件下（A6X 无公开 bootrom 漏洞、iBoot 被 strip、无串口输出），
让 iPad 4 完整启动到内核不可行。**

---

## 四、目录结构

```
ios-iboot-research/
├── README.md / README.en.md     中英文索引
├── LICENSE                      MIT（含第三方声明）
├── THIRD_PARTY.md               第三方许可证说明
├── PUSH.md / SPONSOR.md         推送与赞助指南
├── GITHUB-STUDIO-登录步骤.md     插件登录说明
├── docs/                        3 篇主题文档
├── artifacts/                   打补丁的 iBoot 镜像（约 4 MB）
├── ghidra_scripts/              Ghidra 无头脚本
└── ipad34-dump/                 真机设备树导出
```

## 五、关键脚本

| 用途 | 脚本 |
| --- | --- |
| 给 iBoot 打补丁 | `iboot32patcher/iboot32patcher` + `patch-cp15.py` |
| 生成假 NAND | `make-real-nand.py`、`make-ipad4-nand.py`、`make-nand-sig-page.py` |
| 解析苹果设备树 | `dtparse.py`、`dt-nand-raw.py` |
| 从真机取参数 | `ipad-ioreg-dump.sh`、`ipad-ssh-*.sh` |
| 跑 QEMU | `qemu-ipad4-realnand.sh`、`qemu-run-rsa.sh` |
| Ghidra 分析 | `ghidra-ipad4.sh` |
| 第三方源码 | `fetch-references.py` |

---

*最后更新：2026-11-29*
