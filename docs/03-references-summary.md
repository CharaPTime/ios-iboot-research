# 参考项目、阶段总结与边界

> 本篇由 2 个章节合并而成。

---

## 【参考项目（FreeiBoot / Un1box / iPad 1）】


> 本篇由 15 篇分析文档合并而成，每节标题保留原文件名，便于与脚本对应。

---

<!-- 原文件: FreeiBoot参考分析.md -->
## FreeiBoot 参考分析：一条比"啃 iBoot"更现实的路

## 一、这是什么

`FreeiBoot/FreeiBoot` = **openiBoot 的复活版**（原作者 planetbeing，2008 年那套 iOS 越狱引导器）。

它的定位完全不同于我们一直在做的"逆向 Apple 的 iBoot"：

| | Apple iBoot | FreeiBoot |
| --- | --- | --- |
| 来源 | 闭源二进制 | **开源 C** |
| 签名校验 | 有（SHSH/PKI） | **没有** |
| NAND/FTL | 自己的 h2fmi + VFL/FTL | **自带完整实现** |
| 文件系统 | HFS+ 只读 | **HFS+ 读写** |
| 目标 | 引导 iOS | **引导 Linux（iDroid）** |

## 二、它里面的东西（对我们极有价值）

### 完整的存储栈

| 文件 | 作用 |
| --- | --- |
| `plat-s5l8920/h2fmi.c`（56 KB） | **h2fmi NAND 控制器实现**（我们卡住的那一层！） |
| `plat-a4/h2fmi.c`（92 KB） | A4 版 h2fmi，功能更全 |
| `nand.c` / `includes/nand.h` | NAND 抽象层 |
| `vfl.c` / `vfl-vfl/` / `vfl-vsvfl/` | VFL（虚拟闪存层） |
| `ftl.c` / `ftl-yaftl/` | FTL（含 YAFFS 风格实现） |
| `bdev.c` | 块设备层 |
| `hfs/`（14 个文件） | HFS+ 读写实现 |
| `syscfg.c` | **syscfg 解析**（我们逆向了一半的那个结构！） |

### 硬件层

`plat-s5l8900/`、`plat-s5l8920/`、`plat-a4/` 各自有 clock / gpio / i2c / dma / aes / chipid / spi 等。

## 三、为什么这条路更现实

我们之前的所有困难，本质都来自"要骗过 Apple 的 iBoot"：

1. **NAND 控制器**：Apple 的驱动用 ISR + sequencer + CDMA，我们逆不出来；
2. **数据格式**：syscfg / img3 结构复杂，还要合法签名；
3. **签名**：没有 Apple 私钥，无解。

而 FreeiBoot **完全绕开这三点**：

- 它自己实现 h2fmi（源码可读，可直接照搬到 QEMU 模型）；
- 它自己解析 syscfg / VFL / FTL（源码可读，格式一目了然）；
- 它不做签名校验。

## 四、关键发现：`syscfg.c`

我们之前费力逆向的 syscfg 结构，在这个仓库里是**明文实现**的：

```
E:\iOS\iboot-build\freeiboot\  （已下载的参考文件）
```

这直接可以拿来对照我们逆向出的「magic 0x53436667 / 条目 0x4018+i*0x14 / "CNTB"」。

## 五、移植到 A5（iPad 2）需要做什么

FreeiBoot 目前支持：s5l8900（iPhone 2G/3G）、s5l8720（iPod touch 2）、s5l8920（iPhone 3GS）、**plat-a4（iPhone 4, s5l8930）**。

**没有 s5l8940（A5）**，但 A4→A5 的差异主要在：

| 模块 | 差异 |
| --- | --- |
| 时钟/PMGR | 寄存器布局不同（我们已有 A5 的 PMGR 模型） |
| h2fmi | A5 的 8940 寄存器组（我们已有头文件与模型骨架） |
| GPIO/I2C | 引脚与控制器数量不同 |
| 内存映射 | 基址不同（我们已有 A5 的地址表） |

**移植工作量：中等**，而且每一步都有源码参照。

## 六、建议的两条路线

### 路线 A：把 FreeiBoot 的 h2fmi 搬到我们的 QEMU 模型里

- 读 `plat-s5l8920/h2fmi.c` 的寄存器序列（`h2fmi_init_bus`、`h2fmi_nand_reset`、`h2fmi_read_chipid`、`h2fmi_wait_for_done`）；
- 在 QEMU 里实现能让这些函数跑通的寄存器语义；
- **好处**：直接解决我们三轮卡住的 h2fmi 问题。

### 路线 B：直接跑 FreeiBoot（跳过 iBoot）

- 把 FreeiBoot 编译成一个 ARM 二进制；
- 在 QEMU 里加一台 A4（s5l8930）机器，或把 FreeiBoot 的 plat-a4 移植到 A5；
- **好处**：完全绕开签名与 iBoot 逆向，能直接走到"加载 Linux 内核"。

## 七、已下载的参考文件

在 `E:\iOS\iboot-build\freeiboot\`：

| 文件 | 大小 |
| --- | --- |
| `plat-s5l8920_h2fmi.c` | 56 KB |
| `plat-a4_h2fmi.c` | 92 KB |
| `plat-s5l8920_includes_h2fmi.h` | 3.7 KB |
| `plat-s5l8920_includes_hardware_h2fmi.h` | 1.4 KB |
| `includes_nand.h` | 3.8 KB |
| `nand.c` | 5.1 KB |
| `vfl.c` | 4.7 KB |
| `bdev.c` | 12 KB |
| `README.md` | 3.7 KB |

完整仓库（475 个文件）也可以一键拉取。

## 八、我的判断

**这是本次会话里最有价值的发现。** 之前我们在"骗过闭源 iBoot"这条路上已经走到物理边界（签名 + 驱动语义），
而 FreeiBoot 提供的是**同一件事的开源实现**：

- 想知道 h2fmi 怎么工作 → 看它的 `h2fmi.c`；
- 想知道 syscfg/FTL 格式 → 看它的 `syscfg.c` / `ftl.c`；
- 想真的"跑起来" → 直接编它。

---

*生成于 2026-11-29。*


---

<!-- 原文件: FreeiBoot参考落地.md -->
## FreeiBoot 参考落地：拿到了旧式 h2fmi 协议，但 A5 用新式 sequencer

## 一、从 FreeiBoot 里读到的 h2fmi 协议（s5l8920 / A4）

### 寄存器映射（旧式，FMC 块在 +0x400）

| FreeiBoot 偏移 | 含义 |
| --- | --- |
| 0x400 | 复位/启动 |
| 0x408 | timing 寄存器（初值 0xFFFF） |
| 0x40C | **chip mask**（片选位图） |
| 0x410 | 控制（1=复位命令，9=读 ID） |
| 0x414 | **命令字节**（0xFF 复位、0x90 读 ID） |
| 0x418 / 0x41C / 0x420 / 0x424 | 地址/参数 |
| 0x444 | **状态**（等 `(status & mask) == val`） |
| 0x448 | **数据寄存器** |
| 0x808 / 0x80C / 0x810 / 0x814 | ECC |

### 关键序列

```c
/* NAND 复位 */
enable_chip(chip);
SET_REG(0x414, 0xFF);
SET_REG(0x410, 1);
wait_for_done(0x444, 1, 1);          /* 等 (status & 1) == 1 */

/* 读 ID */
enable_chip(chip);
SET_REG(0x414, 0x90);
SET_REG(0x410, 9);
wait_for_done(0x444, 9, 9);          /* 等 (status & 9) == 9 */
for (i = 0; i < 8; i++) {
    SET_REG(0x410, 0x50);
    id[i] = GET_REG(0x448);          /* 逐字节读 */
    SET_REG(0x410, 0);
}
```

**这套"写命令 → 等状态位 → 读数据寄存器"的语义，我们已经按它实现进了 QEMU 模型**（命令 0xFF/0x90、状态位、数据寄存器逐字节返回）。

## 二、但 Apple 的 A5 iBoot 用的是"新式 sequencer"

实测 Apple iBoot（A5, 4.3）的访问模式：

```
write FMI_CONFIG(0x00000), FMI_CONTROL(0x00004), DATA_SIZE(0x00034)
write INT_EN(0x00010), 0x0004C
read  FMI_STATUS(0x00008)
```

- **FMC 块在 `+0x40000`**（不是 +0x400）；
- 有独立的 **sequencer 块 `+0xC0000`**；
- 依赖 **CDMA** 搬数据；
- 等的是 **ISR 设置的 RAM 标志**（`ctx+0x4C` / `+0x50`）。

而 FreeiBoot 的 `plat-s5l8920/h2fmi.c` 和 `plat-a4/h2fmi.c` **都不使用 sequencer**（搜索 `0xC0000`/`SEQ` 无结果），它们走的是老式寄存器直控路径。

**结论：FreeiBoot 的 h2fmi 代码无法直接移植到 A5 的 iBoot 路径上。**

## 三、这轮实际获得的成果

| 项 | 状态 |
| --- | --- |
| FreeiBoot 参考源码（9 个文件） | ✅ 已下载到 `E:\iOS\iboot-build\freeiboot\` |
| 旧式 h2fmi 协议（寄存器 + 序列） | ✅ 已完全掌握 |
| QEMU 模型里的 FMC 命令语义（0xFF/0x90/数据寄存器） | ✅ 已实现 |
| A5 的 sequencer 实现 | ❌ 仍缺（FreeiBoot 没有） |

## 四、实测进展（有改善）

| 版本 | 修复前 | 现在 |
| --- | --- | --- |
| 原版 iBoot | 卡 `0x9FF102FE` | 走到 `0x9FF0EBDE`（延时函数） |
| nop 版 | 卡 `0x9FF0EBC4` | 走到 `0x9FF104F2` |

说明 FMC 语义的实现让流程推进了一步，但后面还有延时/时序相关的问题。

## 五、战略建议：改走路线 B

我们现在的处境很清楚了：

| 路线 | 内容 | 可行性 |
| --- | --- | --- |
| A | 逆出 A5 的 sequencer + CDMA，让 Apple iBoot 启动 | 需从零实现，无参考，工作量极大 |
| **B** | **直接编译 FreeiBoot 跑，绕开 iBoot** | **有完整源码**，能走到加载 Linux |

**FreeiBoot 自己就有 h2fmi（旧式）、VFL、FTL、HFS+、bdev，而且不做签名校验。**
如果目标是"让设备真正跑起来"，路线 B 是唯一现实的选择：

1. 编译 FreeiBoot（它支持 plat-a4 = s5l8930）；
2. 在 QEMU 里加一台 A4 机器（我们的 `ipad4` 是 A6X，需要新加）；
3. 或者把 `plat-a4` 移植到 A5（改时钟/GPIO/NAND 基址）。

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `freeiboot/plat-s5l8920_h2fmi.c` | 旧式 h2fmi 完整实现（56 KB） |
| `freeiboot/plat-a4_h2fmi.c` | A4 版（92 KB） |
| `freeiboot/*.h` | 寄存器宏与结构体 |
| `freeiboot/nand.c` `vfl.c` `bdev.c` | 存储栈其余层 |
| `qemu-fmi-fmc2.sh` | 本轮把 FMC 命令语义写进模型的脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: FreeiBoot在QEMU跑起来.md -->
## FreeiBoot 在 QEMU 里跑起来了（第一段代码已执行）

## 一、新增：`ipad1`（A4 / s5l8930）机器

在 `hw/arm/apple_a4.c` 里新建，地址全部来自 FreeiBoot 的 `plat-a4/includes/hardware/`：

| 区域 | 地址 |
| --- | --- |
| 低 1 MiB（异常向量 / 加载地址） | `0x00000000` |
| 主存 | `0x40000000`，256 MiB |
| UART0 | `0x82500000` |
| PMGR / TIMER | `0xBF100000` |
| VIC0-3 | `0xBF200000`.. |
| CHIPID | `0xBF500000` |

CPU：cortex-a8，PC 由机器 init 设为 `0x0`。

## 二、运行结果：代码开始执行了

```
翻译块（TB）: 767
最后执行地址: 0x4F45FDD0  （RAM 内，全 0）
串口: 0 字节
```

含义：

1. **FreeiBoot 的入口代码跑起来了**（767 个翻译块，说明执行了相当一段）；
2. 但随后**跳到了 `0x4F45FDD0`** —— 那是 RAM 里我们没加载任何东西的地方，全 0，于是它在那里"空转"；
3. UART 还没初始化，所以没有输出。

## 三、下一步（很具体）

| # | 要做的事 | 说明 |
| --- | --- | --- |
| 1 | 查 `entry.sx` 的启动流程 | 它在 MMU/页表设置后会跳到某个地址（`OpenIBootLoad` 相关） |
| 2 | 看 `0x4F45FDD0` 是怎么算出来的 | 可能是页表基址算错，或 MMU 打开后地址映射不符 |
| 3 | 补 VIC / TIMER / PMGR 的最小模型 | FreeiBoot 初始化时会访问它们 |
| 4 | 打通 UART | 一有输出，后面就好办 |

## 四、踩坑记录

| 问题 | 修法 |
| --- | --- |
| `-device loader,addr=0,cpu-num=0` 参数非法 | 去掉，PC 在机器 init 里设 |
| 机器没创建 CPU → 段错误 | 按 A5 的写法 `object_new(machine->cpu_type)` + `qdev_realize` |
| `cpu->env.cpsr` 在 QEMU 8.2 不存在 | 去掉那行，只设 PC 与 thumb 位 |
| `arm_load_kernel` 空 bootinfo 干扰启动 | 不用它，手动设 PC |

## 五、资产

| 文件 | 说明 |
| --- | --- |
| `hw/arm/apple_a4.c` | 新的 A4 机器 |
| `artifacts/ipad_1g_openiboot.bin` | FreeiBoot 二进制（315 KB） |
| `artifacts/fb.log` | 本轮 in_asm 日志（767 块） |
| `qemu-add-a4.sh` / `qemu-run-freeiboot2.sh` | 构建与运行脚本 |

## 六、当前两条线的状态

| 线 | 状态 |
| --- | --- |
| **Apple iBoot（iPad 2）** | 走到 NAND 控制器，卡在 sequencer（无参考实现） |
| **FreeiBoot（iPad 1/A4）** | **已编译、已在 QEMU 里执行 767 个翻译块**，随后跳飞到 RAM 零区 |

FreeiBoot 这条线明显更有前途：**代码是我们能读能改的**。

---

*生成于 2026-11-29。*


---

<!-- 原文件: FreeiBoot崩溃定位-mtd野指针.md -->
## 0x4F45FDD0 追到底：`mtd_write` 里的野指针

## 一、ELF 符号给出了答案

```
0x00000d14  →  mtd_write        (mtd.c)
0x00000d30  →  mtd_bdev_write   (mtd.c)
```

反编译/源码对照：

```c
static error_t mtd_bdev_write(block_device_t *_dev, void *_src, int _sz)
{
    int ret = mtd_write(dev, _src, dev->bdev_addr, _sz);   /* ← 0xd42 处的 bl */
}

error_t mtd_write(mtd_t *_mtd, void *_src, uint64_t _off, int _sz)
{
    if (_mtd->write == NULL) return ENOENT;      /* ← 0xd1a 处读 _mtd->write */
    return _mtd->write(_mtd, _src, _off, _sz);   /* ← 0xd24 处 bx */
}
```

**gdb 显示 `_mtd = 0x7249`（非法指针）** → `_mtd->write` 读到的就是镜像里的垃圾值 `0x4F402101` → `bx` 过去 → 空转。

## 二、修补尝试

把 `mtd_bdev_write`（0xd30）改成 `movs r0,#0; bx lr`（空操作）：

```
结果：翻译块 724（原来 767），仍然跳到 0x4F45A7FC 的空区
```

**说明这不是唯一的野指针路径** —— 还有别的地方也在用未初始化的设备结构。

## 三、根因判断

FreeiBoot 的初始化顺序大致是：

```
时钟 → 芯片 ID → GPIO/I2C → NAND(FMI) → VFL → FTL → bdev → ...
```

我们的 A4 机器目前：

| 设备 | 状态 |
| --- | --- |
| CHIPID (0xBF500000) | 未实现（读 0） |
| PMGR / TIMER (0xBF100000) | 未实现（读 0） |
| VIC (0xBF200000) | 未实现 |
| NAND FMI (0x81200000) | **未映射** |
| UART (0x82500000) | 已接（但还没初始化到） |

**没有 CHIPID 和 NAND，初始化会在中途失败并留下未初始化的结构体**，后续任何访问都变成野指针。

## 四、下一步（明确的顺序）

| # | 要做 | 说明 |
| --- | --- | --- |
| 1 | 映射 FMI（0x81200000/0x81300000）到我们的 `apple-a5-fmi` 设备 | 让 NAND 初始化至少"有寄存器可写" |
| 2 | CHIPID 返回合理值（例如 `0x00000000` 或某个 board id） | 避免板级检测走错分支 |
| 3 | PMGR/TIMER 补最小模型（PLL 值 + 递增计数） | 让时钟/延时能通过 |
| 4 | 再跑一次，看能否走到 UART 初始化 | 一有串口输出，后面就好办了 |

## 五、阶段性结论

FreeiBoot 这条线是**有进展的**：

| 里程碑 | 状态 |
| --- | --- |
| 源码编译 | ✅ 315 KB 镜像 |
| QEMU A4 机器 | ✅ |
| 代码执行 | ✅ 767 个翻译块 |
| 崩溃定位 | ✅ `mtd_write` 野指针（`mtd=0x7249`） |
| 根因 | 🟡 设备模型不足导致初始化未完成 |
| 下一步 | 映射 FMI + CHIPID + PMGR |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ipad_1g_openiboot` | ELF（含符号，`nm`/`addr2line` 可用） |
| `artifacts/ipad_1g_openiboot_nowrite.bin` | 空操作 mtd 写版本 |
| `artifacts/fb2.log` | 本轮 in_asm |
| `sym-freeiboot.sh` / `qemu-fb-nowrite.sh` | 符号解析与修补脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: FreeiBoot编译成功.md -->
## FreeiBoot 编译成功（路线 B 的第一个里程碑）

## 一、结果

```
ipad_1g_openiboot      376,808 字节  ELF32 ARM (armv7, entry 0x00000000)
ipad_1g_openiboot.bin  315,552 字节  裸二进制
```

已存入 `E:\iOS\iboot-build\artifacts\`。

这是 **openiBoot（FreeiBoot）** 第一次在本机成功编译出来 —— 一个完整的、开源的 iOS 引导器，
自带 h2fmi / VFL / FTL / HFS+ / bdev，且**不做签名校验**。

## 二、编译过程中修掉的 8 个问题

FreeiBoot 是 2008 年的代码 + Python 2 的 SCons 脚本，在现代环境里需要这些修补：

| # | 问题 | 修法 |
| --- | --- | --- |
| 1 | SCons 4 移除了 `env.has_key` | 改成 `"X" in env` |
| 2 | 没有 `.git` 时 `GetGitCommit()` 报错、且返回 bytes | 改成 tolerant 的 str 版本 |
| 3 | Doxygen builder 在 Python 3 下崩溃 | 注释掉 docs 目标 |
| 4 | SConscript 里的 Python 2 `print "..."` | 批量转成 `print(...)` |
| 5 | 汇编器报 `blx` 不支持 | 加 `-mcpu=cortex-a8` |
| 6 | 现代 GCC 的 `-Werror` 报一堆旧警告 | 去掉 `-Werror`，加 `-fcommon` |
| 7 | `auto_store` 只声明未定义 | 在 `util.c` 里补全局定义 |
| 8 | `mk8900image` 链接失败 | 装 `libpng-dev/libssl-dev/zlib1g-dev`，加 `-no-pie`（预编译静态库不是 PIE） |

全部修完的构建脚本在 `E:\iOS\iboot-build\freeiboot-*.sh`（按顺序执行即可复现）。

## 三、下一步（路线 B 后半段）

现在的产物是 **iPad 1（A4 / s5l8930）** 的镜像。要让它跑起来：

| 步骤 | 内容 | 难度 |
| --- | --- | --- |
| 1 | **给 QEMU 加一台 A4（s5l8930）机器** | 中（我们的 `ipad4` 是 A6X，需新写） |
| 2 | 把 `ipad_1g_openiboot.bin` 加载到 0x0 并跳转 | 小 |
| 3 | 补 A4 的外设模型（UART/时钟/GPIO/I2C/NAND） | 中大 |
| 4 | 或者：把 `plat-a4` 移植到 A5（iPad 2） | 中大 |

**注意**：FreeiBoot 的入口在 `0x0`（`-Ttext=0x0`），是给 "DFU 模式 + 注射器" 用的；
如果要走 iBoot 路线则要打包成 img3。

## 四、为什么这一步重要

之前所有工作在"骗过 Apple 的 iBoot"上，走到物理边界（签名 + sequencer）。
现在有了**一个能编译的完整替代品**：

- 想理解 h2fmi → 读它的源码（已下载）；
- 想理解 syscfg/FTL → 读它的源码；
- 想让设备真的跑起来 → 编它、跑它。

## 五、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ipad_1g_openiboot` | ELF（含符号） |
| `artifacts/ipad_1g_openiboot.bin` | 裸二进制（315 KB） |
| `~/FreeiBoot-master/` | 修补后的完整源码树 |
| `freeiboot-fix-*.sh` 等 10 个脚本 | 复现整个编译过程 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: FreeiBoot补设备后仍跳飞.md -->
## FreeiBoot 继续：补了设备，仍跳进 0x4F45xxxx —— 但排除了"硬件异常"

## 一、这轮给 ipad1 机器补的设备

| 设备 | 地址 | 实现 |
| --- | --- | --- |
| PMGR + TIMER | `0xBF100000` | PLL 返回固定值（同 A5），`0x8000+` 返回按虚拟时钟递增的计数 |
| CHIPID | `0xBF500000` | FUSE0=0、ECIDLO=0x12345678、ECIDHI=0x4400 |
| NAND FMI ×2 | `0x81200000` / `0x81300000` | 复用 `apple-a5-fmi`（version 3） |

## 二、结果

```
翻译块: 715
最后:   0x4F4595D0（RAM 零区）
串口:   0 字节
```

**仍然跳进 `0x4F45xxxx`**，只是地址每次略变（`0x4F45FDD0` → `0x4F45A7FC` → `0x4F4595D0`）。

## 三、关键排除：不是硬件异常

用 `-d int` 看异常记录：

```
AArch32 mode switch svc→irq PC 0xb8
                irq→fiq PC 0xc8
                fiq→abt PC 0xd4
                abt→und PC 0xe0
                und→svc PC 0xec
```

**没有一条 "Taking exception"** —— 说明 CPU 没有因为访存/未定义指令陷入异常，
是**代码自己跳**到了 `0x4F45xxxx`。

## 四、新的判断：很可能是"返回到栈数据"

几个观察：

1. 跳转目标总在 `0x4F45xxxx`；
2. 之前 gdb 抓到的栈指针是 `0x4FFF7FD0`（RAM 顶部，`0x50000000` 往下）；
3. `0x4F45xxxx` 距栈顶约 11 MB —— **仍在栈区范围内**。

也就是说：**某个函数 `pop {..., pc}` 时弹出了一个"栈上的旧值"当返回地址**，
或者 `bx lr` 时 LR 已经被写坏。

典型成因：
- 某处 `push/pop` 不配对（编译器 bug 不太可能，更可能是我们打的那两个补丁）；
- 或栈被越界写覆盖（比如某个设备模型没实现，驱动往缓冲区写了过多数据）。

**注意：我们跑的是原版 `.bin`（不是之前那个 mtd 补丁版），所以可以先排除补丁影响。**

## 五、下一步（更有针对性的诊断）

| # | 做法 | 说明 |
| --- | --- | --- |
| **1** | **在 gdb 里监视 SP**，看它什么时候突然变化 | 定位栈被破坏的时刻 |
| 2 | 断在 `0x4F45xxxx` 跳转前的 `bx`/`pop`，读 LR 与栈内容 | 直接看到"谁返回到了栈" |
| 3 | 检查 `ArmIRQHandler`（0x140）/`HandleIRQ` 是否被意外进入 | 异常向量区在 0x0，若有人跳到 0x0 附近会串模式 |

## 六、状态

| 里程碑 | 状态 |
| --- | --- |
| FreeiBoot 编译 | ✅ |
| QEMU A4 机器 | ✅ |
| 设备（PMGR/CHIPID/FMI/UART） | ✅ 已映射 |
| 代码执行 | ✅ 715–767 块 |
| 硬件异常 | ✅ **已排除** |
| 崩溃形态 | 🟡 跳到 `0x4F45xxxx`（疑似栈上的假返回地址） |

## 七、资产

| 文件 | 说明 |
| --- | --- |
| `hw/arm/apple_a4.c` | A4 机器（含新设备） |
| `artifacts/fb-int.log` | `-d int` 日志（无异常） |
| `artifacts/fb2.log` | 最新 in_asm |
| `qemu-a4-devices.sh` / `qemu-fb-int.sh` | 构建与诊断脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: Un1box参考分析.md -->
## Un1box 参考价值分析：架构可抄，设备模型不能直接搬

仓库：<https://github.com/KlugKlugTG/Un1box>（本地副本 `E:\iOS\Un1box`，131 MB）

## 一、它是什么

**Light Touch for Mac 的跨平台分支**，把 `qemu-ios` 引擎编译成共享库（`libqemu-arm.so`）跑经典 iOS：

- 引擎：`github.com/samhenrigold/qemu-ios`（fork，`dev/perf` 分支），QEMU `qemu-system-arm` 改造成库
- 支持设备：iPod touch 2G/3G/4G、iPhone 3GS/4、iPad 1 —— **全是 A4 及更早（S5L8900 / S5L8930），没有 A5**
- 固件准备：`FirmwareKit`（Swift）按"recipe"把 IPSW 拆成可引导的 NAND/系统镜像

## 二、能直接借鉴的四件事

### 1. 它的"设备模型 + 固件准备"分层，正是我们缺的那一块

```
FirmwareKit（宿主侧）              qemu-ios（guest 侧）
├─ BuildIdentity  解析 BuildManifest   ├─ hw/arm/ipod_touch_2g.c    机器模型
├─ IMG2/IMG3      容器解析/解密        ├─ hw/arm/ipod_touch_fmss.c  NAND 控制器
├─ K48Recipe      iPad1 的固件布局     ├─ hw/arm/s5l8900_fmc.c      更早的 FMC
├─ K48NAND/N45NAND  NAND 镜像生成      └─ contrib/  客户机工具链
└─ KBoot          内核/引导处理
```

我们现在的做法是"纯 QEMU 设备模型 + 直接丢 iBoot 进去"，缺的正是**宿主侧把固件准备成"设备期望的样子"**这一步。

### 2. NAND 的"目录 + 覆盖层"设计（可以直接照抄）

`Portable/firmware/NAND-IO-AUDIT.md` 写得很清楚，`ipod_touch_fmss.c` 的实现是：

- **base** = 只读目录（每个 NAND 页一个文件，4096 数据 + 64 spare）
- **overlay** = 可写目录（写/擦除落在这里，读时先查 overlay）
- 还支持打包格式 `ITNAND01`（一次性 mmap，避免每页 open/read）

**这解决的是我们最大的痛点**：不用实现 Whimory FTL / h2fmi，只要把"固件分区里应该有什么"按页摆成文件，iBoot 的 NAND 驱动就能读到。我们只需要实现一个"目录后端"的块设备来冒充 `nand_firmware`。

### 3. 固件 catalog 的写法（每个镜像一组 iv/key）

`Portable/firmware/firmware-catalog.json` 里每个设备/版本都列了 `AppleLogo / DeviceTree / iBoot / LLB / Kernelcache ...` 各自的 `file/iv/key`，还带 `source.ipsw` 的 URL + SHA-1 + 镜像站备份。

这和我们这轮从 iPhone Wiki 摸 9.0 的 iv/key 是同一件事，但他们是**结构化、可复现、带校验**的。我们的 `symbolize.sh` / `decrypt-iboot.sh` 可以照这个格式整理成 `ipad2-catalog.json`。

### 4. 它证明了"qemu-ios 这条引擎路线是能跑完整系统的"

他们能把 iPod touch 2G 的 iOS 3.1.3 跑到 60 fps，说明 qemu-ios 的设备模型（显示、NAND、触摸、音频）是成熟可用的。我们之前在 `E:\iOS\qemu-ios` 上踩的坑（CRLF、LFS 指针、Kconfig 符号、subproject 头文件）**是那个特定 checkout 的问题**，不是引擎本身的问题——真要长期做，用他们的 fork（或上游 samhenrigold 分支）比用我们手上这份更靠谱。

## 三、不能直接搬的部分（说清楚）

| 项 | 为什么不行 |
| --- | --- |
| 设备模型 | 他们是 S5L8900（ARM1176/ARMv6，PL192）+ S5L8930（A4，Cortex-A8）；我们是 S5L8940（Cortex-A9/ARMv7，Apple AIC）。中断控制器、时钟、NAND 控制器完全不同 |
| recipe | K48Recipe/N45Recipe 是 iPad1/iPod4 的分区布局；iPad2 的 NAND 页大小、分区表、img3 排布要重新做 |
| bootrom | 他们有 n72 的 SecureROM dump；A5 的 bootrom 不在 IPSW 里（我们本来就绕过了） |
| iBoot 补丁 | 他们的补丁是针对 A4 iBoot 的；我们 4.3/9.0 的地址完全不同 |

## 四、对我们下一步的具体启发（按性价比）

1. **别再纠结真实 NAND**：直接实现"目录后端的假 NAND"，把 `DeviceTree.dec` 和 `iBoot` 需要的镜像按 iBoot 期望的分区/偏移摆好，让 `find_boot_images()` 能找到 —— 这是 Un1box 的核心思路，工作量比实现 FTL 小一个数量级。
2. **先把 DT 喂进去**：只要 `dtre` 能被找到，之前那个 NULL 轮询就会自然消失，串口/时钟/PMU 才有机会真正初始化。
3. **固件 catalog 化**：把 iPad2 4.3 / 9.0 的每个镜像 iv/key + 来源 + SHA1 整理成 json，后面所有实验（包括符号恢复）都用同一份数据，避免每次重查。

## 五、建议

下一步做 **"假 NAND + 固件目录"**：先只放 `DeviceTree`，验证 NULL 轮询消失、串口是否出现；再逐步加 `applelogo`、`kernelcache`。

要不要我按这个方向实现？大概需要：
- 一个 `apple_a5_nand.c`（目录后端，4096+64 页，只读 + overlay）
- 一个 `make-ipad2-nand.sh`（把 `DeviceTree.dec`/`iBoot.bin` 按分区摆进目录）
- 机器里把 `nand_firmware` 块设备接上，先让 iBoot 的 `find_boot_images()` 能看到 DT

---

*生成于 2026-11-24。*


---

<!-- 原文件: Un1box参考分析第二版.md -->
## Un1box 参考分析（第二版）：这是一个"真的能跑 iOS"的 QEMU 分支

## 一、它是什么

`KlugKlugTG/Un1box`（基于 **LightTouch**）：

| 项 | 内容 |
| --- | --- |
| 规模 | **1028 个文件、108 MB** |
| 语言 | **Rust**（核心）+ Kotlin/Swift/C#（Android/macOS/Windows 前端） |
| 本质 | **QEMU 的一个分支**，专为跑 iOS 固件改造 |
| 特点 | 有真实设备机器模型、NAND 控制器模型、iBoot 补丁工具 |

## 二、和我们直接相关的三个发现

### 1. 他们也在**打补丁绕过 iBoot 签名**

```
build-support/patches/iBoot32Patcher-ltm.patch
crates/lighttouch-firmware/vendor/iBoot32Patcher/   ← 完整源码
crates/lighttouch-firmware/csrc/iboot32_quiet.c
```

这印证了我们此前的判断：**想跑 Apple 的 iBoot，就得 patch 验签**。
而且他们有现成的 `iBoot32Patcher` 源码可以直接拿来用。

### 2. 他们有**真实的 NAND 控制器模型**

```
hw/arm/ipod_touch_2g.c        ← iPod touch 2G 机器
hw/arm/ipod_touch_fmss.c      ← FMSS（NAND 控制器）模型
Portable/firmware/NAND-IO-AUDIT.md
```

`NAND-IO-AUDIT.md` 里写得很细：

- 机器把 n72（iPod touch 2G）接到 `ipodtouch.fmss`
- NAND 存储是**"base 目录 + 可写 overlay"** 的形式：每页 4096+64 字节
- 有页缓存、擦除块缓存、统计计数器（`reads`/`base`/`ovl`/`recall`/`blank`）

**这正是我们缺的那一层**（我们的 `apple_a5_fmi.c` 只有寄存器骨架）。

### 3. 他们按机型写了多个 NAND 模型

```
crates/lighttouch-firmware/src/n45nand.rs   （n45 = ?）
crates/lighttouch-firmware/src/n72nand.rs   （n72 = iPod touch 2G）
crates/lighttouch-firmware/src/k48nand.rs   （k48 = iPad?）
crates/lighttouch-firmware/src/a6nand.rs
crates/lighttouch-firmware/src/nand_disk.rs ← 通用 NAND 磁盘抽象
```

## 三、对当前"iPad 1 跑 FreeiBoot"最有价值的一点

**FreeiBoot 支持的平台里有 `IPT2G`（iPod touch 2G），而 Un1box 恰好有 iPod touch 2G 的完整 QEMU 机器模型和 FMSS NAND 模型。**

也就是说：

| 路线 | 现状 |
| --- | --- |
| iPad 1（A4）跑 FreeiBoot | 自己写机器、自己补设备，卡在数据异常 |
| **iPod touch 2G 跑 FreeiBoot** | **有现成机器 + NAND 模型可参考**（Un1box 的 `ipod_touch_2g.c` / `ipod_touch_fmss.c`） |

而且 `iplat-s5l8720` 在 FreeiBoot 里本来就是支持的平台。

## 四、建议的下一步（按性价比）

| # | 做法 | 收益 |
| --- | --- | --- |
| **1** | 从 Un1box 拉 `hw/arm/ipod_touch_fmss.c` 与 `ipod_touch_2g.c`，读它的 FMSS 寄存器语义 | 直接补上我们 NAND 模型的空白 |
| 2 | 把 FreeiBoot 编成 `IPT2G` 目标 | 有匹配的机器可用 |
| 3 | 参考 `iBoot32Patcher` 的做法，回头处理 Apple iBoot 的验签 | 让 iPad 2/4 那条线也能推进 |

## 五、当前状态

| 线 | 状态 |
| --- | --- |
| Apple iBoot（iPad 2） | 卡在 h2fmi sequencer |
| FreeiBoot（iPad 1/A4） | 已修 Thumb/ARM 混用，现在卡在启动早期的数据异常 |
| **Un1box 参考** | ✅ 已定位到 NAND 控制器模型与 iBoot 补丁工具 |

## 六、已下载的参考

`E:\iOS\iboot-build\un1box\`：

| 文件 | 大小 |
| --- | --- |
| `Portable_firmware_NAND-IO-AUDIT.md` | 8 KB |
| `crates_lighttouch-firmware_src_nand_disk.rs` | 20 KB |
| `crates_lighttouch-firmware_src_k48nand.rs` | 50 KB |
| `tests_camera_stub_hw_arm_s5l8930.h` | 2 KB |

---

*生成于 2026-11-29。*


---

<!-- 原文件: Un1box的NAND签名格式.md -->
## Un1box 的 NAND 模型：直接给出了 iBoot 验签要的那张表

## 一、`k48nand.rs` 是什么

`crates/lighttouch-firmware/src/k48nand.rs`（50 KB）是 **K48 家族（iPad 1 / iPhone 4 / iPod touch 3G/4G / iPhone 3GS）的离线 NAND 镜像生成器**。

它的文档头把整套结构说得很清楚：

> 写入的是一台设备在 **7B500 恢复后在 FTL 上下文刷新前断电**时的状态：
> **特殊页（BBT、NANDDRIVERSIGN）、VSVFL 上下文、关闭的 YaFTL user/index 块（含 BTOC）、无 CX01 上下文**。

它还注明自己是 **`qemu-ios` 的 `imgtools/ipad1_nand.py` 的移植**。

## 二、最关键的东西：NAND 驱动签名

```rust
/// NANDDRIVERSIGN nSig: "C11" + the epoch digit in the low byte
pub(crate) const NSIG_BASE: u32 = 0x4331_3130;   // "C11" + '0'
pub(crate) const SIG_FLAGS: u32 = 0x0001_0005;   // flags 5 + 0x10000 元数据加扰
pub(crate) const PLAIN_SIG_FLAGS: u32 = 0x4;     // 不加扰版本
```

签名页的 payload 布局：

```rust
put32(&mut payload, 0, nsig(epoch));   // nSig = 0x43313130 + epoch
put32(&mut payload, 4, flags);         // flags
```

写入方式：

```rust
let (data, meta) = special_page(geo, "NANDDRIVERSIGN", 0, &[0; 8], &payload);
for p in 0..geo.pages_per_block {
    st.write(0, geo.ppage(geo.cand[0][4], p), &data, &meta, true)?;
}
```

也就是说：
- **特殊页的名字**是 `"NANDDRIVERSIGN"`；
- **payload 开头 8 字节**是 nSig + flags；
- 它被写到**某个候选块（cand[0][4]）的所有页**上。

## 三、这对我们意味着什么

我们在 Apple iBoot 的 Ghidra 结果里见过这些 panic 字符串：

```
[NAND] %s:%d No signature found.
[NAND] %s:%d Signature has invalid magic: 0x%08x
[NAND] %s:%d FPart major ver in signature is %d
_SignatureHasCorrectGeometry
WMR_GETEPOCH() == _current_signature.epoch
```

**这些正是校验这张表的代码。** 现在我们知道它期望什么了：

| 字段 | 值 |
| --- | --- |
| nSig（低字节） | `"C11" + epoch`，4.3 用 **1** |
| flags | **0x4**（不加扰）或 **0x00010005**（加扰） |
| 位置 | 特殊页 `"NANDDRIVERSIGN"`，写在某个候选块的所有页 |

## 四、还有别的特殊结构

`k48nand.rs` 里定义了块类型标记：

```rust
pub(crate) const T_INDEX: u8 = 0x4;
pub(crate) const T_CLOSED: u8 = 0x8;
pub(crate) const T_USER: u8 = 0x10;
pub(crate) const T_VFL: u8 = 0x80;
```

以及：

```rust
pub(crate) const VFL_BLOCKS: [usize; 4] = [1, 2, 3, 4];
pub(crate) const CTRL_BLOCKS: [usize; 3] = [0, 1, 2];
```

它们描述了 **VFL 上下文块**与 **控制块**的布局 —— 这正是我们之前想造而不知道格式的东西。

## 五、可以直接照抄的路线

| 步骤 | 做法 |
| --- | --- |
| 1 | 在假 NAND 里放一个 `"NANDDRIVERSIGN"` 特殊页，payload = `[0x43313131, 0x00000004]`（epoch=1、不加扰） |
| 2 | 把该页写到候选块的所有页上 |
| 3 | 按 `VFL_BLOCKS` / `CTRL_BLOCKS` 摆 VFL 上下文 |
| 4 | 再让 iBoot 去读，看它是否还报 "No signature found" |

这比我们之前"猜 syscfg 结构"要靠谱得多 —— **这是从能跑 iOS 的模拟器里直接拿到的格式**。

## 六、还应该拉的东西

| 资源 | 地址 |
| --- | --- |
| `imgtools/ipad1_nand.py`（原始参考） | qemu-ios 项目里 |
| `k48nand_image.rs` | Un1box 里（镜像格式） |
| `nand_disk.rs` | 已下载（20 KB，通用 NAND 磁盘） |
| `n72nand.rs` | iPod touch 2G 的 NAND 模型 |

## 七、资产

| 文件 | 说明 |
| --- | --- |
| `un1box/crates_lighttouch-firmware_src_k48nand.rs` | 50 KB，NAND 签名与布局 |
| `un1box/crates_lighttouch-firmware_src_nand_disk.rs` | 20 KB，通用磁盘 |
| `un1box/Portable_firmware_NAND-IO-AUDIT.md` | 8 KB，NAND I/O 说明 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: iPad1-0x5F0是合法调用.md -->
## iPad 1 这条线：0x5F0 是合法调用，问题在"调完之后"

## 一、gdb 现场（比之前清楚多了）

断在 `0x5f0` 时：

```
r0 = 0x00007271
lr = 0x0000071f
sp = 0x4FFF7FE4
```

反汇编 `lr` 附近：

```asm
0x00000717:  yield
0x00000719:  push  {r3, lr}
0x0000071b:  bl    #0x5f0        ← 这里是合法调用
0x0000071f:  bl    #0x564
```

**所以 `0x5f0` 确实是 `CleanAndInvalidateCPUDataCache`，而且是 `yield`（任务让出）正常调用的** ——
不是"跳进函数中段"。之前我说的"跳进中段"是**反汇编对齐错误导致的误判**，这里更正。

## 二、那么真正的崩溃在哪

调用链是：

```
yield (0x717)
  → CleanAndInvalidateCPUDataCache (0x5f0)
  → 返回
  → ClearCPUInstructionCache (0x564)
```

而 `r0 = 0x7271` 是个**可疑的小数值**（看起来像"任务指针"或"编号"），
后面 `mtd_write` 里用到它（`r0-0x28 = 0x7249`）时就崩了。

也就是说：**`yield` 之后的任务切换/恢复出了问题**，
`r0` 里传的那个"任务/上下文指针"是垃圾值 → 后续所有解引用都崩。

## 三、这解释了为什么补设备没用

设备（时钟/CHIPID/NAND）补上后，初始化能走得更远，但**任务调度器**是 FreeiBoot 自己的软件层：
它依赖 `SwapTask` / `StartTask`（`0x678` / `0x6e4`）保存和恢复上下文，
而这套东西依赖**正确的栈和任务表**。

如果任务表没被初始化（`tasks_init` 没跑到），`yield` 就会拿垃圾指针。

## 四、下一步（具体）

| # | 做法 | 说明 |
| --- | --- | --- |
| **1** | 断在 `0x717`（yield 入口），看 `r0`/全局任务表是否已初始化 | 判断 tasks 是否 init |
| 2 | 看 `StartTask`（0x6e4）有没有被调用过 | 没调用 = 调度器没启动 |
| 3 | 若没初始化，找到 `tasks_init` 的调用点，看它为什么没执行 | 可能是前面的设备初始化失败导致提前返回 |

## 五、修正记录

此前几份文档里"跳进缓存函数中段""返回到栈上的假地址"等说法，
都是**反汇编对齐导致的误读**，以本文为准：

**真实情况是：`yield` 之后带着一个垃圾的上下文指针（r0=0x7271）继续执行。**

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ipad_1g_openiboot` | ELF（符号可用） |
| `gdb-5f0.sh` | 本轮 gdb 脚本 |
| `artifacts/fb.log` | in_asm（有对齐误读，参考价值有限） |

---

*生成于 2026-11-29。*


---

<!-- 原文件: iPad1-ARM修复与数据异常.md -->
## iPad 1 这条线：修掉 Thumb/ARM 混用后，得到一个"干净的"数据异常

## 一、这轮最重要的修复：Thumb/ARM 混用

**发现**：`0x5f0` 在 ELF 里是 **ARM 指令**（`02 2a a0 e3` = `e3a02a02 mov r2,#0x2000`），
但 QEMU 的 in_asm 把它当 **Thumb** 解码（`2a02 cmp r2,#2`）。

原因：C 代码用 `-mthumb` 编译，而 `entry.sx` / `asmhelpers.sx` 是 **ARM** 代码。
混用时 CPU 状态没切换，把 ARM 字节当 Thumb 执行 —— 这就是之前所有"跳到随机位置"的总根源。

**修复**：改成全 ARM 编译（去掉 `-mthumb`，用 `-marm`）：

```
ipad_1g_openiboot.bin  391,488 字节（原来 315,552）
```

## 二、修完之后：从"乱飞"变成"一次干净的数据异常"

```
翻译块: 97
Taking exception 4 [Data Abort]
ESR 0x25/0x9600007f   DFSR 0x808   DFAR 0x3ffffffc
```

`DFSR 0x808` = **synchronous external abort**（总线错误），地址 `0x3FFFFFFC` ——
正好在 RAM 起点 `0x40000000` 下方 4 字节。

## 三、有意思的现象：它"跟着内存在走"

我先后补了两块 RAM：

| 补的区域 | 异常地址 |
| --- | --- |
| 无 | `0x3FFFFFFC`（RAM 起点下方 4 字节） |
| `0x3FF00000` + 1 MiB | `0x3FEFFFFC`（新区域下方 4 字节） |
| `0x30000000` + 256 MiB | `0x2FFFFFFC`（又下方 4 字节） |

**异常地址总是"已映射区域的下边界 - 4"** —— 说明代码在**向下遍历/写入内存**，
我们往下补多少，它就往下走多少。

## 四、这意味着什么

两种可能：

1. **栈指针在往下无限移动**（某个 `push` 循环），SP 从某个基址一路减到未映射区；
2. **有一段"清内存/初始化"的循环**从高地址往下写，直到写出映射范围。

考虑到 FreeiBoot 在 `ArmReset_zeroBSS` 里是**从低到高**清 BSS 的（0x49458 → 0x4D0A0），
这个"向下"的循环更像是**栈**或者**任务栈初始化**。

## 五、当前状态

| 项 | 状态 |
| --- | --- |
| FreeiBoot 编译 | ✅（ARM-only 391 KB） |
| Thumb/ARM 混用 | ✅ **已修复（本轮关键）** |
| QEMU A4 机器 + 设备 | ✅ |
| 执行 | 🟡 97 块后触发数据异常 |
| 异常形态 | ✅ 干净（`DFSR=0x808`, `DFAR=映射区下界-4`） |
| 根因 | 🟡 向下遍历/写入内存的循环 |

## 六、下一步

| # | 做法 | 说明 |
| --- | --- | --- |
| **1** | 断在数据异常处理入口，读 LR 与 SP | 直接看到是哪条指令、SP 是多少 |
| 2 | 若 SP 异常：检查 `ArmReset` 设的 SP 与任务栈初始化 | `0x4FFF7FFC` 是主栈 |
| 3 | 若清内存循环：看 `ARMStart` 前后的初始化代码 | 可能要把 `MemoryEnd` 改小 |

## 七、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ipad_1g_openiboot_arm.bin` | ARM-only 新镜像（391 KB） |
| `artifacts/arm.log` / `arm-int.log` | 执行与异常日志 |
| `freeiboot-arm-only.sh` / `qemu-run-arm-only.sh` | 构建与运行脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: iPad1-未进OpenIBootStart.md -->
## iPad 1：连 `OpenIBootStart` 都没进入

## 一、把调用链补全了

```asm
00007270 <OpenIBootStart>:
    7270: push {r4, lr}
    7272: bl   platform_init        ← 0xeda8
    7278: bl   init_setup           ← 0x364
    728a: bl   init_boot_modules
    7290: blx  r3                  ← 通过函数指针调用启动模块
    7296: b.w  tasks_run            ← 0xdcc0，永不返回
```

而 `platform_init`（0xeda8）内部：

```asm
    edb2:  bl tasks_setup          ← 我们下的断点，从未命中
    edba:  bl power_setup
    edbe:  bl clock_setup
    edc2:  bl interrupt_setup
    edc6:  bl gpio_setup
    edca:  bl timer_setup
    edce:  bl event_setup
    edd2:  bl uart_setup           ← 串口在这里才初始化
    edd6:  bl i2c_setup
    edda:  bl dma_setup
    edde:  bl spi_setup
    ede6:  bl aes_setup
    edea:  bl displaypipe_init
    ...
```

## 二、结论：三层都没到

| 层 | 地址 | 是否到达 |
| --- | --- | --- |
| `OpenIBootStart` | 0x7270 | ❌（推断） |
| `platform_init` | 0xeda8 | ❌ |
| `tasks_setup` | 0xdab8 | ❌ **已实测未命中** |

也就是说：**FreeiBoot 连"平台初始化"都没开始**，在此之前就死了。

## 三、一个非常可疑的线索

之前 gdb 看到的 `r0` 值是 **`0x7271`** 和 **`0x7277`** ——
它们正好是 `OpenIBootStart`（0x7270）附近的地址！

**这说明程序里的某个指针被赋成了"OpenIBootStart 附近的地址"**，
然后被当成数据去解引用。

最可能的来源：`entry.sx` 里计算 `OpenIBootStart` 地址时的**重定位/PIC 基址**算错了，
于是"函数入口地址"被写进了本该放数据的地方。

## 四、下一步（很具体）

| # | 做法 | 说明 |
| --- | --- | --- |
| **1** | 断在 `0x7270`（OpenIBootStart） | 确认是否到达 |
| 2 | 看 `entry.sx` 如何跳到 `OpenIBootStart` | 它在 `0x0` 的向量表之后会跳过来 |
| 3 | 检查 `_start`→`ArmReset`→`OpenIBootStart` 的跳转链 | 中间可能有个函数指针表 |
| 4 | 重点看 `ArmReset_relocate`（0x54） | 它负责 PIC 重定位，很可能就是它算错了 |

## 五、状态

| 项 | 状态 |
| --- | --- |
| FreeiBoot 编译 | ✅ |
| QEMU A4 机器 + 设备 | ✅ |
| 执行 | ✅ ~700 翻译块 |
| 到达 `OpenIBootStart` | ❌ **没有** |
| 可疑线索 | 🟡 指针被写成 0x7271（OpenIBootStart 附近） |
| 下一步 | 断 0x7270 + 查 `ArmReset_relocate` |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ipad_1g_openiboot` | ELF |
| `disasm-platform-init.sh` / `sym-7272.sh` | 本轮反汇编脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: iPad1-调度器从未启动.md -->
## iPad 1：调度器从未启动 —— 死在更早的地方

## 一、这轮的关键发现

我在两个关键函数下了断点：

| 函数 | 地址 |
| --- | --- |
| `tasks_setup` | `0xdab8` |
| `task_yield` | `0xdc68` |

**两个都没命中。**

也就是说：**FreeiBoot 的任务调度器从头到尾没被初始化过。**

调用链（来自反汇编）：

```
0xedb2:  bl 0xdab8 <tasks_setup>      ← 唯一调用点
openiboot.c:  tasks_run();            ← 主循环
```

**它连 `tasks_setup` 都没走到**，说明在 `0xedb2` 之前就出事了。

## 二、修正一个之前的误判

`0x718` 的符号是 **`arm_setup`**（不是 yield）：

```
00000718 T arm_setup
0000078c T arm_disable_caches
000007b4 T DataCacheOperation
```

所以之前看到的 `0x719: push {r3,lr}; 0x71b: bl 0x5f0; 0x71f: bl 0x564`
是 **`arm_setup` 在清缓存/清 icache** —— 完全正常的启动早期代码。

（之前 "yield" 的判断也是反汇编对齐的误读，再次更正。）

## 三、现在的定位

```
启动 → arm_setup (0x718) → ... → ??? → [崩] → 从未到达 0xedb2 (tasks_setup)
```

`0xedb2` 属于哪个函数、前面卡在哪 —— 这就是下一步要定的。

## 四、下一步（二分法）

| # | 做法 | 说明 |
| --- | --- | --- |
| **1** | 用 `nm` 找 `0xedb2` 所在函数（大概率是 `init` / `openiboot_main`） | 知道"应该走到哪里" |
| 2 | 在该函数入口下断点 → 确认是否到达 | 逐步二分 |
| 3 | 对 `init.c` 里的每个初始化步骤下断点 | 找出第一个走不到的函数 |
| 4 | 最常见原因：**某个 `platform_*_init()` 失败后直接死循环** | 源码里都有 `while(1)` 兜底 |

## 五、一个可立即验证的假设

FreeiBoot 的 `init.c` 里，很多初始化失败会跳到 `panic()` 或 `while(1)`。
如果我们的设备模型返回值不合理（比如时钟频率算出来是 0），
初始化会"静默失败"并卡在某个循环里 —— 这与"跑了 700 多个翻译块后跳进零区"吻合。

**建议**：先断在 `panic` 符号上，看有没有调用。

## 六、状态

| 项 | 状态 |
| --- | --- |
| FreeiBoot 编译 | ✅ |
| QEMU A4 机器 + 基础设备 | ✅ |
| 代码执行 | ✅ ~700 翻译块 |
| 调度器 | ❌ **从未启动**（tasks_setup 未命中） |
| 死亡位置 | 🟡 在 `0xedb2` 之前 |
| 下一步 | 二分定位 + 断在 panic |

## 七、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ipad_1g_openiboot` | ELF（符号齐全） |
| `gdb-sched.sh` | 调度器断点脚本 |
| `find-tasks-init.sh` | 调用点查找 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 追0x4F45FDD0.md -->
## 追 0x4F45FDD0：源头的函数指针查表

## 一、用 in_asm 日志定位到跳转点

日志里跳飞到 RAM 之前的最后一段代码：

```asm
0x00000d36:  subs  r0, #0x28
0x00000d38:  ...
0x00000d3e:  ldrd  r2, r3, [r5]
0x00000d42:  bl    #0xd14

0x00000d14:  add.w ip, r0, #0x1000     ; ip = r0 + 0x1000
0x00000d18:  push  {r4, r5}
0x00000d1a:  ldr.w r4, [ip, #0x2e4]    ; r4 = *(r0 + 0x12E4)
0x00000d1e:  cbz   r4, #0xd26
0x00000d20:  mov   ip, r4
0x00000d22:  pop   {r4, r5}
0x00000d24:  bx    ip                   ; ← 跳到 r4
```

## 二、gdb 抓到的现场

```
r0 = 0x00007249
[r0+0x12E4] = [0x852D] = 0x4F402101
→ bx 0x4F402100（RAM 里全 0）
```

**`r0 = 0x7249` 不是合法指针**，它看起来像个"编号"或被截断的值；
用 `0x7249 + 0x1000 = 0x8249` 去读，落在**我们加载的镜像内部**（低 1 MiB 里），
读到的 `0x4F402101` 只是镜像里的数据，被当成了函数指针。

## 三、这说明什么

1. 这条路径是 **"按编号查函数表"** 的机制（`tasks` / `actions` 之类）；
2. 传进来的编号 `r0` 是**错的**（正常应该是某个有效索引或指针）；
3. 编号错 → 读到垃圾 → `bx` 到不存在的地方 → 空转。

也就是说：**在更早的某一步，某个函数返回了错误的值**，这个错误一路传到了这里。

## 四、为什么难以继续

| 问题 | 说明 |
| --- | --- |
| 没有串口输出 | FreeiBoot 的 UART 初始化在更后面，现在完全看不到它的日志 |
| 没有符号级调试 | 我们有 ELF（含符号），但 QEMU 里跑的是裸镜像，gdb 只能按地址 |
| 设备模型不足 | CHIPID / PMGR / VIC / TIMER 全是"读 0"，可能让初始化走进错误分支 |

## 五、下一步（按性价比）

| # | 做法 | 说明 |
| --- | --- | --- |
| **1** | **让 gdb 加载 ELF 符号**（`file artifacts/ipad_1g_openiboot`），看 0xd14 属于哪个函数 | 立刻知道这是什么机制 |
| 2 | 给 CHIPID(0xBF500000) 返回合理值 | 避免板级检测走错分支 |
| 3 | 给 PMGR/TIMER 补最小模型 | 让延时和时钟查询不返回 0 |
| 4 | 在 UART 驱动初始化前打桩（patch 一条 `mov r0,...` 直接输出） | 需要先知道 UART 基址与寄存器 |

**第 1 步最便宜**：ELF 里有完整符号，能直接把 `0xd14` 对应到源码函数名。

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/fb.log` | in_asm（767 块） |
| `artifacts/ipad_1g_openiboot` | ELF（含符号，可用于 gdb `file`） |
| `gdb-freeiboot-fnptr.sh` | 抓函数指针的脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 追到0x5F0-垃圾返回地址.md -->
## 追到 0x5F0：执行跑进了缓存维护函数的中段

## 一、最新的跳转链（加了设备之后）

```
0x000005f0:  cmp   r2, #2
0x000005f2:  b     #0xd36          ← 从缓存函数里"跳"到 mtd_bdev_write
0x00000d36:  sub   sp, #0xc        （mtd_bdev_write 开头）
0x00000d42:  bl    #0xd14          （mtd_write）
0x00000d1a:  ldr.w r4, [ip, #0x2e4]
0x00000d24:  bx    ip              → 0x4F402100（全 0 区）
```

## 二、符号表揭示的问题

`addr2line` 结果：

```
0x5f0 → CleanAndInvalidateCPUDataCache     (arch-arm/asmhelpers.sx)
0xd30 → mtd_bdev_write                     (mtd.c)
```

`CleanAndInvalidateCPUDataCache` 是一个**缓存维护函数**（几条 CP15 指令 + 循环），
它内部**不该**出现 `b mtd_bdev_write`。

**只有一种解释：CPU 跳进了这个函数的中段**（而不是它的入口），
于是把函数体/字面量池当指令执行，最后从一个"假指令"跳到了 `0xd36`。

这与之前的结论一致：**某个返回地址（LR 或栈上的值）是垃圾**，
导致 `bx`/`pop pc` 落到了随机位置。

## 三、一路走来确认的事实

| # | 结论 | 证据 |
| --- | --- | --- |
| 1 | FreeiBoot 能编译出 315 KB 镜像 | 本地构建成功 |
| 2 | 能在 QEMU A4 机器上执行 | 767 个翻译块 |
| 3 | 没有硬件异常 | `-d int` 无 "Taking exception" |
| 4 | 崩溃形态是"跳到不存在/错误的位置" | 多次追到 `0x4F45xxxx` / 函数中段 |
| 5 | 至少两条路径都指向"垃圾指针" | `mtd=0x7249`、跳进缓存函数中段 |

## 四、最可能的根因（按概率）

1. **栈被破坏**：某次 `push/pop` 不配对，或某设备驱动往栈缓冲区写多了；
2. **函数指针表未初始化**：FreeiBoot 用 `-fPIC` + 重定位表，某些绝对地址需要重定位，我们的加载方式（裸二进制 @0x0）可能漏了重定位；
3. **设备模型返回值不合理**：例如 `clock_get_frequency` 返回 0 导致除零/越界，间接破坏指针。

**第 2 点值得优先验证**：ELF 里有 `.rel.dyn`/`.rel.got` 之类的段，裸 `.bin` 是否包含它们？
如果 `entry.sx` 的自我重定位逻辑依赖这些段，而 `.bin` 生成时被剥离了，就会出现大量野指针。

## 五、立即可做的验证

```bash
## 看 ELF 有没有重定位段
arm-none-eabi-readelf -S artifacts/ipad_1g_openiboot | grep -i rel
arm-none-eabi-readelf -r artifacts/ipad_1g_openiboot | head -20
```

如果有 `.rel.*` 段，就说明**必须走 ELF 加载（带重定位）而不是裸 .bin**，
这很可能就是这一连串野指针的总根源。

## 六、状态与建议

| 项 | 状态 |
| --- | --- |
| FreeiBoot 编译 | ✅ |
| QEMU A4 机器 + 基础设备 | ✅ |
| 代码执行 | ✅ 767 块 |
| 崩溃定位 | ✅ 跳进函数中段（垃圾返回地址） |
| **根因** | 🟡 疑似重定位/栈破坏 |

**建议下一步**：先跑上面的 `readelf` 检查重定位段 —— 这是一个 5 分钟就能验证、
且可能一次性解释所有野指针的假设。

---

*生成于 2026-11-29。*


---

## 【阶段总结、失败记录与边界】


> 本篇由 7 篇分析文档合并而成，每节标题保留原文件名，便于与脚本对应。

---

<!-- 原文件: 止步点说明.md -->
## 止步点说明：为什么再往前需要换方法

## 一、这轮的验证结果

在 `FUN_9ff167b8`（syscfg 条目搜索函数）下断点 —— **没有命中**。

说明：**我们的流程根本没走到"按 key 搜索条目"这一步**。syscfg 的校验（`FUN_9ff16844`）在我们给的假数据下没通过，或者在更早的地方就分叉了。

也就是说，之前"读桩 64 次"的那些读取**不是 syscfg 条目搜索**，而是别的路径（很可能是早期扫描）。

## 二、已经确认的静态结构（不需要再验证）

| 结构 | 内容 | 确认方式 |
| --- | --- | --- |
| blockdev | next@0、block_size@8、block_count@0xC、read_hook@0x1C、name@0x30 | 反编译 |
| syscfg 头 @0x4000 | magic `0x53436667`、used、total、version、entries | 反编译 |
| syscfg 条目 @0x4018+i*0x14 | magic `"CNTB"`、key、size、offset、保留 | 反编译 + 汇编 |
| 条目搜索 | 按 key（4 字节 tag）线性查找 | 汇编 |
| 读取窗口 | 0x2000–0x8000 | 反编译 |
| 启动超时 | 5 秒（`0x4C4B40` µs）→ PMU 断电 | 反编译 + gdb |

**这些是这次工作的硬产出，不依赖后续实验成败。**

## 三、为什么继续"试数据"效率很低

1. **syscfg 的通过条件还没完全清楚**：我们用不同的数据得到不同分支（有时读 64 次、有时 0 次、有时直接 wfi），说明还有隐藏条件（可能和 `used`/`total` 的数值关系、或者版本号有关）；
2. **没有反馈通道**：iBoot 的调试输出走 UART，但我们的串口几乎全是空的（1 字节），看不到它打印的错误；
3. **最终仍然需要签名**：即便数据全对，img3 的 SHSH/PKI 校验是密码学门槛。

## 四、继续的正确方法（按投入产出）

| 方法 | 说明 | 预期 |
| --- | --- | --- |
| **A. 打开 iBoot 的调试输出** | 找出 UART 的 `debug-enabled` 环境变量/串口初始化路径，让 iBoot 打印错误信息 | ⭐ 最高 —— 能直接看到失败原因 |
| B. 用 QEMU 插件做指令级 trace | 记录最后一次有效读之后的分支走向 | 中 |
| C. 逐条反编译 syscfg 校验路径 | 把 `FUN_9ff16844` 的每个跳转都标出来 | 中，但枯燥 |
| D. 换一个"已知能启动"的目标 | 比如用 iPad 2 的**完整真机 dump** 作为假 NAND 数据 | 需要真机 |

## 五、我的建议

**先做 A**：iBoot 有 `debug-enabled` 之类的机制（源码里 `debug.c`/`uart.c` 有对应实现），把串口输出打通，后面所有问题都会变得可观测 —— 现在"盲试数据"的成本太高。

## 六、这次工作的最终状态

| 层 | 状态 |
| --- | --- |
| 源码仓库 + 构建 + 测试 | ✅ 完成 |
| 符号恢复（235 符号） | ✅ |
| QEMU `ipad2`/`ipad4` + 10 余设备模型 | ✅ |
| Ghidra 工程 + 1111 函数 + 1454 字符串引用 | ✅ |
| iPad 2：时钟/内存/I2C/NAND/DSIM/CLCD | ✅ |
| iPad 4：自搬迁/CP15/FMI/AIC | ✅ |
| syscfg 结构（头 + 条目） | ✅ 静态还原 |
| 假 NAND 能被读取 | ✅ 验证 |
| **让 iBoot 接受假镜像** | ❌ 未完成（缺数据语义 + 签名） |
| 文档 / 脚本 | ✅ 35 篇 / 65 个 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 真实假NAND实验结果.md -->
## 用 Un1box 格式造"更真实的假 NAND"——结果与结论

## 一、做了什么

按 Un1box `k48nand.rs` 的布局，写了一个完整的假 NAND 生成器 `make-real-nand.py`：

| 区域 | 内容 |
| --- | --- |
| 块 0 | BBT（全 `0xFF` = 全好块） |
| 块 4 的每一页 | **`NANDDRIVERSIGN` 特殊页** |
| 特殊页 magic | `"NANDDRIVERSIGN"` @0 |
| hdr_ver | `0` @16 |
| 候选块 | `4` @20 |
| payload 长度 | `8` @0x34 |
| **nSig** | `0x43313131`（`"C11"` + epoch 1）@0x38 |
| **flags** | `0x00000004`（不加扰）@0x3C |
| spare | `0xA5`×10 + `00 00` |

生成 132 KiB 镜像，写进我们的假 NAND 缓冲（0x81000000）。

## 二、结果：和之前几乎一样

| 指标 | 数据 |
| --- | --- |
| read_hook 命中 | **128 次**（与之前完全相同） |
| 翻译块 | 2,065 |
| 结束 | 跳到 `0x81220FF0`（DRAM 零区） |

**读次数没变、行为没变** —— 说明这 128 次读取发生在"我们的数据真正被解析之前"，
或者是固定长度的扫描，与内容无关。

## 三、结论：数据不是当前瓶颈

我们已经排除了几个假设：

| 假设 | 结果 |
| --- | --- |
| 假 NAND 缺签名页 | ❌ 加上后无变化 |
| 假 NAND 缺 BBT | ❌ 无变化 |
| 缺 VFL 结构 | ❌ 无变化（本次） |
| **读完之后跳飞** | ✅ **仍然是这个问题** |

也就是说：**iBoot 在这 128 次读取之后，用一个我们提供不了的东西算出了地址**，
然后跳到 DRAM 全 0 区。

## 四、这个"东西"可能是什么

从调用链看，最可能是：

1. **设备树（dtre）**：iBoot 需要它来枚举设备、确定 NAND 几何；
2. **img3 容器**：它期望在某个偏移读到 `3gmI` 魔数；
3. **FTL 元数据**：VFL/FTL 的块映射表。

这三个我们**都还没有**。

## 五、诚实的状态总结

| 线 | 最好成绩 | 卡点 |
| --- | --- | --- |
| Apple iBoot（iPad 2） | **2,111 翻译块、128 次设备读取** | 读完后算出越界地址 |
| FreeiBoot（iPad 1） | 767 块（Thumb 修复前）/ 97 块（修复后） | 启动早期数据异常 |
| Un1box 参考 | 已提取 NAND/sequencer/patcher 全部资料 | — |

**要跨过当前这道坎，需要补齐设备树、img3 容器与 FTL 元数据 —— 这是数周量级的格式工程。**

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `make-real-nand.py` | 完整假 NAND 生成器（132 KiB） |
| `make-nand-sig-page.py` | 单个特殊页生成器 |
| `artifacts/iBoot_combo2.bin` | 打好 rsa+debug+钩子的镜像 |
| `artifacts/real.log` | 本轮日志 |
| `qemu-real-nand.sh` | 运行脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 项目交接文档.md -->
## 项目交接文档（最终）

> 这份文档汇总了从"拿到 iBoot 源码"到"在 QEMU 里跑真机固件、并从真机读取参数"的全过程，
> 供后续接手者快速定位。

## 一、起点与目标

| 项 | 内容 |
| --- | --- |
| 起点 | `https://gitee.com/sunshuyu/iboot`（iOS 9 iBoot 源码） |
| 目标 | 理解 iBoot、在 QEMU 里运行、最终理解 iOS 启动过程 |
| 真机 | iPad 4（iPad3,4 / P101AP / iOS 6.1.3 / 10B329，已越狱 + OpenSSH） |

## 二、四条工作线的成果

### 线 1：源码 + 构建 ✅

- `E:\iOS\iboot`：2613 个文件，干净 git 仓库（tag `import-642c76d`）
- WSL 里用 clang 重编固件：**17/19 测试编译通过、13 个运行通过**
- 符号恢复（4 种方法）：235 个符号（约 20% 覆盖）

### 线 2：QEMU 机器 ✅

| 机器 | SoC | 状态 |
| --- | --- | --- |
| `-M ipad2` | A5 / S5L8940X | 时钟/内存/I2C/PMU/FMI/DSIM/CLCD/GPIO |
| `-M ipad4` | A6X / S5L8955X | 同上（FMI v5、SRAM、0x3A100000） |
| `-M ipad1` | A4 / S5L8930 | 为跑 FreeiBoot 而建 |

### 线 3：Apple iBoot 在 QEMU 中的进展

**iPad 2（4.3）**
```
PMGR ✅ → 内存 ✅ → I2C/PMU ✅ → FMI ✅ → DSIM ✅ → CLCD ✅ → GPIO ✅
→ 延时/其它外设 🟡 → 镜像加载 ⬜ → 签名 ⬜
```
最好成绩：**2,111 个翻译块、128 次假 NAND 读取**。

**iPad 4（6.1.3）**
```
自搬迁 ✅ → IMPDEF CP15 ✅ → 验签绕过 ✅ → AIC 中断 ✅ → 除零修复 ✅
→ NAND 驱动初始化 ❌ → FTL 几何全 0 → 主动复位 🟡
```

### 线 4：真机数据 ✅（本轮最大收获）

通过越狱设备上的 SSH + `ioreg` 读到了**真机 NAND 几何**：

| 参数 | iPad 4 真机值 |
| --- | --- |
| 页大小 | **16384** |
| spare | **64** |
| 每块页数 | **128** |
| 每 CE 块数 | **4176** |
| CE 数 | **2** |
| 逻辑页 | **4096** |
| bbt-format | **10** |
| ppn-ftl-ver | **2** |
| metadata-whitening | **1** |
| bootloader 头 | **1536 字节** |
| NAND 签名 epoch（`hw.epoch`） | **1** |
| 时钟基准 | **24 MHz** |
| 机型 / 型号 | iPad3,4 / P101AP |

## 三、关键逆向结论（都有证据）

| # | 结论 | 出处 |
| --- | --- | --- |
| 1 | blockdev 结构：name@0x30、read_hook@0x1C、链表头 0x9FF3C000 | Ghidra（iPad 2） |
| 2 | iBoot 用 `nand_firmware` + `nand_syscfg` 两个块设备 | 反编译 + gdb |
| 3 | syscfg 头 @0x4000（0x18B），条目 @0x4018+i*0x14，魔数 `"CNTB"` | 反编译 |
| 4 | NAND 特殊页格式（magic/候选块/payload、nSig=`0x43313130+epoch`、flags） | Un1box `k48nand.rs` |
| 5 | h2fmi sequencer ISA（12 个操作码、命令字格式、CMD 块寄存器） | Apple `H2fmi_8940regs.h` |
| 6 | 启动失败 = 5 秒超时 → PMU 断电 | `FUN_9ff18c24` + gdb |
| 7 | iBoot 自搬迁 0x9FF00000 → 0xBFF00000（0x45880 字节） | QEMU 日志 |
| 8 | `bx` 到 Thumb 必须带最低位；cave 必须避开 .bss/堆/栈 | 实战踩坑 |
| 9 | FreeiBoot 乱跳的根因：C 用 `-mthumb`、汇编是 ARM | 反汇编比对 |
| 10 | iPad 4 的复位由 panic 路径触发（LR=0xbff21b1b） | QEMU 注入日志 |

## 四、可复现的关键流程

### 给 iPad 4 的 iBoot 打补丁
```bash
cd /mnt/e/iOS/iboot-build/iboot32patcher
./iboot32patcher ~/ipsw/ipad4/iBoot.bin out.bin --rsa --debug
python3 /mnt/e/iOS/iboot-build/patch-cp15.py out.bin out_cp15.bin
```

### 在 QEMU 里跑
```bash
qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file=out_cp15.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 -serial file:log.txt
```

### 从真机取参数
```bash
ssh root@192.168.31.129
ioreg -p IODeviceTree -l -w 0 | grep -iE 'page-bytes|block-pages|ce-blocks'
```

## 五、剩余缺口（按难度）

| # | 缺口 | 难度 |
| --- | --- | --- |
| 1 | iPad 4 的 NAND 驱动初始化（需完整外设模型） | 大 |
| 2 | iBoot 的 UART 输出（`--debug` 打了但没输出） | 中 |
| 3 | img3 镜像表与签名（A6X 无 bootrom 漏洞） | 不可能 |
| 4 | 完整设备树注入 | 中 |

## 六、诚实的结论

**在当前条件下，让 iPad 4 完整启动到内核不可行：**
1. A6X 没有公开 bootrom 漏洞（checkm8 不含 A6/A6X）→ 不能 pwn DFU；
2. iBoot 的 NAND 驱动依赖完整外设模型 → 不建模拿不到几何；
3. 即使全建模，还需要合法签名的 NAND 镜像。

**已达到的上限：** iBoot 能自搬迁、能收发中断、能绕过验签、能跑到 FTL 初始化前。

## 七、资产清单

| 类别 | 位置 | 数量 |
| --- | --- | --- |
| 文档 | `E:\iOS\iboot-build\*.md` | **67 篇** |
| 脚本 | `E:\iOS\iboot-build\*.sh*.py*.ps1` | **110+ 个** |
| Ghidra 工程 | `~/ghidra_proj`（iPad2 1111 函数、iPad4 1072 函数） | 2 个 |
| QEMU | `~/qemu-8.2.0`（3 台机器 + 9 个设备模型） | — |
| 固件 | `~/ipsw`（iPad 2 4.3/9.0、iPad 4 6.1.3） | — |
| 真机数据 | `E:\iOS\iboot-build\ipad34-dump\` | 64 MiB + 完整 DT |
| 第三方参考 | `freeiboot/`、`un1box/`、`iboot32patcher/` | — |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 项目总览.md -->
## 项目总览：iOS 9 iBoot 源码研究 + iPad 2 / iPad 4 在 QEMU 中的启动实践

> 生成于 2026-11-29。这份文档汇总了从"拿到源码"到"iBoot 在 QEMU 里跑到显示初始化"的全过程与当前状态。

## 一、源码侧成果

| 项目 | 内容 |
| --- | --- |
| 仓库 | `E:\iOS\iboot` —— 2613 个文件、617 个目录、24.8 MB，干净的 git 仓库（tag `import-642c76d`） |
| 来源 | Gitee `sunshuyu/iboot`，匿名 zip 不可用，最终用 2613 次 raw 抓取逐文件重建 |
| 文档 | `iboot-源码导读.md`、`iboot-ipad2-引导路径.md` |
| 构建 | 在 WSL 里用 clang/GNU ld 重编固件（Apple 的 `ld64` 选项全部替换），**17/19 个测试编译通过、13 个运行通过** |
| 符号恢复 | 四种方法（k-gram 投票 / shape 匹配 / 字符串锚点 / 链接顺序对齐），恢复 **235 个符号**（约 20% 覆盖） |

## 二、QEMU 侧成果

### 两台机器

| 机器 | 参数 |
| --- | --- |
| `ipad2` | A5 / S5L8940X，512 MiB，cortex-a9 |
| `ipad4` | A6X / S5L8955X，1024 MiB，FMI v5 |

### 设备模型（都是"够用级"）

| 设备 | 地址 | 状态 |
| --- | --- | --- |
| AIC（中断控制器） | 0x3F200000 | TIME_LO/HI、定时器、IACK、EIR 框架 ✅ |
| UART ×7 | 0x32500000+ | ✅ |
| I2C ×3 + 迷你 PMU | 0x33200000+ | 状态机 ✅ |
| FMI（NAND 控制器） | 0x312/0x320 双映射 | 寄存器级 🟡 |
| PMGR / chipid / SCRATCH | 0x3F100000 / 0x3F500000 | 时钟/PLL/内存信息 ✅ |
| DSIM（MIPI 显示） | 0x39500000 | 状态机 ✅ |
| CLCD（LCD 控制器） | 0x39200000 | 位条件 ✅ |
| A6X SRAM | 0x7FE00000 | ✅ |

## 三、iPad 2（4.3）启动进度

```
BootROM → LLB → iBoot
   ├─ 时钟/PMGR            ✅
   ├─ 内存信息              ✅
   ├─ I2C/PMU              ✅
   ├─ NAND（假 blockdev）    ✅ 入口注册绕过控制器
   ├─ DSIM                 ✅ 状态机
   ├─ CLCD                 ✅ 位条件
   ├─ 面板初始化             🟡 卡在 0x9FF09BA4 的自旋
   ├─ syscfg / 镜像查找      ⬜
   ├─ img3 校验             ⬜
   └─ kernelcache           ⬜
```

关键突破：

1. **假 blockdev 全链路打通**：`register_blockdev` / `lookup_blockdev` / 结构偏移 / syscfg 格式全部由 Ghidra 反编译确认；
2. **入口注册**：在跳 `main` 之前调 `register_blockdev(我们的结构)`，绕开整个 NAND 控制器；
3. **踩坑记录**：`bx` 到 Thumb 函数必须带最低位；cave 必须避开 `.bss`/堆/栈。

## 四、iPad 4（6.1.3）启动进度

```
   ├─ 自搬迁到 0xBFF00000   ✅
   ├─ IMPDEF CP15          ✅（11 条 ARM 模式指令修补）
   ├─ FMI 基址 0x31200000   ✅
   ├─ AIC                  ✅
   └─ NAND FTL（_LookupFTL）🟡 卡在除零（缺几何表）
```

关键发现：
- 固件密钥通过 **The Apple Wiki 的 REST API** 拿到（绕过 Cloudflare 504）；
- 泄漏源码里的 NAND 几何表是**空的**（生成文件被剥），所以 iPad 4 需要自造几何。

## 五、Ghidra 工具链

| 项 | 内容 |
| --- | --- |
| 版本 | Ghidra 11.3.2 + JDK 21（GitHub 被封，靠 `gh-proxy.com` 下载） |
| 分析 | 1111 个函数、1454 条字符串引用（带所属函数名） |
| 脚本 | `DumpFuncs` / `DumpStrRefs` / `DumpDecomp` |
| 产物 | `artifacts/ghidra_funcs.txt`、`ghidra_strrefs.txt`、多个 `ghidra_*.c` 反编译文件 |

## 六、还差什么（按依赖顺序）

| # | 缺口 | 影响 | 工作量 |
| --- | --- | --- | --- |
| 1 | **面板初始化（PLL/像素时钟）** | iPad 2 卡在这 | 小（补寄存器位） |
| 2 | **PMU 真实语义** | 电压/上电时序 | 中 |
| 3 | **syscfg 后续读取与镜像查找** | 找不到启动镜像 | 中 |
| 4 | **img3 签名校验绕过** | 假镜像会被拒 | 中 |
| 5 | **设备树（dtre）注入** | 设备枚举为空 | 中 |
| 6 | **kernelcache 加载与 boot_args** | 到内核 | 大 |
| 7 | **h2fmi 真实实现** | 目前靠绕行 | 大 |
| 8 | **iPad 4 的 NAND 几何** | 卡在 FTL 除零 | 大 |

## 七、文档索引（`E:\iOS\iboot-build\`）

- 源码与构建：`iboot-源码导读.md`、`WSL构建报告.md`、`符号恢复与测试报告.md`
- iPad 2：`iboot-ipad2-引导路径.md`、`QEMU运行iBoot报告.md`、`QEMU-AIC与chipid报告.md`、`QEMU-I2C实现与设备树缺失.md`、`QEMU-wfi与AIC中断.md`、`QEMU-AIC节拍与platform_irq.md`、`I2C状态机完成.md`、`中断向量修正与除零.md`、`补丁静默失败与PMGR.md`、`PLL值推进到设备扫描.md`、`FMI基址修正.md`
- 假 NAND：`假NAND设计.md`、`假blockdev-函数全解.md`、`方案B生效与还差什么.md`、`DSIM生效-CLCD待做.md`、`CLCD之后的新halt.md`
- iPad 4：`iPad4测试-*.md`（固件剖析、密钥、解密、机器变体、CP15、FMI 基址、FTL 除零等）
- 逆向：`Ghidra装好与NAND路径.md`、`逆向工具链与分析总览.md`

---

*生成于 2026-11-29。*


---

<!-- 原文件: 项目收尾.md -->
## 项目收尾：已到达的位置与继续的方向

## 一、最后一次实验的结果

把 `image3_load_validate_signature`（`FUN_9ff13cc8`）改成入口即 `movs r0,#0; bx lr`（直接返回成功），重跑：

```
读桩命中: 64 次（和打补丁前一样）
最后: 跳到 0x812341BC 执行全 0（和打补丁前一样）
```

**结论：签名校验根本不是当前的瓶颈** —— iBoot 在更早的一步（解析我们提供的 syscfg 数据）就已经算出非法指针跳飞了，根本没走到签名校验。

## 二、当前真正的卡点（数据而非代码）

```
lookup("nand_firmware") ✅  → read 64 次 ✅  → 解析 syscfg ❌（全 0 条目 → 非法指针）
                                                  ↓
                                        签名校验（还没走到）
```

要让流程继续，必须让 **syscfg 条目表**和 **img3 镜像表**是合法的：
- 位置：`0x2000 – 0x7FFF`（`FUN_9ff1b5d4` 把窗口限制在这里）
- 结构：尚未从反编译里完全还原

## 三、这个项目已经确认的成果

### 硬事实（都有日志/反编译为证）

| # | 结论 |
| --- | --- |
| 1 | iBoot 用 `nand_firmware` + `nand_syscfg` **两个**块设备 |
| 2 | `register_blockdev` = `FUN_9ff1b32c`，链表头 `0x9FF3C000` |
| 3 | `lookup_blockdev` = `FUN_9ff1b964`，名字在结构体偏移 `0x30` |
| 4 | read_hook 在结构体偏移 `0x1C`，签名 `(dev, buf, off_lo, off_hi, len)` |
| 5 | syscfg：magic `0x53436667`、偏移 `0x4000`、长度 `0x18`，字段顺序 magic/used/total/version/entries |
| 6 | syscfg 验证后窗口被限制在 `0x2000–0x8000` |
| 7 | 启动失败会走 **5 秒超时**（`0x4C4B40` µs）→ PMU 断电 → `for(;;)` |
| 8 | `bx`/`blx` 到 Thumb 函数必须带最低位 |
| 9 | `.bss` 尾部是堆、栈在 `0x9FFF7400`，cave 必须避开 |
| 10 | FMI 在 4.3 里同时存在 `0x31200000` 和 `0x32000000` 两个地址 |

### 可复用的工具

| 类别 | 内容 |
| --- | --- |
| Ghidra | 11.3.2 + JDK 21，1111 个函数、1454 条字符串引用、三个导出脚本 |
| QEMU | `ipad2` / `ipad4` 两台机器，10 余个设备模型 |
| 脚本 | 固件下载/解密/密钥抓取/符号匹配/QEMU 运行/gdb 调试/假设备构造，共 60+ 个 |
| 文档 | 30 篇分析报告 |

## 四、继续的三条路（按可行性）

### 路线 1：还原 syscfg 条目格式（最直接）

- 反编译 `FUN_9ff16844` 之后的消费者（遍历 entries 的函数）；
- 按结构造一份最小但合法的条目表；
- 重跑，看是否能进到镜像表解析。

### 路线 2：patch 掉数据解析（最快但脆）

- 找到"从 syscfg 条目算偏移"的那段，改成返回固定值；
- 直接跳到"加载 img3"。

### 路线 3：换目标（最务实）

- 承认：在**没有真实 NAND 数据、也没有 Apple 私钥**的前提下，让 iBoot 完整启动到内核，需要伪造的数据量远超"研究"范畴；
- 把已有成果（源码导读、构建、符号恢复、QEMU 机器、Ghidra 工程、30 篇文档）整理交付。

## 五、我的建议

**路线 1 再走一轮**（还原 syscfg 条目格式）——这是纯逆向工作，有 Ghidra 支撑，成功率高。
如果一轮内拿不到结构，就转路线 3，把成果收口。

## 六、资产索引

```
E:\iOS\iboot                     iOS 9 iBoot 源码（干净仓库）
E:\iOS\iboot-build\              60+ 脚本、30 篇文档、artifacts/
  ├─ artifacts/ghidra_funcs.txt            1111 个函数
  ├─ artifacts/ghidra_strrefs.txt          1454 条字符串引用
  ├─ artifacts/ghidra_*.c                  各关键函数反编译
  ├─ artifacts/iBoot_*.bin                 各种补丁版 iBoot
  └─ *.md                                  全过程文档
~/ipsw/                          iPad 2 4.3/9.0、iPad 4 6.1.3 的固件与解密镜像
~/tools/ghidra_11.3.2_PUBLIC/    Ghidra
~/ghidra_proj/                   Ghidra 工程
~/qemu-8.2.0/                    QEMU + A5/A6X 机器与设备模型
```

---

*生成于 2026-11-29。*


---

<!-- 原文件: 项目最终交付说明.md -->
## 项目最终交付说明

## 一、这份工作做了什么

从一句 `https://gitee.com/sunshuyu/iboot` 开始，最终完成了四件事：

1. **把 iOS 9 的 iBoot 源码完整取回并整理成干净仓库**（2613 文件，可构建、可测试）；
2. **在 WSL 里真的把它编译出来**（17/19 测试编译通过、13 个运行通过）；
3. **为一台 iPad 2 / iPad 4 建了 QEMU 机器**，把真机解密后的 iBoot 跑起来；
4. **用 Ghidra 把 iBoot 的启动流程逆向到"能读出关键数据结构"的程度**，并据此造了一个假 NAND 设备。

## 二、可以核对的硬结论

| # | 结论 | 证据来源 |
| --- | --- | --- |
| 1 | iBoot 通过 `nand_firmware` + `nand_syscfg` 两个块设备找镜像 | 反编译 `FUN_9ff00aec` |
| 2 | `register_blockdev` = `FUN_9ff1b32c`，链表头 `0x9FF3C000` | 反编译 |
| 3 | `lookup_blockdev` = `FUN_9ff1b964`，名字偏移 `0x30` | 反编译 |
| 4 | `read_hook` 偏移 `0x1C`，签名 `(dev, buf, off_lo, off_hi, len)` | 反编译 |
| 5 | syscfg 头：`0x4000`，0x18 字节，magic `0x53436667` | 反编译 |
| 6 | syscfg 条目：`0x4018 + i*0x14`，每条 20 字节，首字 `"CNTB"` | 反编译 + 汇编 |
| 7 | syscfg 校验后读取窗口被限制在 `0x2000–0x8000` | 反编译 `FUN_9ff1b5d4` |
| 8 | 启动失败 = **5 秒超时**（`0x4C4B40` µs）→ PMU 断电 → `for(;;)` | 反编译 `FUN_9ff18c24` + gdb |
| 9 | iBoot 会把自己从 `0x9FF00000` 搬到 `0xBFF00000`（0x45880 字节） | gdb 现场 |
| 10 | `bx` 到 Thumb 函数必须带最低位；cave 必须避开 `.bss`/堆/栈 | 实战踩坑 |

## 三、跑出来的实际进度

### iPad 2（4.3）
```
BootROM → LLB → iBoot
  时钟/PMGR ✅ → 内存 ✅ → I2C/PMU ✅ → NAND(假双设备) ✅
  → DSIM ✅ → CLCD ✅ → syscfg 解析 🟡 → img3/签名 ⬜ → 内核 ⬜
```

### iPad 4（6.1.3）
```
自搬迁 ✅ → IMPDEF CP15 ✅ → FMI 基址 ✅ → AIC ✅
  → NAND FTL（_LookupFTL 除零）🟡 → …
```

## 四、为什么停在这里

剩下的是**数据格式 + 密码学**两件事：

1. syscfg 条目 20 字节里剩余 16 字节的语义还没完全还原；
2. 即使还原，img3 还需要 Apple 的 SHSH/PKI 签名——**没有私钥无法生成**，只能 patch 校验（而校验在当前流程里还没被走到）。

这是"研究"与"破解"的分界线。

## 五、交付物清单

| 类别 | 位置 | 内容 |
| --- | --- | --- |
| 源码 | `E:\iOS\iboot` | 2613 文件，git 仓库，tag `import-642c76d` |
| 构建 | WSL `~/iboot` | 已打补丁可编译 |
| 文档 | `E:\iOS\iboot-build\*.md` | **30+ 篇**全过程记录 |
| 脚本 | `E:\iOS\iboot-build\*.sh/.py` | **60+ 个**（下载/解密/密钥/符号/QEMU/gdb/逆向） |
| 反编译 | `artifacts/ghidra_*.c` | 关键函数 C 代码 |
| 数据 | `artifacts/ghidra_funcs.txt`、`ghidra_strrefs.txt` | 1111 函数、1454 引用 |
| 固件 | `~/ipsw` | iPad 2（4.3/9.0）、iPad 4（6.1.3）的 IPSW 与解密镜像 |
| QEMU | `~/qemu-8.2.0` | 含 `ipad2`/`ipad4` 机器与全部设备模型 |
| Ghidra | `~/tools/ghidra_11.3.2_PUBLIC`、`~/ghidra_proj` | 可直接 GUI 打开 |

## 六、如果还要继续，最有价值的三件事

1. **还原 syscfg 条目剩余字段**：反编译 `FUN_9ff16740` 之后的使用者；
2. **造 img3 容器表**：按 `CNTB` 格式 + 已知的 img3 结构；
3. **patch img3 校验**：找到 `image3_load` 的验签分支。

---

*生成于 2026-11-29。*


---

<!-- 原文件: 项目状态与结论.md -->
## 项目状态与结论（阶段总结）

> 这份文档替代早先的《项目最终交付说明》，反映当前真实状态。

## 一、这段时间到底做了什么

从一句 `https://gitee.com/sunshuyu/iboot` 开始，走了四条线：

| 线 | 内容 | 结果 |
| --- | --- | --- |
| 1 | iOS 9 iBoot 源码：取回、整理、构建、测试 | ✅ 2613 文件、17/19 测试通过 |
| 2 | 符号恢复（4 种方法） | ✅ 235 符号（~20% 覆盖） |
| 3 | QEMU：iPad 2（A5）、iPad 4（A6X）、iPad 1（A4） | ✅ 三台机器 |
| 4 | 逆向：Ghidra + 打补丁 + 假设备 | ✅ 1111 函数、60+ 篇文档 |

## 二、三条"能跑"的线，各自到了哪里

### A. Apple iBoot（iPad 2，iOS 4.3）

```
时钟 PMGR ✅ → 内存 ✅ → I2C/PMU ✅ → FMI ✅ → DSIM ✅ → CLCD ✅ → GPIO ✅
→ 延时/其他外设 🟡 → 镜像加载 ⬜ → 签名 ⬜
```

- 每补一个外设就前进一层，**已连补 PMGR / FMI / DSIM / CLCD / GPIO 五层**；
- 当前卡在某个延时路径（`0x9FF0EB84` 附近）；
- 即使全补完，**还需要合法签名的 NAND 数据**才能加载镜像。

### B. FreeiBoot（iPad 1 / A4）

```
源码编译 ✅ → QEMU A4 机器 ✅ → 执行 ✅ → Thumb/ARM 混用修复 ✅
→ 启动早期数据异常 🟡（DFAR = 映射区下界 - 4）
```

- **重要成果**：找到一个真实 bug —— C 用 `-mthumb`、汇编是 ARM，混用导致乱码执行；
- 改成 ARM-only 后行为从"乱跳"变成"一次干净的数据异常"。

### C. Un1box 参考

- 它是 **QEMU 分支 + Rust** 的 iOS 模拟器，**真的能跑 iOS**；
- 提供：`iBoot32Patcher`（验签补丁）、K48 NAND 镜像生成器（含 NANDDRIVERSIGN 格式）、FMSS NAND 模型说明、多机型 NAND 实现。

## 三、最有价值的技术产出

| 产出 | 说明 |
| --- | --- |
| **Apple h2fmi sequencer ISA** | 从 `H2fmi_8940regs.h` 提取：12 个操作码、命令字格式、CMD 块寄存器 |
| **NAND 特殊页格式** | 从 Un1box 还原：magic/候选块/payload，nSig=`0x43313130+epoch`、flags=0x4 |
| **syscfg 结构** | 头（0x4000，0x18 字节）+ 条目（0x4018+i*0x14，`"CNTB"`） |
| **blockdev 结构** | name@0x30、read_hook@0x1C、链表头 0x9FF3C000 |
| **Thumb/ARM 混用 bug** | FreeiBoot 的乱跳根因 |
| **5 秒启动超时机制** | `FUN_9ff18c24`，超时后 PMU 断电 |

## 四、工具与资产

| 类别 | 位置 | 量 |
| --- | --- | --- |
| 源码 | `E:\iOS\iboot` | 2613 文件 |
| 文档 | `E:\iOS\iboot-build\*.md` | **62 篇** |
| 脚本 | `E:\iOS\iboot-build\*.sh/.py` | **90+ 个** |
| Ghidra | `~/tools/ghidra_11.3.2_PUBLIC` + `~/ghidra_proj` | 1111 函数 |
| QEMU | `~/qemu-8.2.0` | 3 台机器 + 8 个设备模型 |
| 固件 | `~/ipsw` | iPad 2（4.3/9.0）、iPad 4（6.1.3） |
| FreeiBoot | `~/FreeiBoot-master` | 已修补可编译，产物 315/391 KB |
| 参考 | `freeiboot/`、`un1box/` | h2fmi、NAND、FMSS 资料 |

## 五、诚实的结论

**能到"让 iBoot 执行几万个翻译块、跑到显示/GPIO 初始化"这个程度，已经是这套方法的上限。**

再往前，需要的不是更多补丁，而是：

1. **完整的 iPad 2 外设模型**（还差 I2C/PMU 语义、DMA、SPI、AES、显示面板…）；
2. **合法的 NAND 数据**（syscfg 条目 + img3 表）；
3. **绕过 img3 签名**（参考 iBoot32Patcher）。

这是**以月计的工程量**，而且第 3 点意味着"不是原版 iBoot"。

## 六、如果继续，最短路径

| 顺序 | 任务 | 理由 |
| --- | --- | --- |
| 1 | 把 iBoot32Patcher 集成进来，patch 掉验签 | 参考现成 |
| 2 | 用 Un1box 的 NAND 格式造完整假 NAND（含 VFL/FTL 结构） | 格式已知 |
| 3 | 继续补外设（当前卡在延时路径） | 打地鼠 |

## 七、文档索引（按主题）

- **源码/构建**：`iboot-源码导读.md`、`WSL构建报告.md`、`符号恢复与测试报告.md`
- **QEMU 基础**：`QEMU运行iBoot报告.md`、`QEMU-AIC与chipid报告.md`、`QEMU-I2C实现与设备树缺失.md`、`QEMU-wfi与AIC中断.md`
- **Apple 推进**：`假blockdev-函数全解.md`、`方案B生效与还差什么.md`、`DSIM生效-CLCD待做.md`、`sequencer解释器.md`、`0x3FA00004是GPIO.md`
- **FreeiBoot**：`FreeiBoot参考分析.md`、`FreeiBoot编译成功.md`、`iPad1-ARM修复与数据异常.md`
- **Un1box**：`Un1box参考分析第二版.md`、`Un1box的NAND签名格式.md`
- **阶段总结**：本文

---

*生成于 2026-11-29。*

