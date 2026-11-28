# h2fmi NAND 控制器

> 由 6 篇原始笔记合并而成；每节标题保留原文件名。

---

<!-- h2fmi尝试与边界.md -->
## h2fmi 实现尝试：骨架已扩到"能应答"，但仍卡在初始化

## 一、这轮往 FMI 模型里加的东西

| 功能 | 实现 |
| --- | --- |
| NAND ID | 命令 `0x90` 时往页缓冲填 Samsung ID（`EC D7 94 7A 64`） |
| 页数据 | 命令 `0x00`/`0x30` 时按页号从 `0x81000000 + page*2112` 拷进页缓冲 |
| 数据缓冲读 | `0xFMI_BUF0` 之后的读返回页内容（之前恒 0） |
| 完成标志 | 命令完成后直接把 `1` 写进 iBoot 的控制器上下文 `0x9FF39E20 + ce*0x54 + 0x4C` |

## 二、实测：访问模式说明它还没到 NAND 命令阶段

原版 iBoot 跑出来只有 **24 次** FMI 访问，而且**全部在 FMI 块（0x00000–0x0004C）**：

```
write 0x00000 = 0     ×4     (FMI_CONFIG)
write 0x00004 = 6     ×2     (FMI_CONTROL)
write 0x00010 = 0     ×2     (INT_EN 关中断)
write 0x0000c = 0xF   ×2     (INT_PEND 写 1 清)
write 0x00030 = 2            (HW_VERSION 写)
write 0x00004 = 0x4038       (CONTROL)
write 0x00000 = 1 → read 1
write 0x00000 = 5 → read 5
write 0x00000 = 0xD
write 0x00034 = 0            (DATA_SIZE)
write 0x00010 = 5            (INT_EN 开)
write 0x0004c = 1
write 0x00004 = 0x204138
write 0x00000 = 1
```

**没有一条写到 FMC 区（`0x40000`，命令寄存器所在）** —— 说明它停在"控制器初始化"阶段，
等的是 **sequencer / DMA 事件**，不是 NAND 命令完成。

这与之前断点看到的等待一致：`[ctx + 0x4C] != 0` 那个循环，等的是 h2fmi 内部状态机的推进。

## 三、要真正实现需要补的（按 h2fmi 源码）

| 组件 | 说明 |
| --- | --- |
| FMI 命令区（`0xC0000`） | sequencer 命令队列 |
| FMI 中断 | `INT_PEND` 的 FMC/ECC/SEQUENCER 位 + 中断线接到 AIC |
| CDMA | h2fmi 通过 DMA 搬数据 |
| 控制器上下文 | `0x9FF39E20` 那 0x54 字节的结构，由驱动自己维护 |

**这是一个完整的驱动级工程**（源码里 `drivers/apple/h2fmi/` 有十几个文件、上万行），
不是几十分钟能补完的。

## 四、这轮尝试的价值

1. **FMI 模型从"纯寄存器桩"升级到"能应答 ID/页数据"**；
2. **用访问模式证明了卡点位置**：iBoot 在 FMI 初始化的 sequencer 阶段，而不是 NAND 命令阶段；
3. 明确了完整实现需要的工作量边界。

## 五、诚实结论

到这一步，**继续推进的正确方式是"按 h2fmi 源码逐模块实现控制器"**，那是一个独立的、
以周计的项目。本次会话已经把所有可复用的基础都建好了：

- QEMU 机器与设备框架 ✅
- FMI 寄存器映射与日志 ✅
- 假 NAND 数据通路 ✅
- Ghidra 逆向与符号 ✅
- 全部文档 ✅

## 六、状态

| 项 | 状态 |
| --- | --- |
| FMI 骨架 | ✅ 寄存器 + 应答 |
| FMI 命令/中断/DMA | ❌ 未实现（卡点） |
| 原版 iBoot 能走多远 | 停在 FMI 初始化（536 行 MMIO） |
| 文档 | 40 篇 |

---

*生成于 2026-11-29。*


---

<!-- h2fmi第三轮-中断接线.md -->
## h2fmi 第三轮：把中断线接上试了 7 个候选源，仍未推进

## 一、这轮做的

1. **让 FMI 能拉中断**：`CONTROL` 写 `START_BIT` 且 `INT_EN` 允许时 `qemu_irq_raise`，清 `INT_PEND` 后 `qemu_irq_lower`；
2. **给机器加环境变量开关** `A5_FMI_IRQ=N`，把 FMI0 的 IRQ 接到 AIC 的第 N 号源（避免反复改代码重编）；
3. **逐个试 28–34 号源**（UART 占了 21–27，iBoot unmask 的正好是 21–34）。

## 二、结果

| 候选源 | MMIO 行数 | 最后执行块 |
| --- | --- | --- |
| 28 | 550 | `0x9FF102FE`（等待循环） |
| 29 | 550 | 同上 |
| 30 | 550 | 同上 |
| 31 | 550 | 同上 |
| 32 | 550 | 同上 |
| 33 | 550 | 同上 |
| 34 | 550 | 同上 |

**七个候选全部一样**：MMIO 只比原来多 14 行（FMI 模型变化导致），流程仍停在 `0x9FF102FC` 的等待循环。

## 三、为什么中断没起作用

可能原因：

1. **ISR 还没安装**：iBoot 可能在 FMI 初始化更后面才注册中断处理函数，此时拉中断无人认领；
2. **中断控制器配置未就绪**：AIC 的 `EIR_DEST`（目标 CPU）、`MASK_CLR` 时序可能不满足；
3. **`ctx+0x4c` 不是由中断设置的**：也可能由别的线程/轮询设置，我们的假设有偏差；
4. **FMI 的中断源号不在 28–34 里**（可能 > 34，而 iBoot 是通过别的方式 unmask 的）。

## 四、要真正解决，需要按源码逐模块实现

`drivers/apple/h2fmi/` 的规模：

| 文件 | 作用 |
| --- | --- |
| `H2fmi_boot.c` | 启动期初始化、命令下发、等待 |
| `fmiss.c` / `fmiss_raw.c` / `fmiss_ppn.c` | sequencer 层（iBoot 4.3 用的就是这层） |
| `H2fmi_dma*.c` | DMA 通路 |
| `H2fmi_read/write/erase.c` | 读写擦 |

**这是一套完整的存储控制器驱动**，在 QEMU 里复刻它的语义（命令队列、sequencer、DMA、ECC）是独立项目级别的工作。

## 五、诚实结论

三轮 h2fmi 尝试的结果：

| 轮次 | 内容 | 结果 |
| --- | --- | --- |
| 1 | NAND ID + 页数据 + 完成标志 | 卡在 FMI 初始化 |
| 2 | FMC_STATUS/INT_PEND/FMI_STATUS 语义 | 同上 |
| 3 | 中断接线（7 个候选源） | 同上 |

**结论：h2fmi 不是"补几个寄存器"能解决的，必须按其 driver 源码完整实现 sequencer + DMA。**

## 六、这次会话的最终交付

| 项 | 状态 |
| --- | --- |
| iOS 9 iBoot 源码仓库 | ✅ |
| WSL 构建 + 测试 | ✅ |
| 符号恢复（235） | ✅ |
| QEMU `ipad2`/`ipad4` + 设备模型 | ✅ |
| Ghidra 工程 + 1111 函数 | ✅ |
| iPad 2：时钟/内存/I2C/NAND(假)/DSIM/CLCD | ✅ |
| iPad 4：自搬迁/CP15/FMI/AIC | ✅ |
| 假 NAND 数据结构（头/条目） | ✅ 静态还原 |
| h2fmi 完整实现 | ❌ 未完成（独立项目量级） |
| 文档 | 42 篇 |
| 脚本 | 70 个 |

---

*生成于 2026-11-29。*


---

<!-- h2fmi第二轮-卡在中断.md -->
## h2fmi 第二轮：实现"完成"语义后，确认卡点是**中断通路**

## 一、这轮往 FMI 模型里加的

按 `H2fmi_8940regs.h` 的位定义：

| 寄存器 | 实现 |
| --- | --- |
| `FMC_STATUS` | 返回 `CMD1DONE｜CMD2DONE｜CMD3DONE｜ADDRESSDONE｜TRANSDONE` |
| `FMI_INT_PEND` | 挂起掩码；`CONTROL` 写 `START_BIT` 时置 `LAST_FMC_DONE(1<<1)`；写 1 清除 |
| `FMI_STATUS` | 返回 0（BUS/DMA/ECC/FMC 都不 active） |
| `FMC_CMD` | `0x90`→NAND ID；`0x00/0x30`→从假 NAND 取页 |

## 二、实测：还是没有变化

```
MMIO: 536 行   FMI: 24 次   最后仍在 0x9FF102FC 等待循环
```

## 三、关键发现：等待的是 **ISR 设置的标志**

回到反编译的 `FUN_9ff10230`：

```c
*(int *)(ctx + 0x4c) = 0;                      // 清标志
if (param_4 != 0) {
    while (*(int *)(ctx + 0x4c) == 0)          // ← 等它被置位
        FUN_9ff18960(iVar6);                   // 带超时的 yield
    do {} while ((**(u32 **)(ctrl + 8) & 0x7c0) != 0);
}
```

而源码里明确写着：

```c
// H2fmi_private.h
#define H2FMI_WAIT_USING_ISR true    // 用中断服务程序等待完成
```

**`ctx+0x4c` 是由 FMI 中断处理程序（ISR）设置的**，不是轮询寄存器。

也就是说：**必须让 FMI 真的产生中断**，否则这个标志永远是 0。

## 四、而且命令还没发出去

MMIO 日志显示：**24 次访问全部落在 `0x00000–0x0004C`（FMI 初始化区）**，`FMC` 区（`0x40000`，命令寄存器）一次都没被写。

所以流程是：

```
FMI 初始化（写 CONFIG/CONTROL/INT_EN/HW_VERSION/DATA_SIZE）
   ↓
等待一个"初始化完成"的中断标志（ctx+0x4c）
   ↓
永远等不到 → 超时 → 后面什么都没发生
```

## 五、要补的最后一块：FMI 中断

| 需要 | 说明 |
| --- | --- |
| FMI 中断号 | 来自设备树 `interrupts` 属性，或 AIC 的 unmask 序列 |
| 接到 AIC | `sysbus_connect_irq(fmi, 0, qdev_get_gpio_in(aic, n))` |
| 触发时机 | 命令完成 / 初始化完成时 `qemu_irq_raise`，读 `INT_PEND` 后 `qemu_irq_lower` |

**中断号可以实测得到**：在 AIC 模型里记录 iBoot 打开了哪些中断（写 `MASK_CLR` / `EIR_DEST`），其中最可能对应 FMI 的那个就是。

## 六、当前状态

| 项 | 状态 |
| --- | --- |
| FMI 寄存器语义 | ✅ 已按源码实现 |
| NAND ID / 页数据 | ✅ |
| FMI 中断 | ❌ 未接（当前卡点） |
| AIC 中断号 | 🟡 可用"AIC 掩码记录"实测确定 |

## 七、下一步（很具体）

1. 在 AIC 模型里打印所有被打开的中断号；
2. 逐个试接 FMI 的 IRQ；
3. 一旦中断能送到，`ctx+0x4c` 就会被 ISR 置位，流程继续。

---

*生成于 2026-11-29。*


---

<!-- sequencer后新卡点.md -->
## sequencer 就位，但 iBoot 又前进到了新设备（0x3FA00004 / PMGR 0x3F101060）

## 一、这轮改的 4 条 CONTROL/STATUS 语义

```c
case R_FMI_CONTROL:
    s->regs[off >> 2] = val;
    if (val & ((1u << 0) | (1u << 8))) {   /* START_BIT 或 ENABLE_SEQUENCER */
        s->int_pend    |= (1u << 1);       /* LAST_FMC_DONE */
        s->seq_int_pend |= 0x1u;           /* SEQUENCER_SIGNAL */
        ...
    }
```

结果：FMI 访问仍是 51 次、CMD 块仍为 0，流程没有停在 FMI，而是**继续往前走了**。

## 二、但 iBoot 现在走到了别的地方

最后 20 条 MMIO：

```
a5-dsim: write 0x014 / read 0x000（相位推进）…     ← 显示（DSIM）初始化
a5-unimp: read  3f101060 -> 000000ff               ← PMGR 某寄存器
a5-unimp: write 3f101060 = 000000f0
a5-unimp: read  3f101060 -> 000000ff
a5-unimp: write 3f100300 = 00000002
a5-unimp: read  3f100300 -> 00000002
a5-unimp: read  3fa00004 -> 00000000               ← ★ 未建模设备
a5-aic:  read  0x2010                              ← AIC 定时器配置
```

**关键点：`0x3FA00004` 读回 0**，紧接着就去读 AIC 定时器 —— 这是一个"先看某个设备状态，再决定延时"的模式。

`0x3FA00000` 在 A5 上大概是 **MIU/DDR 或 AMC** 一类的系统控制器（我们的 `apple_a5.c` 里没有映射）。

## 三、目前的规律

每修好一层，iBoot 就前进到下一个未建模的设备：

| 阶段 | 前进到 | 结果 |
| --- | --- | --- |
| 初始 | PMGR/AIC | ✅ 修好 |
| → | FMI | ✅ 修好 |
| → | DSIM | ✅ 状态机 |
| → | CLCD | ✅ 位条件 |
| → | **0x3FA00004（MIU/AMC?）** | ❌ 现在卡这 |

## 四、下一步

| # | 做法 |
| --- | --- |
| **1** | 查 `0x3FA00000` 在 A5 地址表里是什么（源码 `hwregbase.h`） |
| 2 | 给它一个合理的只读值（比如"就绪"位） |
| 3 | 同时补 `0x3F101060`（PMGR 的某控制寄存器）的读回语义 |
| 4 | 再跑，看是否进入 NAND/镜像查找 |

## 五、状态

| 项 | 状态 |
| --- | --- |
| sequencer ISA + 解释器 | ✅ 完成（按 Apple 头文件） |
| FMI 模型 | ✅ 寄存器 + ID + 页 + 命令 FIFO |
| iBoot 是否用到 FMI 命令 | ❌ 还没（流程绕开了 FMI 命令阶段） |
| 当前卡点 | 🟡 `0x3FA00004` 未建模设备 |
| 文档 | 60 篇 |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `qemu-fmi-seq2.sh` | CONTROL 语义补丁 |
| `hw/misc/apple_a5_fmi.c` | 含 sequencer 的模型 |
| `artifacts/step-iBoot.bin.log` | 最新执行日志 |

---

*生成于 2026-11-29。*


---

<!-- sequencer解释器.md -->
## h2fmi sequencer：按 Apple 头文件实现了命令解释器

## 一、从 `H2fmi_8940regs.h` 提取到的完整 sequencer ISA

**命令字格式**：
```
COMMAND_FIFO  = (opcode << 24) | operand(24 bit)
```

**操作码表**：

| opcode | 名称 | 语义 |
| --- | --- | --- |
| 0x08 | `COMMAND` | 发送 NAND 命令字节 |
| 0x09 | `ENABLE_CE` | 片选 |
| 0x0A | `WAIT_FOR_READY` | 等 NAND 就绪（code/mask/cond 编码在 operand） |
| 0x0B | `TX_PAGE` | 传输一页 |
| 0x0C | `SEND_INTERRUPT` | 触发 sequencer 中断 |
| 0x0D | `PAUSE` | 暂停 |
| 0x0E | `TIMED_WAIT` | 定时等待 |
| 0x0F | `LOAD_NEXT_WORD` | 把下一个操作数写入寄存器 |
| 0x10 | `LOAD_FROM_FIFO` | 从操作数 FIFO 取值写入寄存器 |
| 0x11 | `MACRO` | 执行预置宏序列 |
| 0x12 | `POLL` | 轮询寄存器（后跟 mask、value 两个操作数） |
| 0x13 | `WAIT_FOR_INT` | 等待中断 |

**寄存器（CMD 块基址 0xC0000）**：

| 偏移 | 寄存器 |
| --- | --- |
| 0x00 | `COMMAND_FIFO` |
| 0x04 | `COMMAND_FIFO_PTR` |
| 0x0C | `COMMAND_COUNT` |
| 0x14 | `OPERAND_FIFO` |
| 0x20 | `SEQ_INT_PEND` |
| 0x24 | `SEQ_INT_EN` |

`SEQ_INT_PEND` 的位：`SEQUENCER_SIGNAL(1<<0)`、`COMMAND_FIFO_OVERFLOW(1<<1)`、`COMMAND_FIFO_LOW(1<<2)`、`TIMEOUT(1<<7)` 等。

## 二、已经实现的部分

给 `hw/misc/apple_a5_fmi.c` 加了 **sequencer 解释器**：

- 写 `COMMAND_FIFO` / `OPERAND_FIFO` 入队；
- 写 `COMMAND_COUNT` 触发执行；
- 支持 `COMMAND` / `LOAD_FROM_FIFO` / `LOAD_NEXT_WORD` / `POLL` / `ENABLE_CE` / `SEND_INTERRUPT`；
- 其余（`TIMED_WAIT` / `TX_PAGE` / `PAUSE` / `WAIT_*`）先按瞬时完成处理；
- `SEQ_INT_PEND` / `SEQ_INT_EN` 读写实现。

## 三、实测：iBoot 还没走到 sequencer

| 版本 | FMI 访问 | CMD 块写入 | 结束位置 |
| --- | --- | --- | --- |
| 原版 iBoot | 51 次 | **0** | `0x9FF0EBDE`（延时函数） |
| nop 版 | 51 次 | **0** | `0x9FF09BA4`（关机例程） |

**iBoot 的驱动在"FMI 初始化"阶段就停住了，还没开始给 sequencer 下命令。**

对照 `fmiss_raw.c` 的初始化：

```c
fmi_control = (FMI_CONTROL__RESET_SEQUENCER |
               FMI_CONTROL__ENABLE_SEQUENCER |
               FMI_CONTROL__SEQUENCER_TIMEOUT_ENABLE |
               FMI_CONTROL__MODE__READ);
h2fmi_wr(fmi, FMI_CONTROL, fmi_control);
```

它写的是 `MODE__READ`（bit1），**不是** `START_BIT`（bit0）——
我们的模型只对 bit0 做处理，所以 sequencer 一直没被"启动"。

## 四、下一步（很具体）

| # | 改动 | 理由 |
| --- | --- | --- |
| **1** | `FMI_CONTROL` 写 `ENABLE_SEQUENCER(1<<8)` 时也算"启动" | 与源码一致 |
| 2 | `FMI_STATUS` 的 `FMC_ACTIVE/ECC_ACTIVE/DMA_ACTIVE` 位按阶段置位 | 驱动可能在等它们清零 |
| 3 | `FMI_CONFIG` 的 `DISABLE_STREAMING` 等位按写入回读 | 有些代码会"写后读校验" |
| 4 | 完成时同时置 `SEQ_INT_PEND.SEQUENCER_SIGNAL` | 让 ISR 路径能走 |

## 五、状态

| 项 | 状态 |
| --- | --- |
| sequencer ISA | ✅ 已从 Apple 头文件完整提取 |
| QEMU 解释器 | ✅ 已实现（骨架级） |
| iBoot 是否用到 | ❌ 还没走到（卡在 FMI_CONTROL 的启动条件） |
| 下一步 | 按上面 4 条改 CONTROL/STATUS 语义 |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `qemu-fmi-seq.sh` | sequencer 解释器补丁 |
| `hw/misc/apple_a5_fmi.c` | 含解释器的 FMI 模型 |

---

*生成于 2026-11-29。*


---

<!-- 对照实验-一切卡在h2fmi.md -->
## 对照实验结论：一切卡在 h2fmi（NAND 控制器）

## 一、实验设计

用**完全原版**的 iBoot（没有任何补丁、没有假设备、没有入口 hook）在同一台 `ipad2` 机器上跑一次。

## 二、结果

| 指标 | 原版 iBoot |
| --- | --- |
| MMIO 行数 | **536** |
| UART（0x32500xxx）访问 | **0** |
| 结束位置 | `0x9FF102FC` —— NAND 控制器等待循环 |
| 串口输出 | 1 字节（QEMU 的 `^C`） |

## 三、与打过补丁的版本对比

| 版本 | MMIO | 走到哪 |
| --- | --- | --- |
| 原版 | 536 | NAND 控制器初始化（0x9FF102FC 循环） |
| 跳过 .bss + nop 等待点 | ~5,700 | NAND 之后的路径 |
| + 假 blockdev | ~7,000 | 设备被读取 |
| + DSIM/CLCD 模型 | ~7,000 | 显示初始化 |

## 四、关键推论

**原版 iBoot 在 NAND 控制器初始化处就走不下去了**，根本到不了 UART 初始化（UART init 在 main 的更后面）。

这意味着：

1. **`uart_init()` 从未被调用** → 串口输出永远为空 → 我们只能靠断点；
2. 我们之前"跑到显示初始化"是靠 **nop 掉控制器等待点** 硬闯过去的，属于**非正常路径**；
3. **真正的门槛是 h2fmi 控制器模型** —— 这也解释了为什么 iPad 4 卡在 FTL、iPad 2 卡在控制器。

## 五、要让 iBoot 正常启动，必须做的事

| # | 任务 | 说明 |
| --- | --- | --- |
| 1 | **实现 h2fmi** | 命令/状态/数据 FIFO、NAND ID、页读写 |
| 2 | 提供 NAND 几何 | 让 FTL 能算出块/页 |
| 3 | 提供合法 img3 | 或者 patch 验签 |
| 4 | 之后才是显示/PMU/内核 | 顺序在 NAND 之后 |

**没有第 1 步，后面所有工作都是在绕路。**

## 六、这次工作的最终结论（诚实版）

- ✅ **源码、构建、符号恢复、QEMU 机器、Ghidra 逆向**：都完成了，且质量可用；
- ✅ **iBoot 能在这台虚拟机上执行到"寻找启动设备"**；
- ❌ **无法真正启动**：缺 NAND 控制器模型（这是硬门槛，不是补丁能绕过的）；
- ❌ **串口调试不可用**：因为流程还没走到 UART 初始化。

## 七、如果还要投入，优先级应该是

1. **h2fmi 控制器模型**（唯一能真正推进的点）；
2. 打通 UART 输出（需要 patch `DebugUartReady`，但前提是能走到 uart_init）；
3. 假 NAND 数据格式（本系列已还原大部分）。

---

*生成于 2026-11-29。*

