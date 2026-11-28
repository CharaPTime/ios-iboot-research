# NAND 假设备与假 blockdev

> 由 15 篇原始笔记合并而成；每节标题保留原文件名。

---

<!-- NAND上下文为NULL.md -->
## 追 `0x9ff18960`：它是在等 NAND 命令完成，而设备上下文是 NULL

## 一、`0x9ff18960` 是什么

```asm
0x9ff1898c:  push {r4-r7, lr}
0x9ff18996:  ldr.w r8, [pc, #176]
0x9ff1899c:  bl  0x18768         ; 取锁
0x9ff189a0:  bl  0x12b8          ; 读 64 位计数器（返回 r0:r1）
0x9ff189a4:  mov  sl, r0
0x9ff189a6:  mov  fp, r1
0x9ff189ac:  ldr.w r4, [r8]
0x9ff189b0:  cmp  r4, #0
0x9ff189b2:  bne  0x18a0c
...
```

它读一个 64 位 tick，配合上层的比较，就是一个**带超时的等待/让出（yield）辅助函数**——被放在命令等待循环里。

## 二、外层函数其实是 NAND 命令执行 + 等待完成

`0x9ff10250`–`0x9ff10330` 这段：

```asm
0x102ca:  ldr  r2, [r5, #16]      ; ← 关键：上下文指针
0x102ce:  str  r3, [r2, #0]
0x102da:  ldr  r3, [r5, #52]
0x102e0:  str  r0, [r3, #0]
0x102e2:  ldr  r3, [r2, #72]
0x102e6:  orrs r3, r1
0x102e8:  str  r3, [r2, #72]      ; 置命令/状态位
0x102f0:  bl   0xfe90             ; ← 踢命令
0x102fc:  mov  r0, fp
0x102fe:  bl   0x18960            ; ← 等待（本节第一段）
0x10316:  ldr  r3, [r3, #76]      ; 等完成标志
0x1031a:  beq  0x102fc
0x1031c:  ldr  r0, [r5, #8]
0x1031e:  ldr  r3, [r0]
0x10320:  tst.w r3, #0x7c0        ; 错误位
0x10324:  bne  0x1031e            ; 有错就继续等
```

这是一段典型的 **FMI 命令队列 + 完成/错误位轮询**。

## 三、真正的问题：上下文指针是 NULL

`[r5, #16]`（`r5` 是某个全局结构）取出来的指针如果是 0：

- `str r3, [r2, #0]` 就是**往地址 0 写**；
- 后面的 `ldr r3, [r0]` 也是读地址 0；
- 完成标志永远不置位 → 死循环。

这正好对上之前一直出现的"**大量读写地址 0**"现象——那不是随机的空指针，而是 **NAND 设备上下文没有初始化**。

而 FMI 的 MMIO 访问只有 6 次（CONTROL / INT_EN / INT_PEND 各两次），说明 **h2fmi 的 probe 从没执行过**：没有分配/填充这个上下文结构，命令队列的基地址就是空的。

驱动本身在镜像里（`0x31200000` 出现 12 次），所以问题不是"没编译进去"，而是"没被调用/提前返回"。

## 四、下一步

要找 `nand_init` → `h2fmi_init` 的调用点，确认它在什么条件下才会跑。两种可能：

1. **依赖块设备枚举**：`bdev_register` 之前必须先有 `nand0` 设备，而 NAND 的 probe 又排在后面 —— 若是这种循环依赖，说明我们缺了一个更早的"设备存在"标志（比如 DT 里的 `nand` 节点，或者 SMC/NOR 的探测结果）；
2. **依赖电源/时钟门控**：FMI 的时钟门控在 PMGR 里没打开（我们做了 ack 页，但可能没覆盖 FMI 对应的那一位），驱动读回"未上电"就 return。

验证方法：在 `0x9ff102ca` 断下来，看 `r5` 指向哪个全局结构、`[r5,#16]` 是谁负责写；再顺着这个全局变量找写入点（就是 probe 代码），断在那里看它为什么没被调用。

## 五、进度

| 阶段 | 状态 |
| --- | --- |
| 时钟/PLL、门控 ack、内存大小、I2C、AIC 节拍 | ✅ |
| h2fmi 寄存器骨架（4 实例） | ✅ |
| **NAND 设备上下文** | ❌ **NULL → 命令等待死循环** |
| UART ×7 | ⚠️ 已映射，未走到输出 |
| 设备树 | ❌ |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/disasm-18960.sh    # 等待函数
bash /mnt/e/iOS/iboot-build/disasm-scanfn.sh   # 外层命令等待
bash /mnt/e/iOS/iboot-build/qemu-gdb-scan.sh   # gdb 看现场（r5/r6 与表）
```

---

*生成于 2026-11-24。*


---

<!-- 假NAND-bss与nand0线索.md -->
## 假 NAND（iPad 2）：.bss 找到了，但"链表头"假设被推翻，转而找到 "nand0"

## 一、本轮确认的两件事

### 1. `.bss` 的范围与清零代码

iBoot 入口（`0x9FF00040`，ARM 模式）里：

```asm
0x9FF00094: ldr  r0, [pc, #572]   ; .bss_start
0x9FF00098: ldr  r1, [pc, #572]   ; .bss_end
0x9FF0009c: mov  r2, #0
0x9FF000a0: cmp  r0, r1
0x9FF000a4: strlt r2, [r0], #4    ; *r0++ = 0
0x9FF000a8: blt  0x9FF000a0
0x9FF000ac: ldr  r0, [pc, #536]   ; main
0x9FF000b0: mov  lr, pc
0x9FF000b4: bx   r0
```

字面量池（`0x9FF00314`–`0x9FF00328`）给出布局：

| 符号 | 值 |
| --- | --- |
| 镜像大小 | `0x37CC0` |
| **.bss** | **`0x9FF37CC0` – `0x9FF3E000`（0x6340 字节）** |
| IRQ 栈 | `0x9FFF7400` |
| FIQ 栈 | `0x9FFF7800` |
| 另一个栈 | `0x9FFF8000` |

把 `0x9FF000a0` 改成 `b 0x9FF000ac`（跳过清零循环）后，预载到 `.bss` 里的内容确实存活了 —— **这个技巧有效**。

### 2. 但 `0x9FF39E20` 不是块设备链表头

预载一个"假 blockdev"到 `0x9FF39E20`、跳过 .bss 清零，跑到扫描循环时用 gdb 一看：

```
0x9ff39e20: 0x00000000 0x00000000 0x00000000 0x00000001
0x9ff39e30: 0x00b71b00 0x00000001 0x00000000 0x9ff41b43
```

**里面是 iBoot 自己的运行期数据**（有 64 位计数器 `0x00b71b00`、指针 `0x9ff41b43`），不是我们放的结构体，也不是全 0。

结论：**`0x9FF39E20` 是被 iBoot 用作别的用途的内存，不是 blockdev 链表头**。之前"扫描循环在扫 blockdev 链表"的推断不成立。

## 二、新的可靠线索：`"nand0"` 字符串

镜像里 `"nand0"` 只出现 **1 次**，在 `0x9FF310E8`（紧邻 `slow-ramp-delay`、`/System/Library/Caches/...` 这些环境变量/路径字符串）。

它被 **3 处代码**引用：

```
0x9FF192F0   0x9FF1DC9C   0x9FF24390
```

这三处就是 `lookup_blockdev("nand0")` 的调用点 —— **这才是真正该下手的集成点**：只要让 `lookup_blockdev("nand0")` 返回一个我们控制的 blockdev，后续所有读镜像的流程都会走我们。

## 三、下一步

1. 反汇编 `0x9FF192F0` / `0x9FF1DC9C` / `0x9FF24390` 三处，看清 `lookup_blockdev` 的调用约定与返回值用法；
2. 从这三处反推 `lookup_blockdev` 的函数地址（`bl` 的目标）；
3. 在 `lookup_blockdev` 里插桩：名字是 `"nand0"` 就返回我们构造的 blockdev；
4. blockdev 的 hook 桩已写好（`nand_stub.s`，64 字节，`read_block` 从 `0x81000000` 拷贝）。

## 四、已有可用件

| 文件 | 说明 |
| --- | --- |
| `iBoot_nobsszero.bin` | 跳过 .bss 清零的 iBoot |
| `nand_stub.s` / `/tmp/nand_stub.bin` | hook 桩（`_rb` / `_rb_bytes` / `_fail`） |
| `build-fake-blockdev.sh` | 组装桩 + 构造 88 字节 blockdev 结构 |
| `read-bss-range2.py` | 解出 .bss 范围 |

## 五、状态

| 项 | 状态 |
| --- | --- |
| .bss 范围与清零代码 | ✅ |
| 跳过清零（预载存活） | ✅ |
| 块设备链表头 | ❌ 假设被推翻 |
| **"nand0" 引用点** | ✅ **3 处已定位** |
| blockdev 结构与 hook 桩 | ✅ 已备好 |
| 注入点 | ⬜ 待从 3 处反推 |

---

*生成于 2026-11-28。*


---

<!-- 假NAND-nand0是环境变量.md -->
## 假 NAND：`"nand0"` 其实是环境变量名，不是块设备名

## 一、这轮的发现

把 3 处引用 `"nand0"`（`0x9FF310E8`）的代码都反汇编了，第 1 处最清楚：

```asm
0x9FF192B8: push {r7, lr}
0x9FF192BE: movs r2, #0
0x9FF192C0: ldr  r1, [pc, #48]     ; 另一个字符串
0x9FF192C2: ldr  r0, [pc, #48]     ; "nand0"
0x9FF192C4: bl   0x2C80            ; env 相关
...（同样的模式重复 5 次，每次一对字符串）
```

同一条字符串表里紧挨着的是：

```
headset-switch, slow-ramp-delay, nand0, /System/Library/Caches/com.ap...
```

**结论：`"nand0"` 是环境变量名（env name），不是 `lookup_blockdev()` 的设备名。**

所以之前"3 处引用就是 lookup_blockdev 调用点"的判断也不成立 —— 这条路走不通。

## 二、这一系列尝试的教训

| 假设 | 结果 |
| --- | --- |
| `0x9FF39E20` 是 blockdev 链表头 | ❌ 那是 iBoot 自己的运行期数据 |
| `"nand0"` 是块设备名 | ❌ 是环境变量名 |
| 跳过 .bss 清零就能预载 | ✅ 技巧有效（但没找到合适的注入点） |

三次假设里两次错，说明**在没有符号表的二进制上做"猜结构"效率很低**。

## 三、正确的做法

要在这条路上继续，需要换工具和方法：

1. **Ghidra / IDA 建工程**：用 `-M ipad2 -m 512` 的加载地址（`0x9FF00000`）导入，让反编译器恢复调用图；
2. **从字符串交叉引用入手**：找 `"nand"`、`"boot-device"`、`"ramdisk"` 这类关键字符串的 xref，逐步还原 `bdev`/`image3` 的调用链；
3. **优先确认 `lookup_blockdev`**：源码里它是 `struct blockdev *lookup_blockdev(const char *name)`，调用者通常会传 `env_get("boot-device")` 之类的结果；
4. **找到后插桩**：返回我们构造的 blockdev（结构体和 hook 桩都已备好）。

## 四、已有可复用的件

| 文件 | 说明 |
| --- | --- |
| `iBoot_nobsszero.bin` | 跳过 .bss 清零的 iBoot（预载存活） |
| `nand_stub.s` | `read_block`/`read_bytes`/`fail` 三个 hook 桩（64 字节） |
| `build-fake-blockdev.sh` | 组装桩 + 生成 88 字节 `struct blockdev` |
| `read-bss-range2.py` | .bss = `0x9FF37CC0–0x9FF3E000` |
| `nand_spec_tables.h`（源码） | 几何表**是空的**（生成文件被剥） |

## 五、结论与建议

假 NAND 这件事，以目前的工具链（objdump + 手工猜）继续推进，**每轮的收益已经很低**。

建议二选一：

| 选项 | 说明 |
| --- | --- |
| **A. 上 Ghidra** | 花一轮把 iBoot 导入、自动分析、导出函数列表，再回来定位 `lookup_blockdev` |
| **B. 收尾** | 把 18 篇文档 + 全部脚本整理成一份总报告，暂停深挖 |

我的建议是 **A**：没有反编译器，继续在 14 万条指令里手工找结构体，性价比太低。

---

*生成于 2026-11-28。*


---

<!-- 假NAND-定位进展.md -->
## 假 NAND：定位 `register_blockdev` 的尝试与下一步

## 一、这轮查了什么

`0x9FF39E20`（块设备链表头）在镜像里有 5 处字面量引用：

```
0x9FF0FFB4  0x9FF1013C  0x9FF1022C  0x9FF10334  0x9FF10488
```

逐个反汇编后发现：它们都是**字面量池里的地址常量**，被各自函数用 `ldr rX, [pc, #n]` 取出来再加偏移使用 —— 落在同一个"块设备/存储子系统"的函数区（`0x9FF0FF00–0x9FF10500`），但还没有哪一个能被确认是 `register_blockdev`：

- `0x9FF0FFxx`：有个循环 `adds r5,#1; adds r6,#0x54; cmp r5,#5` —— 遍历 5 项的循环（像是初始化 5 个某类对象）
- `0x9FF101xx` / `0x9FF102xx`：都在操作 `[r2,#0x48]`、`[r2,#0x50]` 这类偏移（像是设备状态结构）
- `0x9FF103xx`：就是我们熟悉的那个扫描循环（`ldr r3,[r3,#0x4c]; cmp r3,#0`）
- `0x9FF104xx`：在拼寄存器值（`orr` 一堆位），像是写某个控制寄存器

结论：**这一片是同一套存储子系统的代码**，但 `register_blockdev` 的确切入口还没有钉死。

## 二、两条可继续的路

### 路 1：继续静态定位（慢但确定）

`register_blockdev(struct blockdev *dev)` 的典型形态是：

```
遍历 head 链表直到 next == NULL
把 dev 写到末尾的 next
```

在 0x9FF0FF00–0x9FF10500 里找"读 `[rX]`（next）、判空、再 `str`"的三连，就能定位。目前的反汇编是**从中间截取**的，指令边界不可靠，需要先用 `-d in_asm` 拿到真实函数入口再反汇编。

### 路 2：绕过 `register_blockdev`（更快）

既然链表头在 **RAM 的 `0x9FF39E20`**，可以直接**用 `-device loader` 把一个手工构造的 `struct blockdev` 写进去**，让 `first_blockdev()` 一上来就返回我们的设备：

```
0x9FF39E20: next         = 0
             ...         = 0
             block_size  = 4096
             block_count = N
             read_block_hook  -> cave 里的桩
```

需要两件事：
1. `struct blockdev` 编译后的**精确字段偏移**（源码有定义，但要确认 padding）；
2. `.bss` 在 iBoot 加载时会不会被清零 —— 如果 iBoot 启动时把 .bss 清了，我们的预载会被抹掉。

## 三、`.bss` 清零是关键未知数

iBoot 的入口会清零 .bss（`memset(__bss_start, 0, __bss_end - __bss_start)`）。`0x9FF39E20` 就在 .bss 里，所以**预载会失效**。

解决办法：
- 找到清零 .bss 的那段代码，patch 掉它（或者把清零范围缩小）；
- 或者不用预载，而是 patch 一个"启动早期调用的函数"，让它在 .bss 清零**之后**再写入我们的结构。

## 四、下一步（明确）

1. 找到 iBoot 里清零 .bss 的代码（入口附近的 `memset` 调用），确认 `0x9FF39E20` 是否在被清范围内；
2. 若是，patch 掉清零或在其后插入我们的初始化桩；
3. 构造 `struct blockdev`，hook 指向 cave 桩；
4. 桩实现 `read_block`：从预载缓冲区 `memcpy`。

## 五、当前状态

| 项 | 状态 |
| --- | --- |
| 链表头地址 | ✅ `0x9FF39E20` |
| 5 处引用 | ✅ 已列出并抽查 |
| `register_blockdev` 入口 | ❌ 未确认 |
| `struct blockdev` 偏移 | ⬜ 待确认 |
| .bss 清零范围 | ❌ 未知（关键） |

---

*生成于 2026-11-28。*


---

<!-- 假NAND-收尾与下一步.md -->
## 假 NAND 收尾：链路已通到"iBoot 会读我们的设备"，但启动流程走不到 syscfg 检查

## 一、最后的验证结果

在 `FUN_9ff16844`（syscfg 校验函数）入口下断点：**没有命中**。

说明当前这次运行里，iBoot **根本没走到 syscfg 检查**那一步 —— 所以"0 次读、直接 wfi"不是因为 syscfg 内容不对，而是流程在更早的地方就分叉了（很可能是 NAND 控制器初始化那段被我们 nop 掉之后，走到了另一条路径）。

而之前那次"64 次读"说明：**只要流程走到读设备，我们的假 blockdev 是能正常工作的**。

## 二、这个子项目已经确认的事实

| # | 事实 | 证据 |
| --- | --- | --- |
| 1 | iBoot 用 `"nand_firmware"` 查块设备 | gdb 抓到 `lookup_blockdev` 的参数 |
| 2 | `register_blockdev` / `lookup_blockdev` 的位置与语义 | Ghidra 反编译 |
| 3 | 名字偏移 `0x30`、read_hook 偏移 `0x1C` | Ghidra 反编译 |
| 4 | syscfg 头格式（magic/used/total/version/entries @0x4000, 0x18 字节） | Ghidra 反编译 |
| 5 | 假 blockdev 能被 iBoot 读取（64 次） | `-d in_asm` 执行到桩 |
| 6 | cave 必须避开 `.bss`/堆/栈 | 挪到 `0x81200000` 后未定义指令消失 |
| 7 | AIC 中断链路正常 | `-d int` 显示 IRQ 进出正常 |

## 三、为什么走不到 syscfg

NAND 的启动路径大致是：

```
h2fmi 控制器初始化  →  NAND ID  →  FTL/PPN  →  nand_firmware 块设备  →  syscfg  →  镜像查找
      ↑ 我们只能靠 nop 掉等待点硬过
```

我们把"等控制器就绪"的 `beq` nop 掉之后，iBoot 以为命令完成了，但**控制器状态、ID、FTL 全是空的**，于是后续逻辑走的是"设备不可用"的分支，直接掉到空闲循环。

**换句话说：blockdev 层我们造好了，但 iBoot 在到达 blockdev 之前就被 NAND 控制器那层挡住了。**

## 四、两条真正的出路

| 方案 | 内容 | 工作量 |
| --- | --- | --- |
| **A. 实现 h2fmi 控制器** | 按 `H2fmi_8940regs.h` 实现命令/状态/数据 FIFO，让 iBoot 的 NAND 驱动真的能读页 | 大（数轮） |
| **B. 跳层打桩** | 直接 patch `nand_firmware` 的注册流程：在 iBoot 启动早期调用 `FUN_9ff1b32c(我们的结构)`，跳过控制器 | 中（1-2 轮） |

**B 更现实**：既然 `register_blockdev` 的地址和语义都清楚了，可以在启动早期（比如 `main` 之前）插一段：
`FUN_9ff1b32c(0x81201000)`，把设备直接挂进链表，其他什么都不管。
这样 `lookup_blockdev("nand_firmware")` 立刻就能拿到设备，绕开整个控制器/FTL 层。

## 五、整体进度回顾

| 方向 | 状态 |
| --- | --- |
| iOS 9 源码仓库 + 文档 | ✅ 完成 |
| WSL 构建 + 测试 | ✅ 17/19 通过 |
| 符号恢复（4 种方法） | ✅ 235 个符号（约 20% 覆盖） |
| QEMU A5/A6X 机器 + 设备模型 | ✅ AIC/UART/I2C/PMU/FMI/PMGR/chipid |
| iPad 2 iBoot 执行 | ✅ 跑到设备查找 |
| iPad 4 iBoot 执行 | ✅ 跑到 NAND FTL |
| Ghidra 反编译 | ✅ 1111 函数 + 全套脚本 |
| 假 blockdev | ✅ 链路通（被读 64 次） |
| **过 NAND 控制器层** | ❌ 当前门槛 |

## 六、建议

走 **B（跳层打桩）**：用 `FUN_9ff1b32c(0x81201000)` 在启动早期直接注册设备，绕开控制器。

如果要彻底解决，则需要 **A（实现 h2fmi）** —— 那是另一个量级的工程。

---

*生成于 2026-11-28。*


---

<!-- 假NAND-阶段总结.md -->
## 假 NAND 子项目：阶段总结（能进到 lookup，卡在一次数据异常）

## 一、已经建成的完整工具与方法链

| 环节 | 成果 |
| --- | --- |
| 反编译器 | **Ghidra 11.3.2 + JDK 21** 装好，无头分析 31 秒恢复 **1111 个函数** |
| 字符串 xref | 导出 **1454 条**（含所属函数名） |
| 反编译脚本 | `DumpFuncs` / `DumpStrRefs` / `DumpDecomp` 三个 Java 脚本 |
| 关键函数 | `register_blockdev`=`FUN_9ff1b32c`，`lookup_blockdev`=`FUN_9ff1b964`，`strcmp`=`FUN_9ff2af0c` |
| 关键常量 | 链表头 `0x9FF3C000`、名字偏移 `0x30`、read_hook 偏移 `0x1C`、syscfg 魔数 `0x53436667`、syscfg 偏移 `0x4000` |
| 假设备 | 结构体 + `read_hook` 桩 + trampoline 版 lookup |
| 假 NAND | 0x8000 字节缓冲，0x4000 处放合法 syscfg |

## 二、验证到的三个事实

1. **iBoot 确实用 `"nand_firmware"` 这个名字查设备**
   ```
   LOOKUP r0 = 0x9FF2BC8C -> "nand_firmware"
   ```
2. **`.bss` 尾部（0x9FF3C000 之后）是 iBoot 的堆**，预载的链表头会被清零、结构会被当空闲节点复用 → 必须放到 .bss 之外（我们挪到 `0x9FF3E100`）。
3. **trampoline 生效**：桩被成功执行 1 次，`lookup_blockdev` 把我们的设备交给了调用者。

## 三、当前卡点

设备被用上之后，发生一次**数据异常**，最终 `platform_halt`：

```
HALT r5 -> "arm_exception_abort"
```

尝试读异常栈拿真正出错 PC 时，断在 `0x9FF19850` 没有命中 —— 说明数据异常走的并不是我以为的 `0x9FF19840` 那个入口（那是 IRQ 的）。

## 四、下一步（按性价比）

| 方案 | 做法 | 说明 |
| --- | --- | --- |
| **A. 用 Ghidra 找异常入口** | 在 `ghidra_funcs.txt` 里找 `0x9FF198xx` 附近所有函数，确认 data abort 的向量处理入口，再断在"保存完 LR"之后 | 一步到位 |
| B. 反编译调用链 | 把 `FUN_9ff1c810` 的调用者、`FUN_9ff16844` 全部反编译，列出每一处 `dev+偏移` | 能确定布局，但更慢 |
| C. 用 QEMU 异常日志 | 之前给 tlb_helper 加过 `A5DBG_FAULT`，打开它直接看 `env->pc` | 最直接 |

**C 其实最快**：我们之前加过的 `arm_deliver_fault` 日志还在（打 `env->pc`），只要用 `-d unimp,guest_errors` 跑一次就能看到出错 PC。

## 五、项目整体状态

### 两条线共同的卡点

**没有真正的 NAND**。iPad 2 卡在"设备初始化/查找"，iPad 4 卡在"FTL 几何缺失"。

### 已有资产

- 源码仓库、19 篇分析文档、Ghidra 工程与三套导出脚本
- QEMU 两台机器 + AIC/UART/I2C/PMU/FMI/PMGR/chipid 全套模型
- iPad 2（4.3、9.0）与 iPad 4（6.1.3）的固件、密钥、解密镜像
- 假 blockdev 全套：结构、hook 桩、trampoline、假 syscfg

### 还缺

| 目标 | 缺口 |
| --- | --- |
| iPad 2 过设备查找 | 修好数据异常 + 让 syscfg 被接受 + img3 签名绕过 |
| iPad 4 过 FTL | NAND 几何表（源码里是空的）+ FTL 元数据 |
| 跑内核 | kernelcache 加载、boot_args、设备树 |

---

*生成于 2026-11-28。*


---

<!-- 假NAND数据格式与签名门槛.md -->
## 假 NAND 数据格式：到这一步需要"造一份真镜像"

## 一、这轮搞清的两件事

### 1. iBoot 要两个块设备

```c
iVar1 = lookup_blockdev("nand_firmware");   // 固件分区
if (iVar1) FUN_9ff1c810(iVar1, 0, 0);       // 读第 0 块

iVar1 = lookup_blockdev("nand_syscfg");     // syscfg 分区
if (iVar1) FUN_9ff16844(iVar1);             // 校验 syscfg 头
```

之前只匹配了 `nand_firmware`，`nand_syscfg` 返回 NULL，所以 syscfg 校验从未执行 ——
这就是"为什么永远走不到镜像查找"的直接原因。

改成匹配 `nand_` 前缀后，两个设备各被读约 32 次（合计 64 次），**但随即跳到 `0x8124B5BC` 执行全 0** ——
因为我们提供的数据除 syscfg 头外全是 0，iBoot 按 `entries` 遍历时算出了非法指针。

### 2. syscfg 之后是"窗口设置"

```c
FUN_9ff1b5d4(dev, 0x2000, 0, 0x6000);   // 把可读窗口限制在 0x2000..0x8000
```
之后所有读取都被限制在这个窗口内 —— 说明**镜像表就放在 0x2000–0x7FFF**。

## 二、要"造一份真镜像"还缺什么

| 区域 | 需要的内容 | 难点 |
| --- | --- | --- |
| 0x4000 | syscfg 头（magic/used/total/version/entries） | ✅ 已实现 |
| 0x2000–0x7FFF | **syscfg 条目表** | 结构未完全确认 |
| 同上 | **img3 镜像表**（LLB/iBoot/DT/kernel 的偏移与长度） | 格式未确认 |
| 各区 | **加密 + 签名的 img3 数据** | ❌ 我们没有私钥，无法生成合法签名 |

## 三、真正的门槛：签名

即使把 syscfg 条目和镜像表都摆对，iBoot 加载镜像时还会做：

1. **img3 的 SHSH 校验**（需要 Apple 签名的 SHSH blob）；
2. **PKI 证书链校验**（需要 Apple 私钥签名）。

我们手上只有**解密后的 payload**，没有对应的签名 —— 所以"造一份能被 iBoot 接受的镜像"在密码学上不可行。

**除非**：把签名校验的代码 patch 掉（这是越狱工具常用的手法）。

## 四、所以接下来只有两条路

| 路线 | 内容 | 代价 |
| --- | --- | --- |
| **A. patch 签名校验** | 找到 img3 校验分支（`image3_load` 里的 PKI/SHSH），改成无条件通过 | 中，需要继续逆向 |
| B. 停在"设备层已验证" | 承认在没有私钥的情况下无法让 iBoot 加载真实镜像 | 无 |

## 五、当前成果盘点

| 层 | 状态 |
| --- | --- |
| 源码仓库 + 构建 + 测试 | ✅ |
| 符号恢复（235 符号） | ✅ |
| QEMU 两台机器 + 10 余个设备模型 | ✅ |
| iPad 2 iBoot：时钟、内存、I2C、NAND 双设备、DSIM、CLCD | ✅ |
| 假 blockdev（注入/注册/读取） | ✅ 验证到"读取 64 次" |
| iPad 4 iBoot：自搬迁、CP15、FMI、AIC | ✅ |
| Ghidra 工具链 + 全套脚本 | ✅ |
| **镜像签名** | ❌ 密码学上不可行，只能 patch |

## 六、建议

如果目标是"让 iBoot 真正加载并运行 kernelcache"，**必须走 A（patch 签名校验）**。
这是整个项目里最后一个"技术性"门槛 —— 过了它，剩下的就是数据和设备模型。

---

*生成于 2026-11-29。*


---

<!-- 假NAND设计.md -->
## 假 NAND 设计（iPad 2 先行）

## 一、为什么从 iPad 2 开始

| | iPad 2 (4.3 / A5) | iPad 4 (6.1.3 / A6X) |
| --- | --- | --- |
| 当前卡点 | 设备扫描循环（等块设备） | `_LookupFTL` 除零（要几何） |
| 需要的抽象层 | 一个 `blockdev` | 几何 + FTL 元数据 + 页数据 |
| 难度 | **低**（iBoot 自带 `mem_blockdev`） | 高（要伪造 FTL） |

iPad 2 的 iBoot 里有现成的 **`create_mem_blockdev()`**：用一块内存当块设备。假 NAND 只需要"内存块设备 + 预载镜像"，不需要碰 FMI/FTL。

## 二、iBoot 的块设备接口（源码 `include/lib/blockdev.h`）

```c
struct blockdev {
    struct blockdev *next;      // 链表
    ...
    uint32_t block_size;
    uint32_t block_count;
    ...
    int (*read_hook)(struct blockdev *, void *ptr, off_t offset, uint64_t len);
    int (*read_block_hook)(struct blockdev *, void *ptr, block_addr block, uint32_t count);
    int (*write_hook)(struct blockdev *, const void *ptr, off_t offset, uint64_t len);
    int (*write_block_hook)(struct blockdev *, const void *ptr, block_addr block, uint32_t count);
    int (*erase_hook)(struct blockdev *, off_t offset, uint64_t len);
};

int register_blockdev(struct blockdev *);
struct blockdev *lookup_blockdev(const char *name);
struct blockdev *create_mem_blockdev(const char *name, void *ptr, uint64_t len, uint32_t block_size);
```

## 三、已经定位到的地址（iPad 2 4.3 镜像）

**块设备链表头在 `0x9FF39E20`**（RAM 里的 .bss），被 5 处代码引用：

```
0x9FF0FFB4   0x9FF1013C   0x9FF1022C   0x9FF10334   0x9FF10488
```

这几个地址落在同一片函数区（`0x9FF0FF00–0x9FF10500`），就是 `register_blockdev` / `first_blockdev` / `next_blockdev` / `lookup_blockdev` 的实现。

而"设备扫描循环"在 `0x9FF102FC`，它扫描的表正是这个链表（表项 +0x4C 处是某个回调/标志）。

## 四、两种实现路线

### 路线 1：调用 `create_mem_blockdev`（推荐）

在启动早期插入一段桩代码：

```asm
ldr  r0, =name        ; "nand0"
ldr  r1, =buffer      ; 预载的 NAND 镜像（用 -device loader 放进来）
ldr  r2, =len
movs r3, #4096        ; block size
bl   create_mem_blockdev
bl   register_blockdev
```

需要：
1. `create_mem_blockdev` 的地址（还没定位，但它在 `0x9FF0FF00–0x9FF10500` 一带的可能性很高）；
2. 一个调用时机（可以 patch 扫描循环前的某条 `bl`）。

### 路线 2：手工构造 blockdev 结构（更可控）

自己按 `struct blockdev` 布局在 RAM 里摆一个结构体（`next`/`block_size`/`block_count`/五个 hook），
hook 指向我们写的桩（`read_block` 直接 `memcpy` 自预载缓冲）。

需要：
1. 结构体的**精确偏移**（源码有字段定义，但要确认编译后的 padding）；
2. `register_blockdev` 的地址（上面 5 个候选之一）。

## 五、建议的实施顺序

1. **确认 `register_blockdev`**：在 5 个候选地址里，找"遍历链表到末尾再把参数写进 next"的那个；
2. **确认 `create_mem_blockdev`**：找调用 `construct_blockdev` 并把 hook 设成 memcpy 系的函数；
3. **写桩**：`bl create_mem_blockdev` + `bl register_blockdev`；
4. **挂接**：patch 扫描循环前的调用点，让桩先跑；
5. **预载**：用 `-device loader` 把一份"假固件分区"（含 img3 镜像表）放到桩用的缓冲地址。

## 六、风险

- `blockdev_read` 的上层（`image3_load`）还会做**签名校验**：我们的假镜像没有 SHSH/CERT，可能被拒；
  → 需要同时 patch `image3` 的校验分支（或者构造"无签名"的 img3）。
- 设备树（`dtre`）也要从同一个假 NAND 读出来，格式要正确。

## 七、下一步（本轮结论）

这已经不是"加一个 QEMU 设备"能完成的事，而是**在 iBoot 进程内注入一个伪造的块设备**。工作量估计：

| 步骤 | 预估 |
| --- | --- |
| 定位 `register_blockdev` / `create_mem_blockdev` | 1–2 轮 |
| 写桩 + 挂接 + 预载 | 1–2 轮 |
| 处理 img3 签名校验 | 2–3 轮 |

---

*生成于 2026-11-28。*


---

<!-- 假blockdev-trampoline与异常.md -->
## 假 blockdev 第三轮：trampoline 生效，但仍有数据异常

## 一、这轮做的改进

### 1. 结构体"填满安全值"

把 0x100 字节里所有 4 字节对齐的位置都填成 `fail` 桩（返回 -1），只有：

| 偏移 | 值 |
| --- | --- |
| 0x00 | next = 0 |
| 0x08 | block_size = 0x200 |
| 0x0C | block_count = 0x4000 |
| 0x10 | block_shift = 9 |
| 0x1C | **read_hook** = 真桩 |
| 0x30 | name = `"nand_firmware"` |

这样即使调用者按别的偏移取函数指针，也不会跳到坏地址。

### 2. lookup 改成 trampoline

之前是"任何 lookup 都返回我们的设备"，太粗暴。现在改成：

```asm
_lk:
    ldr  r1, =0x9FF2BC8C        /* "nand_firmware" */
    mov  r2, r0
1:  ldrb r3, [r1]
    ldrb r4, [r2]
    cmp  r3, r4
    bne  2f
    cmp  r3, #0
    beq  3f
    adds r1, #1
    adds r2, #1
    b    1b
3:  ldr  r0, =0x9FF3E100        /* 只有名字匹配才返回我们的设备 */
    bx   lr
2:  movs r0, #0                 /* 其它一律 NULL */
    bx   lr
```

## 二、结果

| 指标 | 上一轮 | 这一轮 |
| --- | --- | --- |
| 桩是否执行 | 0 次 | **1 次** ✓ |
| 结束位置 | 异常循环 | `0x9FF17C86`（halt 自旋） |
| halt 原因 | — | **`arm_exception_abort`** |

也就是说：**trampoline 成功让 `lookup_blockdev("nand_firmware")` 返回了我们的设备**，iBoot 也确实用上了它（桩被调用了 1 次），但随后发生了一次数据异常，最终走到 `platform_halt`。

## 三、下一步的诊断点

异常处理入口（`0x9FF19840`）会做 `sub lr, lr, #4` 再保存，所以：

- 我们之前在向量 `0x10` 抓到的 `lr=0x9ff1984c` 是**异常处理内部**的地址，不是出错指令；
- 要拿到真正的出错 PC，需要在异常处理保存完寄存器后**读栈上的 LR**（或者直接看 `0x9FF19844` 之后压栈的那一份）。

具体做法：断在 `0x9FF19850`（`stmfd sp!,{r0}` 之后），读 `[sp]` 附近保存的 LR 值 —— 那才是出错指令的地址。

## 四、已知/待确认的偏移

| 偏移 | 字段 | 状态 |
| --- | --- | --- |
| 0x1C | read_hook | ✅ Ghidra 确认 |
| 0x30 | name | ✅ Ghidra 确认 |
| 0x08 / 0x0C | block_size / block_count | ⚠️ 按源码推测 |
| 其它 | flags / hooks | ⚠️ 已用 fail 桩兜底 |

## 五、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/iBoot_fakebdev2.bin` | trampoline 版 iBoot |
| `/tmp/bdev_struct3.bin` | 填满安全值的结构 |
| `/tmp/lk_cave.bin` | trampoline 桩（0x9FF3E300） |
| `/tmp/bdev_stub.bin` | read_hook / fail 桩 |
| `/tmp/fake_nand.bin` | 假 NAND（含 syscfg） |
| `qemu-fake-bdev4.sh` / `qemu-gdb-halt-fk.sh` | 运行与调试 |

---

*生成于 2026-11-28。*


---

<!-- 假blockdev-函数全解.md -->
## 假 blockdev：Ghidra 把关键函数全反编译出来了

## 一、`register_blockdev` 确认

`FUN_9ff1b32c` 的反编译结果一目了然：

```c
undefined4 FUN_9ff1b32c(undefined4 *dev)
{
  puVar1 = DAT_9ff1b338;      // -> 0x9FF3C000（链表头变量）
  *dev = *DAT_9ff1b338;       // dev->next = head
  *puVar1 = dev;              // head = dev
  return 0;
}
```

**这就是 `register_blockdev()`：把设备插到链表头，链表头在 `0x9FF3C000`。**

## 二、`lookup_blockdev` 也确认了

`FUN_9ff1b964`：

```c
puVar2 = *DAT_9ff1b988;                        // 0x9FF3C000
while (puVar2 != 0 && FUN_9ff2af0c(puVar2 + 0xc, name) != 0)
    puVar2 = *puVar2;                          // 沿 next 走
return puVar2;
```

- 链表头同样是 **`0x9FF3C000`**；
- **比较的名字在结构体偏移 48**（`puVar2 + 0xc`，`undefined4*` 单位）；
- `FUN_9ff2af0c` 就是 **strcmp**。

## 三、read hook 的偏移也拿到了

`FUN_9ff1c810(dev, a, b)`：

```c
iVar2 = (**(code **)(param_1 + 0x1c))(param_1, iVar1, param_2, param_3, 0x200);
if (iVar2 == 0x200) { ... }
```

**`read_hook` 在偏移 0x1c（28）**，签名是 `(dev, buf, off_lo, off_hi, len)`（因为 `off_t` 是 64 位，占两个参数）。
它一次读 0x200 字节，返回值是读到的字节数。

## 四、意外收获：iBoot 在读 syscfg

`FUN_9ff16844`：

```c
iVar3 = FUN_9ff1b964(...);                       // lookup_blockdev
iVar4 = (**(code **)(iVar3 + 0x1c))(iVar3, &local_2c, 0x4000, 0, 0x18);
if (0 < iVar4 && local_2c == DAT_9ff168ac) {     // 魔数比较
    FUN_9ff2ae78(DAT_9ff168b0, local_20, local_18, local_28, local_24);
    FUN_9ff1b5d4(iVar3, 0x2000, 0, 0x6000);
    ...
    return 1;
}
```

- 它从设备**偏移 0x4000** 读 **0x18 字节**；
- 检查首字 == `DAT_9ff168ac` = **`0x53436667`**（内存里是 `"gfCS"`，即 Apple 的 **syscfg 魔数**）；
- 匹配后打印：`"SysCfg: version 0x%08x with %d entries using %d ..."`。

也就是说：**假 NAND 只要在偏移 0x4000 放一个像样的 syscfg（首字 0x53436667），iBoot 就会认为找到了有效的 NAND 固件设备。**

## 五、现在完全可以动手了

拼图已经齐了：

| 要素 | 值 |
| --- | --- |
| 链表头 | `0x9FF3C000`（.bss 内，需跳过清零才能预载） |
| 名字偏移 | 48（"nand_firmware" / "nand_syscfg"） |
| read_hook 偏移 | 0x1C（28） |
| 设备需要提供的 | 偏移 0x4000 处的 syscfg（首字 `0x53436667`） |
| 注册函数 | `FUN_9ff1b32c` |

**下一步的注入方式（不需要改代码）**：

1. 用 `iBoot_nobsszero.bin`（已跳过 .bss 清零）；
2. 在 `0x9FF3C000` 预载一个指针 → 指向我们的 fake blockdev；
3. fake blockdev 放在 `0x9FF3D200`：
   - `+0x00` next = 0
   - `+0x1C` read_hook → 桩（从 `0x81000000 + off` 拷 `len` 字节）
   - `+0x30` name = `"nand_firmware"`
4. 在 `0x81004000` 放假的 syscfg（首字 `0x53436667` + version/entries）。

## 六、反编译产物

| 文件 | 内容 |
| --- | --- |
| `artifacts/ghidra_nand_decomp.c` | NAND 初始化/查找函数 |
| `artifacts/ghidra_bdev_decomp.c` | `register_blockdev` / `lookup_blockdev` / `strcmp` 相关 |
| `artifacts/ghidra_bdev_fields.c` | 字段偏移（read_hook @0x1c、syscfg 读取） |
| `artifacts/ghidra_funcs.txt` | 1111 个函数 |
| `artifacts/ghidra_strrefs.txt` | 1454 条字符串引用（含函数名） |

---

*生成于 2026-11-28。*


---

<!-- 假blockdev-劫持成功但布局未全对.md -->
## 假 blockdev 第二轮：lookup 被成功劫持，但结构体布局还差一点

## 一、这轮的关键突破：找到了"为什么没被用"

在 `lookup_blockdev`（`0x9FF1B964`）下断点，拿到实锤：

```
LOOKUP r0(name) = 0x9FF2BC8C -> "nand_firmware"     ← 名字对得上！
list head [0x9FF3C000] = 0x00000000                  ← 链表头被清零了
our struct @0x9FF3D200:
0x9ff3d200: 0x9ff3d200 0x9ff3d200 0x00000000 ...     ← 被 iBoot 的堆复用
```

**两个发现**：

1. iBoot 确实在用 `"nand_firmware"` 这个名字查设备 —— 名字选对了；
2. 但 `.bss` 尾部（`0x9FF3C000` 之后）**是 iBoot 的堆区**：链表头被清零、我们的结构被当成空闲链表节点（自指指针是典型特征）。

## 二、于是改成直接劫持 lookup

```c
/* 0x9FF1B964 原本：pullup + 遍历链表 */
/* 改成：ldr r0, =0x9FF3E100 ; bx lr */
patch bytes: 00 48 70 47 00 e1 f3 9f
```

同时把假设备结构挪到 **`.bss` 之外**：

```
0x9FF3E100  结构（next/block_size/block_count/read_hook@0x1C/name@0x30）
0x9FF3E200  read_hook 桩
```

## 三、结果：劫持成功，但接着数据异常

```
桩是否被执行（0x9ff3e2xx）: 0
最后执行的块: 0x00000010  ldr pc,[pc,#0x18]     ← 数据异常向量
               0x9ff1987c  push {...}          ← 异常处理里循环
```

gdb 抓现场：

```
ABORT pc=00000010 lr=9ff1984c r0=9ff3e100
```

**`r0` 正是我们返回的结构地址** —— 说明 `lookup_blockdev` 的补丁生效了（调用者拿到了我们的设备），
但紧接着在访问结构体字段时发生了数据异常。

## 四、说明什么

- **注入链路是通的**：`lookup_blockdev("nand_firmware")` → 返回我们的结构；
- **结构体布局还不完全对**：调用者按真实 `struct blockdev` 的偏移去取值，我们填的字段有偏差（或某个 hook 偏移不对，导致跳到坏地址）。

已知的可靠偏移（Ghidra 反编译给出）：

| 偏移 | 字段 | 依据 |
| --- | --- | --- |
| 0x1C | read_hook | `FUN_9ff1c810` 的 `(**(code**)(dev+0x1c))(...)` |
| 0x30 | name | `lookup` 的 `strcmp(dev+0xc*4, name)` |

其余字段（block_size / block_count / 其它 hook）的偏移还没从反编译里逐条确认。

## 五、下一步

1. 用 Ghidra 反编译 `FUN_9ff1c810` 的**调用者**（以及 `FUN_9ff16844`），把 `dev + 偏移` 的每一处都列出来；
2. 按清单补齐结构体（尤其是其它 hook 的偏移，避免跳到坏地址）；
3. 重跑，应该能走到"读 syscfg → 找到固件分区"。

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/iBoot_fakebdev.bin` | 劫持了 lookup 的 iBoot |
| `/tmp/bdev_struct2.bin` | 假设备结构（0x9FF3E100） |
| `/tmp/bdev_stub.bin` | read_hook 桩（0x9FF3E200） |
| `/tmp/fake_nand.bin` | 假 NAND（含 0x4000 处 syscfg） |
| `qemu-fake-bdev2.sh` / `qemu-gdb-abort2.sh` | 运行与调试脚本 |

---

*生成于 2026-11-28。*


---

<!-- 假blockdev-卡在控制器初始化.md -->
## 假 blockdev 造出来了：能过 blockdev 层，但卡在 NAND 控制器初始化

## 一、这轮造的东西

按上一轮的 Ghidra 结论，把 fake blockdev 完整搭了起来：

### 1. read_hook 桩（Thumb，34 字节）

```asm
_rb:                     /* read_hook(dev, ptr, off_lo, off_hi, len) */
    push {r4,r5,r6,r7,lr}
    ldr  r4, =0x81000000
    adds r4, r4, r2      /* src = 0x81000000 + off */
    ldr  r6, [sp, #20]   /* len 是第 5 个参数 */
    movs r5, #0
1:  cmp  r5, r6
    bge  2f
    ldrb r7, [r4, r5]
    strb r7, [r1, r5]
    adds r5, #1
    b    1b
2:  movs r0, r6          /* 返回读到的字节数 */
    pop  {r4,r5,r6,r7,pc}
```

### 2. blockdev 结构（0x50 字节，按 Ghidra 推出的偏移）

| 偏移 | 字段 | 值 |
| --- | --- | --- |
| 0x00 | next | 0 |
| 0x08 | block_size | 0x200（512） |
| 0x0C | block_count | 0x4000（8 MiB） |
| **0x1C** | **read_hook** | 桩地址 |
| 0x20/0x24/0x28/0x2C | 其余 hook | 失败桩 |
| **0x30** | **name** | `"nand_firmware"` |

### 3. 预载布局

```
0x9FF3C000  链表头 -> 0x9FF3D200
0x9FF3D200  blockdev 结构
0x9FF3D300  read_hook 桩
0x81000000  假 NAND（0x8000 字节，0x4000 处放 syscfg 魔数 0x53436667）
```

## 二、跑的结果

| 版本 | 结果 |
| --- | --- |
| 原版（.bss 清零 + 无补丁） | 卡在 `0x9FF10318` 的等待（`[entry+0x4C] != 0`） |
| 跳过 .bss 清零 + 假 blockdev | 同上 |
| 再把 `0x9FF1031A` 的 `beq` 改 `nop` | **前进了**，但卡在下一个等待：`0x9FF1020C`（`[r2+0x50] != 0`） |

反汇编显示这段（`0x9FF101FE`–`0x9FF1020C`）又是一个"轮询直到某个字段非零"的循环：

```asm
0x9ff10208:  ldr  r3, [r2, #0x50]
0x9ff1020a:  cmp  r3, #0
0x9ff1020c:  beq  0x9ff101fe
0x9ff101fe:  mov  r0, r6
0x9ff10200:  bl   0x9ff18960      ; 带超时的等待
```

## 三、这说明什么

我们造的是 **blockdev 层**（`register_blockdev` / `lookup_blockdev`），而 iBoot 现在卡在**更底层的 NAND 控制器（h2fmi）初始化**上 —— 那一层在操作 `0x9FF39E20` 开始的 **0x54 字节控制器上下文数组**，等的是硬件寄存器位。

也就是说：**blockdev 层已经打通了（Ghidra 验证过 register/lookup/字段偏移），但 iBoot 在"找设备"之前先要 NAND 控制器初始化成功。**

## 四、下一步（两条）

| 方案 | 做法 | 说明 |
| --- | --- | --- |
| **A. 继续 patch 等待点** | 把 `0x9FF1020C` 等几处 `beq` 依次 nop | 打地鼠，但每处都能前进一点 |
| **B. 让控制器初始化"成功"** | patch `FUN_9ff10230` 直接返回 0，或在控制器上下文里预置"已就绪"字段（值来自 Ghidra 反编译） | 更彻底 |

有了 Ghidra，**B 已经可行**：`FUN_9ff10230` 的反编译显示它填 `+0x1c/+0x20/+0x24/+0x4c/+0x28/+0x2c/+0x30` 等字段，我们只要照抄一遍并把状态字段置成"成功"即可。

## 五、资产

| 文件 | 说明 |
| --- | --- |
| `bdev_hook.s` | read_hook 桩 |
| `build-fake-bdev.sh` | 组装桩 + 结构 + 假 NAND |
| `qemu-run-fake-bdev.sh` / `qemu-fake-bdev-wait.sh` | 运行脚本（含补丁版镜像） |
| `artifacts/iBoot_nobsszero.bin` / `iBoot_nobss_wait.bin` | 跳过 .bss 清零 / 再 nop 掉等待 |

---

*生成于 2026-11-28。*


---

<!-- 双NAND设备打通.md -->
## 两个 NAND 设备名都匹配上了：iBoot 读取 64 次，但跳到未初始化内存

## 一、关键发现：iBoot 需要**两个**块设备

`FUN_9ff00aec` 的反编译：

```c
void FUN_9ff00aec(void)
{
  iVar1 = lookup_blockdev(*DAT_9ff00b1c);      /* "nand_firmware" */
  if (iVar1 != 0) FUN_9ff1c810(iVar1, 0, 0);

  uVar2 = *DAT_9ff00b20;                       /* "nand_syscfg" */
  iVar1 = lookup_blockdev(uVar2);
  if (iVar1 != 0) FUN_9ff16844(uVar2);         /* syscfg 校验 */

  FUN_9ff1c6f0(0);
}
```

两个名字指针经过两级解引用确认：

```
0x9FF347DC -> 0x9FF2BC8C  "nand_firmware"
0x9FF347E8 -> 0x9FF2BC9C  "nand_syscfg"
```

**之前我们的 trampoline 只匹配 `"nand_firmware"`，`"nand_syscfg"` 返回 NULL → syscfg 校验被跳过 → 启动不成功 → 5 秒超时关机。**

## 二、改成匹配 `"nand_"` 前缀之后

```asm
_lk:
    push    {r4, lr}
    ldr     r1, =0x9FF2BC8C
    mov     r2, r0
    movs    r3, #5
1:  ldrb    r4, [r1]
    ldrb    r0, [r2]
    cmp     r4, r0
    bne     2f
    adds    r1, #1
    adds    r2, #1
    subs    r3, #1
    bne     1b
    ldr     r0, =0x81201000
    pop     {r4, pc}
2:  movs    r0, #0
    pop     {r4, pc}
```

结果：

| 指标 | 值 |
| --- | --- |
| trampoline 命中 | **64 次** |
| read_hook 命中 | **64 次** |
| 结束 | 跳到 `0x8124B5BC` 执行全 0 |

**iBoot 现在真的在读两个 NAND 设备了**（各 32 次左右）。

## 三、但读完之后跳飞了

`0x8124B5BC` 在 DRAM 里、远离我们的 8 KiB 缓冲（`0x81000000`+`0x8000`），说明 iBoot 从我们提供的数据里算出了一个**非法指针**并跳了过去。

原因：我们的假 NAND 里除了 0x4000 处的 syscfg 头，其余**全是 0**。iBoot 按 syscfg 的 `entries` 字段去遍历条目，读到全 0 就得到无效的偏移/长度。

## 四、下一步：让数据"看起来像真的"

需要往假 NAND 里补：

| 区域 | 内容 |
| --- | --- |
| 0x0000–0x1FFF | 引导区（可以全 0，但要合法） |
| **0x2000–0x7FFF** | syscfg 条目区（每条目的结构需从反编译确认） |
| 0x4000 | syscfg 头（magic/used/total/version/entries） |
| 之后 | img3 镜像表（LLB/iBoot/DT/kernelcache 的偏移与长度） |

## 五、当前状态

| 阶段 | 状态 |
| --- | --- |
| 时钟/PMGR/内存/I2C | ✅ |
| NAND 双设备（firmware + syscfg） | ✅ **本轮打通** |
| DSIM / CLCD | ✅ |
| 5 秒启动超时 | 🟡 已定位（因为镜像无效） |
| **假 NAND 数据内容** | 🟡 **当前卡点**（除 syscfg 头外全 0） |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `lookup_nand_prefix.s` | 匹配 `nand_` 前缀的 trampoline |
| `artifacts/nand.log` | 本轮 in_asm 日志 |
| `read-two-names.py` / `read-names2.py` | 名字指针解析 |

---

*生成于 2026-11-29。*


---

<!-- 最小NAND第一步.md -->
## 最小 NAND 块设备（第一步）：h2fmi 控制器骨架已接入，但 iBoot 还没走到驱动

## 一、这轮做了什么

新增 `hw/misc/apple_a5_fmi.c`（h2fmi 寄存器骨架），并挂到 4 个控制器：

```c
/* 源码 hwregbase.h:28-31 */
FMI0..FMI3 = 0x31200000, 0x31300000, 0x31400000, 0x31500000
```

寄存器布局按 `drivers/apple/h2fmi/H2fmi_8940regs.h` 分四个区：

| 区 | 偏移 | 内容 |
| --- | --- | --- |
| FMI | 0x00000 | CONFIG / CONTROL / STATUS / INT_PEND / INT_EN / HW_VERSION / DATA_SIZE / RAW_PAGE / BUFFER |
| FMC | 0x40000 | ON / VER / CMD / ADDR0-2 / DATANUM / STATUS / NAND_STATUS |
| ECC | 0x80000 | — |
| CMD | 0xC0000 | — |

目前实现的语义：`FMI_HW_VERSION = 0x00030001`（对应 FMI_VERSION 3.1）、`DATA_SIZE = 0x200`、`RAW_PAGE = 0x840`、`STATUS`/`FMC_STATUS` 报 ready、`FMC_ON` 报已上电；`FMC_CMD` 写入时记录并立即置完成位。数据和 ID 读取还没实现——先看 trace 再定。

## 二、运行结果：iBoot 只碰了 3 个寄存器

```
FMI 访问: 6 次      FMI 命令: 0 次
a5-fmi: write 0x00004 = 0x00000006     // FMI_CONTROL
a5-fmi: write 0x00010 = 0x00000000     // FMI_INT_EN
a5-fmi: write 0x0000c = 0x0000000f     // FMI_INT_PEND
（以上重复一次）
```

之后就回到那个设备扫描循环：

```asm
0x9ff102fc:  mov  r0, fp
0x9ff102fe:  bl   0x9ff18960        ; 返回 0（没有设备）
0x9ff10306:  ldr  r1, [sp, #4]
0x9ff10308:  rsb  r3, r1, r0        ; r3 = 返回值 - 上次值
0x9ff10312:  add.w r3, r4, r6       ; 表 0x9ff39e20 + r3*7
0x9ff10316:  ldr  r3, [r3, #0x4c]   ; 表项 +0x4C
0x9ff10318:  cmp  r3, #0
0x9ff1031a:  beq  0x9ff102fc        ; 仍为 0 -> 继续等
```

gdb 读到：表基址 `0x9ff39e20`（RAM 里的 .bss 表），表项全 0。

## 三、关键判断：驱动在镜像里，但还没被调用

搜常量 `0x31200000`（FMI0 基址）在 4.3 iBoot 镜像里**出现 12 次** —— 说明 h2fmi 驱动确实编译进去了；只是**当前启动流程还没走到它**。

那 6 次寄存器写更可能来自上电/时钟代码（打开 FMI 的时钟门控和中断），而不是驱动初始化。

也就是说：iBoot 现在卡在"等一个块设备注册"，而块设备注册（`nand_init` → `h2fmi_init` → `bdev_register`）排在更后面或者依赖某个前置条件。

## 四、下一步（两条）

| 方案 | 做法 | 说明 |
| --- | --- | --- |
| **A. 追 `0x9ff18960`** | 反汇编这个函数，看它统计的是什么（块设备数量？镜像数量？），再找谁负责注册 | 最直接，半小时级 |
| **B. 直接让扫描通过** | 把 `0x9ff1031a` 的 `beq` 改 `nop`（和之前 dtskip 一样），看 iBoot 进入下一步会不会去初始化 NAND | 快，但属绕过 |

我建议 **A**：确认它等的是"块设备数量"还是"启动镜像数量"后，才能决定是补 `bdev` 注册还是补镜像扫描——这两条路后面完全不同。

## 五、进度

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指、AIC TIME、chipid、I2C+PMU、AIC 节拍 | ✅ |
| 时钟/PLL、门控 ack、内存大小 | ✅ |
| UART ×7 | ⚠️ 已映射，未走到输出 |
| **h2fmi 控制器骨架** | ✅ **本轮（4 实例 + 寄存器区）** |
| NAND 页面/ID 读写 | ⬜ 待 trace 定 |
| **块设备注册链路** | 🟡 **当前卡点** |
| 设备树 | ❌ |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-add-fmi.sh   # 编译并接入 4 个 FMI
bash /mnt/e/iOS/iboot-build/qemu-run-fmi.sh   # 跑，看 FMI 访问统计
bash /mnt/e/iOS/iboot-build/qemu-gdb-scan.sh  # gdb 看扫描表
python3 /mnt/e/iOS/iboot-build/find-fmi-const.py  # 确认驱动是否在镜像里
```

---

*生成于 2026-11-24。*


---

<!-- 条目字段验证.md -->
## syscfg 条目字段验证：数据确实被使用（但格式仍未完全确定）

## 一、这轮做的实验

按反编译推测的布局，造了两份不同的 syscfg 条目：

| 样本 | entry[1]（起始） | entry[2]（长度） | 结果 |
| --- | --- | --- | --- |
| A | `0x2000` | `0x6000` | 读桩 64 次 → 跳到 **`0x81224FFC`** |
| B | `0x4000` | `0x2000` | 读桩 64 次 → 跳到 **`0x8121BFFC`** |

## 二、这说明什么

**跳转目标随我们给的条目字段而变化** —— 说明 `entry[1]` / `entry[2]` 确实参与了地址计算，条目格式的"前半部分"方向是对的。

但两个样本都仍然跳到 DRAM 里未初始化的区域（`0x8122xxxx` / `0x8121xxxx`），说明：

- 我们给的"起始/长度"组合还不对，或者
- 条目里还有别的字段（类型/加载地址/校验）没填对，或者
- iBoot 期望**多个条目**（分别描述 LLB/iBoot/DT/kernel 的位置），单条目会让它算到空处

## 三、当前掌握的条目信息

| 偏移 | 含义（推测） | 依据 |
| --- | --- | --- |
| +0x00 | magic `"CNTB"`（0x434E5442） | 反编译直接确认 |
| +0x04 | 参与地址计算（疑似起始） | 两份样本跳转目标不同 |
| +0x08 | 参与地址计算（疑似长度） | 同上 |
| +0x0C | 未知 | 反编译显示被搬到 buf+24 |
| +0x10 | 未知 | — |

## 四、结论

- **条目表位置与魔数已确定**（0x4018 + i*0x14，"CNTB"）；
- **字段语义部分确定**（前两个字段参与地址计算）；
- **完全还原仍需**：反编译 `FUN_9ff16740` 的返回值使用者，看它把 `buf[0] / buf[20] / buf[24]` 当作什么（很可能是"偏移 / 长度 / 类型"三元组）。

## 五、这轮的完整交付

除这份记录外，项目总览见：

- `项目最终交付说明.md`（总）
- `项目总览.md`（分模块）
- `syscfg条目格式确定.md`（本条目的格式）
- 30+ 篇过程文档、60+ 个脚本、Ghidra 工程与 1111 函数导出

---

*生成于 2026-11-29。*

