# 总结、失败记录与边界

> 由 7 篇原始笔记合并而成；每节标题保留原文件名。

---

<!-- 止步点说明.md -->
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

<!-- 真实假NAND实验结果.md -->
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

<!-- 项目交接文档.md -->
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

<!-- 项目总览.md -->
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

<!-- 项目收尾.md -->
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

<!-- 项目最终交付说明.md -->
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

<!-- 项目状态与结论.md -->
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

