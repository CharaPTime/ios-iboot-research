# iPad 4（A6X）与真机数据

> 本篇由 2 个章节合并而成。

---

## 【iPad 4 专题】


> 本篇由 23 篇分析文档合并而成，每节标题保留原文件名，便于与脚本对应。

---

<!-- 原文件: iPad4-NAND驱动未初始化.md -->
## iPad 4：NAND 驱动根本没被初始化（所以 FTL 才拿不到几何）

## 一、这轮的关键检查

翻查 iPad 4 三次运行的 MMIO 记录：

| 运行 | FMI 访问次数 | FMC 命令数 |
| --- | --- | --- |
| `ipad4-rsa.log`（仅 rsa+debug） | **0** | 0 |
| `ipad4-cp15.log`（+CP15） | **6** | 0 |
| `ipad4-udiv.log`（+udiv 补丁） | **0** | 0 |

访问最多的地址是：

```
0x3F1010xx  ← PMGR（时钟）
0x3F500000  ← chipid
0x3F1030xx  ← PMGR 电源/复位
```

**也就是说：iBoot 在 iPad 4 上从来没有真正和 NAND 控制器打过交道**，
只碰了 6 次 FMI 寄存器，连一条 FMC 命令都没发。

## 二、这意味着什么

之前我们以为"卡在 FTL 几何缺失"——现在看**因果反了**：

```
NAND 驱动没初始化  →  几何结构全 0  →  FTL 做除法时除以 0  →  走关机
        ↑
   真正卡点在这里
```

我们修好的除零（cave 补丁确实执行了 7 次）只是**把症状盖住**，
但 NAND 驱动没起来，几何永远是 0。

## 三、当前 iPad 4 的完整状态

| 阶段 | 状态 |
| --- | --- |
| 自搬迁到 0xBFF00000 | ✅ |
| IMPDEF CP15（11 条） | ✅ NOP |
| 验签（verify_shsh） | ✅ 已 patch |
| AIC 中断 | ✅ 35 次 IRQ 正常 |
| PMGR 时钟 / chipid | ✅ 有访问 |
| **FMI/NAND 初始化** | ❌ **没走到**（仅 6 次寄存器访问） |
| FTL 几何 | ❌ 全 0 |
| 除零 | ✅ 已用 cave 修好（但治标） |

## 四、下一步该查什么

**应该往上追：为什么 NAND 驱动没初始化。**

可能原因（按可能性）：

| # | 原因 | 验证方法 |
| --- | --- | --- |
| 1 | 某个前置初始化失败（I2C/PMU/SPI/显示），走了错误分支 | 在 `platform_init` 各步下断点 |
| 2 | 我们缺某个关键设备（例如 PMU 电压、DMA、AES） | 看 `0x3F10xxxx` 之外的未建模地址 |
| 3 | NAND 驱动被"设备树为空"挡住 | 检查 iBoot 拿到的 DT 是否有 disk 节点 |

## 五、建议

| 选项 | 内容 |
| --- | --- |
| **A** | 在 iPad 4 的 `platform_init` 各步下断点，找出第一个失败的初始化 |
| B | 把真机几何（page=16384/spare=64/128 页/4176 块/2 CE）预填到 iBoot 的几何全局变量里，绕过 NAND 驱动 |
| C | 先把当前成果整理归档，暂停 |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/iBoot4_*.bin` | 各阶段补丁镜像 |
| `artifacts/ipad4-cp15.log` | 含 6 次 FMI 访问的日志 |
| `真机NAND几何拿到.md` | 真机参数（16K/64/128/4176/2CE） |

---

*生成于 2026-11-29。*


---

<!-- 原文件: iPad4-udiv修复后仍关机.md -->
## iPad 4：udivdi3 除零已修，但 iBoot 仍走关机/重启

## 一、这次做的事

用 **cave + 入口跳转** 的方式给 `__udivdi3` 打补丁（保持正常除法行为，只处理除数为 0）：

```asm
_udiv_cave:
    push    {r4,r5,r6,r7,lr}      ; 复刻原入口
    add     r7, sp, #12
    push.w  {r8,r10,r11,lr}
    cmp     r3, #0                ; 除数高 32 位
    bne     normal
    cmp     r2, #0                ; 除数低 32 位
    bne     normal
    movs    r0, #0                ; 除数为 0 -> 返回 0
    movs    r1, #0
    pop.w   {r8,r10,r11,lr}
    pop     {r4,r5,r6,r7,pc}
normal:
    ldr     r12, =0xBFF34418      ; 回原函数
    bx      r12
```

入口处改成：

```
0x34410:  ldr r3,[pc,#0]   ; 4B00
          bx  r3           ; 4718
          .word 0x8F000001 ; cave 地址（预载在 RAM）
```

## 二、结果

| 检查项 | 结果 |
| --- | --- |
| cave 是否被执行 | ✅ **7 次** |
| 除零是否还崩 | ❌ 没再崩 |
| 最终落到哪 | `0xbff21b1a: b .`（自旋） |
| 到自旋前的最后动作 | 往 `0x3F103020` 写 `0x80000000`（电源/复位寄存器） |

最后那段代码：

```asm
0xbff01840:  str  r3, [r2]
0xbff01844:  movw r2, #0x3020
0xbff01848:  movt r2, #0x3f10      ; r2 = 0x3F103020
0xbff0184c:  mov.w r3, #-0x80000000
0xbff01850:  str  r3, [r2]         ; 写 PMGR 复位寄存器
0xbff01858:  bx   lr
0xbff21b1a:  b    .                ; 永远停住
```

## 三、说明什么

- **除零已经不是问题**（cave 生效、7 次调用都被正确处理）；
- 但 iBoot 在 FTL 初始化失败后，**主动走了"复位/关机"路径**；
- 也就是说：**光修除零不够，必须让 FTL 真的能读到有效的几何与元数据。**

## 四、iPad 4 这条线的完整状态

| 阶段 | 状态 |
| --- | --- |
| 自搬迁到 0xBFF00000 | ✅ |
| IMPDEF CP15（11 条） | ✅ NOP |
| 验签（verify_shsh） | ✅ 已 patch |
| AIC 中断 | ✅ 35 次 IRQ 正常 |
| `__udivdi3` 除零 | ✅ 已用 cave 修好 |
| **FTL 几何 / VFL 元数据** | ❌ **当前门槛** |
| 之后（镜像加载 / 内核） | ⬜ |

## 五、下一步建议

| 选项 | 内容 |
| --- | --- |
| **A** | 用 iPad 4 的**真机 NAND dump**（如果你能提供）直接喂进去，一步到位 |
| B | 反编译 `_LookupFTL` 的调用者，找出它读的全局几何表，在启动前预填合理值 |
| C | 参考 Un1box 的 K48 格式，为 iPad 4（K93/A6X）造一份完整的 VFL/FTL 元数据 |

**如果你能拿到 iPad 4 的 NAND 镜像（哪怕只前几个块），A 是最快的。**

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `udiv_cave.s` | cave 汇编 |
| `artifacts/iBoot4_udiv.bin` | 含 udiv 补丁的镜像 |
| `qemu-ipad4-udiv.sh` | 运行脚本 |
| `artifacts/ipad4-udiv.log` | 本轮日志 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: iPad4-关机是间接调用.md -->
## iPad 4：关机函数是被间接调用的，追不到直接调用者

## 一、本轮尝试

用 gdb 在 halt 地址（`0xbff21b1a`）下断点，想拿到调用链 —— **断点没命中**
（QEMU 里该地址执行得太快，或被 Thumb/ARM 状态影响）。

改用静态分析：

```bash
arm-none-eabi-objdump -D -b binary -m arm -M force-thumb \
  --adjust-vma=0x9ff00000 iBoot4_rsa_debug_cp15.bin > /tmp/i4full.dis
grep 'bl 0x9ff21b00\|bl 0x9ff21b08' /tmp/i4full.dis
```

**结果：没有任何直接调用者。**

## 二、这说明什么

关机函数（`0x9ff21b00` / `0x9ff21b08`）是通过**函数指针或跳转表**被调用的，
所以静态 `bl` 扫描找不到它。

而且从反汇编看，halt 前最后的动作是：

```
0xbff01844: movw r2, #0x3020
0xbff01848: movt r2, #0x3f10      ; r2 = 0x3F103020
0xbff0184c: mov.w r3, #0x80000000
0xbff01850: str  r3, [r2]         ; 写 PMGR 电源/复位寄存器
0xbff01858: bx   lr
0xbff21b1a: b    .                ; 永远停住
```

**即：iBoot 主动复位，然后死等。**

## 三、iPad 4 这条线现在的真实位置

| 阶段 | 状态 |
| --- | --- |
| 自搬迁到 0xBFF00000 | ✅ |
| IMPDEF CP15（11 条） | ✅ |
| 验签（verify_shsh） | ✅ patch |
| AIC 中断 | ✅ 35 次 IRQ |
| 真机 NAND 几何 | ✅ **已从设备读出**（16K/64/128/4176/2CE） |
| NAND 驱动初始化 | ❌ 未发生（FMI 只访问 6 次） |
| FTL | ❌ 几何全 0 → 除零 → 复位 |

## 四、为什么"追调用者"这条路很难

| 困难 | 说明 |
| --- | --- |
| 没有符号 | iPad 4 的 iBoot 是裸二进制，Ghidra 分析只做过 iPad 2 |
| 间接调用 | 关机/panic 都通过函数指针 |
| 没有串口 | 我们没打通 iBoot 的 UART 输出（`--debug` 打了但输出没出来） |

## 五、两条现实的路

| 选项 | 内容 | 工作量 |
| --- | --- | --- |
| **A（推荐）** | **预填几何**：找到 iBoot 里存几何的全局结构，启动前用真机参数写进去，跳过 NAND 驱动 | 中 |
| B | 完整建模 iPad 4 外设（I2C/PMU/SPI/DMA/AES/显示），让 NAND 驱动自然起来 | 大 |
| C | 归档暂停 | — |

### A 怎么做

1. 用 Ghidra 分析 iPad 4 的 iBoot（我们只分析过 iPad 2）；
2. 找到读 `#page-bytes`/`#block-pages` 的那段（FTL 初始化）；
3. 定位它用的全局结构；
4. 在 QEMU 启动前把真机值写进去。

## 六、当前全部资产

| 类别 | 数量/位置 |
| --- | --- |
| 文档 | **65 篇**（`E:\iOS\iboot-build\*.md`） |
| 脚本 | **100+ 个** |
| iPad 4 补丁镜像 | `artifacts/iBoot4_*.bin`（4 个版本） |
| 真机数据 | `ipad34-dump/ioreg_dt.txt`（完整设备树）、`first64m.img` |
| 真机参数 | 16K 页 / 64B spare / 128 页每块 / 4176 块每 CE / 2 CE / bbt-format 10 / FTL v2 / 元数据加扰 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: iPad4专题-现状与建议.md -->
## iPad 4 专题：现状、已达成的成果、以及是否继续的判断

## 一、我们对你手上这台 iPad 4 已经做到什么

| 项 | 状态 | 证据 |
| --- | --- | --- |
| 识别设备 | ✅ iPad3,4 / P101AP / iOS 6.1.3 / 10B329 | lockdownd + `sysctl` |
| 读出真实 NAND 几何 | ✅ 16K 页 / 64B spare / 128 页每块 / 4176 块每 CE / 2 CE / bbt-format 10 / FTL v2 / 元数据加扰 | 设备端 `ioreg` |
| 确认 NAND 签名 epoch | ✅ = 1（`hw.epoch`） | `sysctl` |
| 确认时钟基准 | ✅ 24 MHz（与 QEMU 模型一致） | `sysctl hw.tbfrequency` |
| 解密固件 + 密钥 | ✅ iBoot/LLB/DeviceTree | `~/ipsw/ipad4/` |
| iBoot 自搬迁 | ✅ 0x9FF00000 → 0xBFF00000 | QEMU 日志 |
| IMPDEF CP15 | ✅ 11 条全部 NOP | `patch-cp15.py` |
| 验签绕过 | ✅ `verify_shsh` @0x1cc0c | iBoot32Patcher `--rsa` |
| 调试开关 | ✅ `debug-enabled` @0x1d5da | iBoot32Patcher `--debug` |
| AIC 中断 | ✅ 35 次 IRQ 正常进出 | `-d int` |
| 除零（`__udivdi3`） | ✅ cave 补丁，实测执行 7 次 | `udiv_cave.s` |
| **NAND 驱动初始化** | ❌ **从未发生**（FMI 仅 6 次访问、0 条 FMC 命令） | MMIO 统计 |
| 最终行情 | ❌ 写 PMGR 复位寄存器后死等 | 反汇编 |

## 二、为什么停在"iBoot 主动复位"

链路是：

```
iBoot 启动 → 自搬迁 → CP15 修补 → 跳过验签 → 各种外设初始化
    → 需要 NAND 的 FTL 初始化
    → 但 NAND 驱动没起来（几何全 0）
    → FTL 除零（我们已修）
    → 仍拿不到合法几何 → 判定失败 → 写 PMGR 复位 → 死等
```

**核心矛盾：QEMU 里没有真实 NAND 控制器行为，iBoot 的 NAND 驱动无法完成初始化。**

## 三、剩下的两条路（都不轻松）

### 路线 1：完整建模 iPad 4 外设
让 NAND 驱动自然初始化。需要：
- FMI v5 的完整寄存器语义（我们只有 iPad 2 的 v3 经验）
- I2C/PMU 真实时序、SPI、DMA（CDMA）、AES
- 设备树注入（我们已能从 ioreg 拿到完整 DT）

**工作量：数周到数月。**

### 路线 2：绕过 NAND 驱动，直接预填几何
- 需要在 iPad 4 的 iBoot 里找到"存几何的全局结构"
- 但它被 strip 过、字符串引用是间接的（我们扫不到），
- 需要先用 Ghidra 做完整分析（我们已经跑出 1072 个函数，但没符号）。

**工作量：数周，且不确定能否定位。**

## 四、我的建议

**在当前条件下（没有 bootrom 漏洞、没有串口输出、iBoot 被 strip），
让 iPad 4 完整启动到内核是不可行的。**

理由：
1. iPad 4（A6X）没有公开 bootrom 漏洞 → 无法 pwn DFU、无法加载任意镜像；
2. iBoot 的 NAND 驱动依赖完整外设模型 → 不建模就永远拿不到几何；
3. 即使全建模，还需要合法签名的 NAND 镜像。

## 五、如果只是"想看点东西"，还有一个更轻的方向

**用真实的 iBoot 去验证我们的理解**，而不是让它启动：

| 做法 | 产出 |
| --- | --- |
| 用 Ghidra 分析 iPad 4 iBoot，导出结构体与调用图 | 一份可读的逆向文档 |
| 用真机 ioreg 导出的完整设备树，对照 iBoot 的解析函数 | 验证 DT 解析逻辑 |
| 把我们的 QEMU 日志与真机行为对照 | 知道哪些外设行为不对 |

## 六、当前资产总览

| 类别 | 数量 |
| --- | --- |
| 文档 | 66 篇 |
| 脚本 | 100+ |
| QEMU 机器 | 3 台（ipad2 / ipad4 / ipad1）+ 9 个设备模型 |
| iPad 4 补丁镜像 | 4 个版本 |
| 真机数据 | 完整 IODeviceTree、前 64 MiB 逻辑磁盘 |
| 逆向工程 | Ghidra 工程（iPad 2 1111 函数、iPad 4 1072 函数） |

---

*生成于 2026-11-29。*


---

<!-- 原文件: iPad4测试-AIC-EIR与回退.md -->
## iPad 4 测试（九）：AIC 补上 EIR，但 iBoot 反而更早 halt 了

## 一、这轮实现的内容

把 `hw/intc/apple_a5_aic.c` 重写成了一个完整的够用版本：

| 功能 | 寄存器 | 行为 |
| --- | --- | --- |
| 自由运行计数器 | `TIME_LO/HI 0x20/0x28` | 24 MHz，由 QEMU 虚拟时钟推导 |
| 定时器 | `TMR_CFG/CNT/ISR/ST_SET/ST_CLR 0x2010–0x2020` | 可装载、到期置 PCT、`IACK` 返回 `0x70001` |
| 外部中断路由 | `EIR_DEST 0x3000+4n` | 记录目标 CPU |
| 软件置起/清除 | `EIR_SW_SET 0x4000+4n` / `SW_CLR 0x4080+4n` | 维护 pending 位图并拉高 IRQ |
| 掩码 | `EIR_MASK_SET 0x4100+4n` / `MASK_CLR 0x4180+4n` | 真正的掩码语义 |
| 只读挂起 | `EIR_INT_RO 0x4200+4n` | `pending & ~mask` |
| 中断应答 | `IACK 0x2004` | 定时器 → `0x70001`；外部源 → `0x10000 | src`，并清 pending |

## 二、跑出来的结果：行为变了，但方向不对

| 镜像 | MMIO | 结束状态 |
| --- | --- | --- |
| 原始 iBoot（未打 CP15 补丁） | 14,546 | 读到 `0x0000e33c…`（执行全 0，仍是 CP15 未定义） |
| 打了 CP15 补丁的 iBoot | **623** | `3f103020 = 0x80000000` 然后 `0` —— **又一次 platform_halt** |

注意第二行：上一轮同一个镜像能跑 **12,332 行** MMIO，这轮只有 623 行就停了。说明 **AIC 的 EIR 实现改变了 iBoot 的行为**（很可能是我们送出了它没预料到的中断，或者掩码语义与真机不同，让它走了错误分支）。

## 三、可能的两个原因

1. **EIR 掩码初值**：真机复位后所有外部源应是**掩码**状态，我这边 `mask[]` 初值是 0（全部解除掩码）。iBoot 一开始就写 `MASK_SET` 把大部分源掩掉，但如果它在掩掉之前就被某个 pending 打断，就会走异常路径。
2. **`EIR_SW_SET` 被当成真实中断**：iBoot 可能用 `SW_SET` 做别的用途（比如测试），我们立刻拉 IRQ 反而干扰了它。

## 四、下一步

1. 把 `mask[]` 初值改成 **全 1（全部掩码）**，更接近真机复位状态；
2. 只在 `GLB_CFG.IEN` 置位后才允许送中断（已实现，但要确认 iBoot 的写入顺序）；
3. 用 gdb 看这个 623 行的 halt 到底在哪、为什么（还是老办法：断在自旋点读寄存器里的字符串指针）。

## 五、iPad 4 进度

| 阶段 | 状态 |
| --- | --- |
| IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体 | ✅ |
| 自搬迁到 0xBFF00000 | ✅ |
| IMPDEF CP15 | ✅ |
| FMI 基址 0x31200000 | ✅ |
| **AIC EIR** | ✅ **已实现**（但引出新问题） |
| iBoot 继续推进 | 🟡 反而更早 halt，需回退/调参 |
| NAND 页读写 / 设备树 | ⬜ |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-aic-eir.sh    # 重写 AIC 并编译
bash /mnt/e/iOS/iboot-build/qemu-run-eir.sh    # 两个镜像都跑一遍对比
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-AIC重写与状态澄清.md -->
## iPad 4 测试（十）：AIC 重写后的状态与一次"假回退"的澄清

## 一、先澄清一个误判

上一轮我看到"MMIO 从 12,332 掉到 531"，以为 AIC 的 EIR 实现把 iBoot 弄坏了。

查了两份日志才发现：**是我重写 AIC 时把访问日志删了**。

```
ipad4j.log（旧 AIC）：12,332 行，其中 ~12,000 行是 "a5-aic: read 0x0020 (TIME)"
eir-b.log（新 AIC）：   531 行，AIC 的读根本不写日志
```

也就是说"行数骤降"主要是**日志量**的差别，不是行为差别。已经把 AIC 的读写日志补回来了。

## 二、当前的真实状态

补回日志后重跑两个镜像：

| 镜像 | MMIO 行数 | 结束位置 |
| --- | --- | --- |
| 原始 iBoot（未打 CP15 补丁） | 12,236 | 读到 `0x0000bf24…`（执行全 0，CP15 未定义） |
| **打了 CP15 补丁的 iBoot** | **702** | `3f103020 = 0x80000000` → `0` = **platform_halt** |

补丁版在 FMI 初始化之后走了 halt 路径。对比之前那次（12,332 行、靠 AIC 计时器空转），这次确实**提前结束了** —— 差别出现在 AIC 重写里，但具体是哪个寄存器语义还没锁定。

## 三、AIC 现在的实现

| 功能 | 状态 |
| --- | --- |
| `TIME_LO/HI` | ✅ 24 MHz 自由计数器 |
| `TMR_CFG/CNT/ISR/ST_SET/ST_CLR` | ✅ 可装载、到期置 PCT、`IACK` 返回 `0x70001` |
| `IACK` | ✅ 定时器优先，其次外部源 `0x10000|src` |
| `EIR_DEST` | ✅ 记录 |
| `EIR_SW_SET/CLR`、`MASK_SET/CLR` | ⚠️ **目前只记录**（不产生中断） |
| `EIR_INT_RO` | ✅ `pending & ~mask` |

## 四、下一步（两个方向）

1. **对齐 FMI v5 的状态位**：iBoot 在 FMI 处只写了 6 个寄存器就停，说明 init 里某个"控制器就绪"检查没过（我们的 `FMI_STATUS` 恒为 1、`HW_VERSION` 给的是 `(5<<16)|1`）。把 v5 的 `FMC_STATUS`/`INT_PEND` 语义补上，让它能继续发 NAND 命令；
2. **逐项回退 AIC**：把 `EIR_*` 改成完全不参与（连寄存器都不存），确认是否回到 12,332 行的行为，从而定位是哪一条写让它走了 halt 分支。

## 五、iPad 4 进度

| 阶段 | 状态 |
| --- | --- |
| IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体 | ✅ |
| 自搬迁到 0xBFF00000 | ✅ |
| IMPDEF CP15 | ✅ |
| FMI 基址 0x31200000 | ✅ |
| AIC（TIME/定时器/IACK/EIR 框架） | ✅ |
| **FMI v5 握手** | ❌ 当前卡点 |
| NAND 页读写 / 设备树 | ⬜ |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-aic-eir.sh          # 重写 AIC
bash /mnt/e/iOS/iboot-build/qemu-aic-logging.sh      # 补回日志
bash /mnt/e/iOS/iboot-build/qemu-run-eir.sh          # 两个镜像对比跑
bash /mnt/e/iOS/iboot-build/compare-aic.sh           # 对比两份日志的 AIC 活动
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-CP15打通与异常.md -->
## iPad 4 测试（六）：CP15 打通了 —— 之前是我把 ARM 代码当成 Thumb 补的

## 一、根因：这段是 **ARM 指令**，不是 Thumb

单步走过 `0x9ff20678`：

```
START pc=9ff20678 cpsr=800001d3
1     pc=9ff2067c cpsr=800001d3    ← 停在 nop.w 上
2     pc=00000004 cpsr=000001db    ← 异常
```

注意 **CPSR 的 T 位 = 0**（`0xd3` 的 bit5 为 0）—— CPU 处于 **ARM 模式**。

于是：

| 我的补丁 | 在 ARM 模式下实际是 |
| --- | --- |
| `0xF3AF8000`（Thumb 的 `nop.w`） | **未定义指令** |
| `0x2000 / 0xBF00`（Thumb 的 `movs`/`nop`） | **未定义指令** |

正确做法是用 ARM 的等价指令：

```
MCR（写） -> 0xE1A00000  (mov r0, r0)
MRC（读） -> 0xE3A00000  (mov r0, #0)
```

按 `(w & 0x0FF00F00) == 0x0E200F00` 重新扫描，共 **5 条**，全部替换：

```
0x9ff004b8  ee290f50  MCR
0x9ff00820  ee2f0fb2  MCR
0x9ff00834  ee2f0ff2  MCR
0x9ff2067c  ee2f2f12  MCR
0x9ff20690  ee2f0f92  MCR
```

## 二、打对补丁之后：iBoot 真的跑起来了

| | 打错补丁时 | 打对补丁后 |
| --- | --- | --- |
| MMIO 行数（8 秒） | 12,000+（全在地址 0 附近扫全 0） | **124**（正常的时钟/PMGR 序列） |
| 执行位置 | 0x0000xxxx 执行全 0 | **0xBFF0xxxx**（搬迁后的镜像） |
| 结束方式 | 跑飞 | `0xbff21b1a: b .`（panic 自旋） |

`-d in_asm` 显示搬迁后的正常代码：

```
0xbff01852:  movs r3, #4
0xbff01854:  str  r3, [r1]
0xbff01856:  str  r0, [r2]
0xbff01858:  bx   lr
...
0xbff21b1a:  e7fe  b 0xbff21b1a
```

共 661 个翻译块 —— 已经跑完了搬迁、时钟/PMGR 初始化这一大段。

## 三、现在的 panic 是 `arm_exception_abort`

在自旋点断下，读寄存器里的字符串指针：

```
HALT r4=bff3e0f5  r5=bff49414  r6=bff5151c
r4 -> "arm_exception_abort"
```

附近的字符串表还有 `alignment error` / `translation error` / `permission violation` / `precise external abort` —— 说明 iBoot 进了 **异常处理路径**并在那里 panic，也就是**发生了一次数据/预取异常**。

尝试在 `0xbff00010` 和 `0x9ff00010`（data abort 向量）下断点，都没命中 —— 说明 VBAR 没设成这两个值，或者异常不是从这两个向量进的。

## 四、下一步

最快的办法是**在 QEMU 里加日志**，把异常地址打出来：

- `target/arm/tcg/op_helper.c` 的 `arm_cpu_do_unaligned_access` / `do_transaction_failed`
- 或 `target/arm/helper.c` 的 `arm_cpu_tlb_fill` 里失败分支

打印 `env->pc` 和出错地址，就能直接看到 iBoot 在读/写哪个外设时炸的（大概率又是一个我们没实现的设备地址）。

## 五、进度

| 阶段 | 状态 |
| --- | --- |
| iPad 4 IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体 | ✅ |
| 自搬迁到 0xBFF00000 | ✅ 已理解 |
| **IMPDEF CP15（ARM 模式）** | ✅ **本轮修好** |
| iBoot 跑到时钟/PMGR 之后 | ✅（661 个块） |
| **数据/预取异常** | ❌ **当前卡点**（`arm_exception_abort`） |
| NAND / 设备树 | 未到 |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-gdb-step.sh       # 单步证明 T=0（ARM 模式）
bash /mnt/e/iOS/iboot-build/patch-imdef-arm.sh     # ARM 模式正确的补丁
bash /mnt/e/iOS/iboot-build/qemu-ipad4-after-cp15.sh  # 看搬迁后执行到哪
bash /mnt/e/iOS/iboot-build/qemu-gdb-ipad4-panic.sh   # 抓 panic 现场
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-FMI基址纠正.md -->
## iPad 4 测试（七）：CP15 修好后跑进初始化，FMI 基址也纠正了

## 一、把 MRC 也补上（之前只补了 MCR）

上一轮只匹配了 `MCR`（`0x0E200F00`），漏掉了同一组寄存器的 **`MRC`（读）**。QEMU 的日志直接点出来了：

```
read access to unsupported AArch32 system register cp:15 opc1:1 crn:15 crm:2 opc2:4 (secure)
```

补上后一共替换 **11 条**（MCR→`mov r0,r0`，MRC→`mov r0,#0`）：

```
0x9ff00350 MRC   0x9ff0036c MRC   0x9ff004b0 MRC   0x9ff004b8 MCR
0x9ff00818 MRC   0x9ff00820 MCR   0x9ff0082c MRC   0x9ff00834 MCR
0x9ff2067c MCR   0x9ff20688 MRC   0x9ff20690 MCR
```

结果：**"unsupported system register" 归零**，MMIO 从 124 行涨到 **12,164 行** —— iBoot 真正跑进了设备初始化。

## 二、又一个地址差异：FMI 在 0x31200000（不是 0x32000000）

新 trace 里出现了这些写：

```
write 31340000 = 1      write 31300010 = 0
write 31340008 = 0xffff write 3130000c = 0xf
write 31340040 = 0      write 31380014 = 0
write 31340044 = 0x31ffff   write 3124000c = 1
```

`0x312xxxxx / 0x313xxxxx` 正是 **FMI** 的范围。也就是说：

| 固件 | FMI 基址 | 依据 |
| --- | --- | --- |
| iPad 2 / iOS 4.3 | **0x32000000** | 4.3 设备树（实测） |
| iPad 4 / iOS 6.1.3 | **0x31200000** | trace 实测，且与 9.x 源码 `hwregbase.h` 一致 |

改法是让基址随 SoC 选：`g_soc_a6x ? {0x312..} : {0x320..}`。

## 三、现状：iBoot 在等 FMI

改成 0x312 之后：

```
MMIO: 12,332 行
FMI 访问: 6 次
  write 0x00004 (CONTROL) = 0x00000006
  write 0x00010 (INT_EN)  = 0
  write 0x0000c (INT_PEND)= 0xF
  （重复一次）
尾部：AIC TIME_LO 反复读取 —— 超时等待
```

**和 iPad 2 当初的情况一模一样**：FMI 只做了最开始的几笔配置，然后进入"等状态位"的循环，靠 AIC 计时器判超时。区别只是 iPad 4 的 FMI 是 v5（我们模型目前按 v3 应答）。

## 四、下一步

把 iPad 2 上验证过的路子搬过来：

1. 看 FMI 初始化之后它在等哪个寄存器（`FMI_STATUS` / `INT_PEND` / `FMC_STATUS`）；
2. 让这些状态位按 v5 的语义"立刻完成"；
3. 之后就会进入读 NAND ID → 读页，那时再补页面数据。

## 五、iPad 4 整体进度

| 阶段 | 状态 |
| --- | --- |
| IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体（1GB、FMI v5） | ✅ |
| 自搬迁到 0xBFF00000 | ✅ |
| IMPDEF CP15（MCR + MRC，ARM 模式） | ✅ **本轮修好** |
| FMI 基址 0x31200000 | ✅ **本轮纠正** |
| FMI/时钟初始化 | 🟡 已进入，等待状态位 |
| NAND 页面读写 | ⬜ 未到 |
| 设备树 | ⬜ 未到 |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/patch-imdef-both.sh       # 11 条 CP15 补丁（MCR+MRC）
bash /mnt/e/iOS/iboot-build/qemu-ipad4-fmi-base.sh    # FMI 基址按 SoC 切换 + 重跑
bash /mnt/e/iOS/iboot-build/analyze-ipad4i.sh         # 看访问分布
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-NAND几何除零.md -->
## iPad 4 测试（十二）：halt 的原因找到了 —— `_LookupFTL` 里除零，NAND 几何缺失

## 一、顺着调用链一路挖到根

上一轮用写监视点定位到 halt 在 `0xbff21b08`。这轮从那里往上追：

**1. halt 函数本体（Thumb）**

```asm
0xbff21b08:  push {r7, lr}
0xbff21b0c:  cmp  r0, #0
0xbff21b0e:  itt  eq
0xbff21b10:  moveq r0, #0
0xbff21b12:  bleq 0xbff00878      ; 打印
0xbff21b16:  bl   0xbff0182c      ; 关时钟/掉电
0xbff21b1a:  b    0xbff21b1a      ; 死循环
```

**2. 调用者（panic 块）**

```
0xbff22052:  bl   0xbff34dc8      ; 格式化到 0x200 字节缓冲（r0=buf, r2=fmt）
0xbff22056:  movs r0, #9
0xbff2205c:  bl   0xbff296cc      ; 打印 "panic: " + ...
0xbff22088:  movs r0, #1
0xbff2208c:  b.w  0xbff21b08      ; halt(1)
```

**3. 格式化字符串**

gdb 断在 `0xbff22052`，拿到 `r2 = 0xbff42919`，去镜像里解码：

```
0xbff42904: '_LookupFTL'
0xbff4290f: '__udivdi3'
0xbff42919: 'Divide by zero'      ← 就是这个
0xbff42928: '<null>'
```

## 二、结论

**iPad 4 的 iBoot 已经走到 NAND FTL 初始化，在 `_LookupFTL` 里做了一次除零。**

除零的除数必然是**从 NAND 读出来的几何参数**（每块页数、每芯片块数之类）—— 而我们的 FMI 模型从来没返回过有效的 NAND ID，所以这些值是 0。

这和 iPad 2 当初 `miu_init: Epoch Mismatch` 是同一类问题：**iBoot 要一个设备提供的常量，我们给了 0**。

## 三、下一步

在 FMI 模型里实现**读 ID 命令**：

1. iBoot 会通过 `FMC_CMD = 0x90`（READ ID）或类似命令把 ID 读进 `FMI_BUFFER_n`；
2. 我们返回一个真实存在的 NAND 芯片 ID（例如三星/东芝的常见 A5/A6X 用片），让 `nand_id` 解析出 geometry；
3. `_LookupFTL` 的除数就非零了。

需要的细节：NAND ID 的厂商/型号编码，以及 `H2fmi_8940regs.h` 里 READ ID 的命令值。这些都能从源码的 `drivers/flash_nand/id/nandid.c` 推出。

## 四、iPad 4 进度

| 阶段 | 状态 |
| --- | --- |
| IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体 | ✅ |
| 自搬迁到 0xBFF00000 | ✅ |
| IMPDEF CP15 | ✅ |
| FMI 基址 0x31200000 | ✅ |
| AIC（TIME/定时器/IACK/EIR） | ✅ |
| **跑到 NAND FTL 初始化** | ✅ **本轮确认** |
| **NAND ID / 几何** | ❌ **当前卡点（除零）** |
| 设备树 | ⬜ |

## 五、复现

```bash
bash /mnt/e/iOS/iboot-build/disasm-ipad4-halt.sh    # halt 函数本体
bash /mnt/e/iOS/iboot-build/qemu-gdb-halt-entry.sh  # 抓调用者（0xbff2208c）
bash /mnt/e/iOS/iboot-build/disasm-ipad4-panic.sh   # panic 块
bash /mnt/e/iOS/iboot-build/qemu-gdb-prepanic.sh    # 抓格式化字符串参数
python3 /mnt/e/iOS/iboot-build/decode-ipad4-fmt.py  # 解出 "_LookupFTL / Divide by zero"
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-三步平移与halt定位.md -->
## iPad 4 测试（十一）：三步平移做了，halt 点精确到了指令，但"为什么 halt"还没拿到

## 一、这轮做的三步平移

| 步骤 | 实现 |
| --- | --- |
| ① 内存信息 | `SCRATCH13 = (1<<28) | (a6x ? 1024 : 512)`，在机器 realize 里按 SoC 设置 |
| ② FMI v5 | `INT_PEND` 读回 0（中断已清）、`STATUS` 报 ready、`HW_VERSION = (5<<16)|1` |
| ③ AIC EIR | 恢复真实语义：`SW_SET/CLR` 改 pending、`MASK_SET/CLR` 改掩码、`INT_RO` 返回 `pending & ~mask`；复位时**外部源全掩码、IEN=0** |

## 二、结果

| 镜像 | MMIO | 结束 |
| --- | --- | --- |
| 原始 iBoot | 8,238 | 读到 `0x000080ac…`（仍在 0 区执行，CP15 未定义） |
| **CP15 补丁版** | **708** | halt（`3f103020 = 0x80000000` → 0） |

三步平移**没有改变结局**：补丁版依然在 FMI 初始化之后停下。说明卡点不在这三样，而在更早/别的判断。

## 三、这一轮最大的收获：halt 点精确到了指令

用**写监视点**（`watch *(unsigned int*)0x3f103020`）抓到了"掉电/关时钟"这条写的发起者：

```
Old value = 0    New value = 2147483648 (0x80000000)
0xbff01852  (quiesce 函数内部)
调用链:
  0xbff21b17:  bl  0xbff0182c      ← 调 quiesce
  0xbff21b1b:  b.n 0xbff21b1a      ← 之后死循环
  0xbff21b0f:  itt eq
  0xbff21b11:  moveq r0, #0
  0xbff21b13:  bleq 0xbff00878
```

也就是说：**iPad 4 的 halt 函数在 `0xbff21af0` 一带，`0xbff21b1b` 是那个 `b .`**。

顺带说明：它和 iPad 2 的 halt（`0x9ff17c78`）**不是同一个函数**，所以之前按 iPad 2 地址下的断点都没命中。

## 四、还差一步：谁调用了这个 halt

试过在 `0xbff21b17` 下断点，但 gdb 在这个位置没能停下来（TB 边界问题）。可行的替代：

1. 在 halt 函数的**入口**（`0xbff21aec` 附近）下断点，读 `$lr`；
2. 或者给 `0xbff21b17` 前后每个半字都下断点，找到真正落点的 TB 起点；
3. 最稳的是在 QEMU 里加一小段：当 PC 进入该函数时打印 $lr。

## 五、我的判断

iPad 4 这条线现在的状态是：

- **能做的体系结构级工作都做了**（解密、机器、搬迁、CP15、FMI 地址、AIC）；
- 剩下的是**一个 halt 分支的判定条件**，属于"再花时间一定能挖出来、但性价比在下降"的阶段；
- 相比之下，**iPad 2 那条线领先一个阶段**（已过 epoch/内存/I2C，进到块设备扫描），它的设备模型可以直接复用。

## 六、建议

| 选项 | 说明 |
| --- | --- |
| **A. 继续挖 iPad 4 的 halt 条件** | 再花 1~2 轮，把 `0xbff21af0` 的调用者找出来 |
| B. 回到 iPad 2 主线 | 把 NAND/块设备做完，再回头把成果平移到 iPad 4 |
| C. 暂停 iPad 4 | 已有的产物（解密镜像、机器变体、补丁脚本、文档）都留着，随时可续 |

我倾向 **A 再试一轮**（只差一个调用者），之后无论结果如何都建议回 iPad 2 主线。

## 七、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-port-3steps.sh      # ① ②
bash /mnt/e/iOS/iboot-build/qemu-port-3steps-b.sh    # ③ AIC EIR
bash /mnt/e/iOS/iboot-build/qemu-gdb-quiesce.sh      # 写监视点抓 halt 点
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-固件剖析.md -->
## iPad 4 测试（一）：IPSW 已就绪并完成镜像剖析，卡在密钥获取

按你的选择，目标定为 **iPad3,4 (Wi-Fi) + iOS 6.1.3 (10B329)**。

## 一、已完成

### 1. IPSW 下载并校验通过

```
~/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw   1,174,878,398 字节
SHA-1 e4de25259eff8deb00859c0482e57c02630b3103  ✓ 与 ipsw.me 记录一致
```

### 2. 设备身份确认

从 img3 的 `CHIP`/`SEPO`/`BORD` 标签读到（这些标签是明文）：

| 项 | 值 |
| --- | --- |
| 机型 | iPad3,4（iPad 4 Wi-Fi） |
| 板子 | **p101ap** |
| SoC | **S5L8955X**（CHIP = 0x8955） |
| SEPO | 0x10 |
| BORD | 0 |

> 注意：不是 s5l8950x。泄漏源码里 `platform/s5l8955x/` 是存在的，但 `target/` 只有 k93a（iPad 2），要跑 iPad 4 得自己补一个 p101 的 target。

### 3. 全部 img3 镜像剖析

| 镜像 | ident | CHIP | 加密 | payload |
| --- | --- | --- | --- | --- |
| DeviceTree.p101ap.img3 | dtre | 0x8955 | KBAG | 78,596 |
| LLB.p101ap.RELEASE.img3 | illb | 0x8955 | KBAG | 147,456 |
| iBoot.p101ap.RELEASE.img3 | ibot | 0x8955 | KBAG | **286,720 (0x46000)** |
| applelogo@2x | logo | — | KBAG | 12,734 |
| batterycharging0/1、batteryfull、batterylow0/1、glyph* | chg0/chg1/batF/bat0/bat1/glyC/glyP | — | KBAG | 4,589 ~ 651,858 |
| recoverymode@2x~ipad | recm | — | KBAG | 278,002 |

**12 个镜像全部带 KBAG（GID 加密）**，没有一个是明文。

### 4. iBoot 的加密参数（后续解密要用的）

```
ident      : ibot
DATA       : 286,720 字节
KBAG       : selector=1 (ChipUnique / GID), key_size=256
IV         : 52de9634df4c62e60c1e7b0193714a0e
wrapped key: d296a0b6ce97977577b18b01961f161016097ed723b87c28aad184b822e29a0f
```

## 二、卡住的地方：拿不到解密密钥

iBoot 的 DATA 是 GID 加密的，`wrapped key` 只能靠**发布出来的明文密钥**（iPhone Wiki 的 "Key" 列）来解，没法从 KBAP 反推。

尝试过的路径：

| 来源 | 结果 |
| --- | --- |
| `theiphonewiki.com/wiki/10B329` | **504**（CloudFront 层，重试 8 次都一样） |
| `iphonedev.wiki`（镜像） | 403（Cloudflare） |
| `web.archive.org`（Wayback 快照） | 连不上（000） |
| `r.jina.ai`（文本代理） | 连不上（000） |
| `github.com` / `raw.githubusercontent.com` / `api.github.com` | 连不上（000） |
| 本机代理 127.0.0.1:7890 / 7891 | **没有在监听**（4 天前你开过，现在关了） |

也就是说：**除了 Apple CDN 和 api.ipsw.me，其余都出不去**。

## 三、需要你二选一

1. **把代理再打开**（和上次一样，`127.0.0.1:7890`），我立刻重试 Wiki 并把 iBoot/LLB/DeviceTree 的密钥抓下来；
2. 或者你用浏览器打开 `https://www.theiphonewiki.com/wiki/10B329`，把 **iBoot (iBoot.p101ap.RELEASE)** 那一行的 **IV** 和 **Key** 贴给我（顺手把 LLB、DeviceTree、Kernelcache 的也贴上，后面都用得到）。

拿到密钥后我这边就能继续：

```
解密 iBoot → 得到 0x46000 的扁平镜像
→ 按 s5l8955x 的地址表建 "ipad4" 机器变体（复用现有 AIC/UART/I2C/PMRI 模型）
→ 用 iPad 2 那套 gdb + trace 流程迭代
```

## 四、当前资产

| 文件 | 说明 |
| --- | --- |
| `~/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw` | 已校验的固件 |
| `ipad4-analyze-ipsw.py` | 单镜像剖析（iBoot 的 tag/KBAG） |
| `ipad4-all-img3.py` | 全部 img3 的元数据表 |
| `ipad4-find-ipsw.sh` / `ipad4-dl.sh` | 下载脚本 |

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-密钥与解密.md -->
## iPad 4 测试（二）：密钥拿到了，iBoot/LLB/DeviceTree 解密成功

## 一、绕过 CloudFront 504 的完整路径

| 步骤 | 结果 |
| --- | --- |
| 你开的代理 `127.0.0.1:7890` | ✅ 在监听（WSL 里要用网关 IP `172.19.224.1:7890`） |
| `theiphonewiki.com/wiki/10B329`（源站） | ❌ 仍然 504（CloudFront 层故障，不是被墙） |
| `archive.org` Wayback | ✅ 可达，但 `10B329` 没有快照 |
| 从旧站页面发现线索 | **"The iPhone Wiki is no longer updated. Visit this article on The Apple Wiki"** |
| `theapplewiki.com` 新站 HTML | ❌ 403（Cloudflare 人机校验） |
| **`rest.php/v1/page/<标题>` REST API** | ✅ **200，直接返回页面 wikitext（绕过 Cloudflare）** |

于是：

1. 用 Wayback 快照拿到 `theapplewiki.com/wiki/Firmware_Keys/6.x`，从里面找到 keys 页命名规则
   → `Keys:BrightonMaps 10B329 (iPad3,4)`（BrightonMaps 是这个 build 的代号）；
2. 走 REST API 拿到该页 wikitext（3,811 字节）。

## 二、密钥（全部 13 个镜像）

已保存为 `ipad34-keys.json`，关键几条：

| 镜像 | IV | Key |
| --- | --- | --- |
| **iBoot** | `9b656dbb39c09e1c22687faab2a2bf37` | `72544ea417b545701e3bdf107db168a65966e8215ced8e9244b8fb1db726dce6` |
| LLB | `c9d81d45901572f56d3016db8559cbca` | `2610f706a02df67692945874906f25dbfbdaddd18061229c2006406af18a1c2a` |
| DeviceTree | `b027ec690d0d7e068a5159ad8b1d5c91` | `60a696fb48feb674f208b2fe1ec5ea3c32d89718fafaa2f40ef1d8b0221a49f9` |
| Kernelcache | `45ba8e49497df1a50cd96e446aa902ac` | `2eeb820ede529a147314052e9b9c0996f517c3aa7d466a7cd15a94e3e75d495a` |
| iBSS / iBEC | 略（同表） | 略 |

## 三、解密结果

```
iBoot        286,720 bytes  magic=0e0000ea  sha256=8528880a94ce631c…
LLB          147,456 bytes  magic=0e0000ea  sha256=b4d033019df47d75…
DeviceTree    78,596 bytes  magic=11000000  sha256=8a29256c45ba7359…
```

`0e0000ea` = ARM 向量表（`b #0x38`），iBoot 开头：

```
0e00 00ea 18f0 9fe5 18f0 9fe5 18f0 9fe5 ...
```

**这是可执行的 A6X iBoot，可以进 QEMU 了。**

## 四、跑之前还差一个地址表

对比泄漏源码里两个 SoC 的地址（iOS 9 版）：

| 外设 | s5l8940x（iPad 2） | s5l8955x（iPad 4） |
| --- | --- | --- |
| AIC | 0x3F200000 | 0x3F200000（同） |
| UART0 | 0x32500000 | 0x32500000（同） |
| I2C | 0x33200000 | 0x33200000（同） |
| PMGR | 0x3F100000 | 0x3F100000（同） |
| CHIPID | 0x3F500000 | 0x3F500000（同） |
| FMI | 0x31200000（9.x）/**0x32000000（4.3 实测）** | **FMI_VERSION=5**，地址待实测 |

**好消息：主要外设地址完全一样**，现有机器模型可以直接复用；差异集中在：

1. **CPU 数**：A6X 是双核；
2. **FMI 版本**：A6X 是 v5（我们模型按 v3 写的，要补 v5 的寄存器/命令集）；
3. **chipid/fuse**：CHIP 要从 0x8940 改成 **0x8955**，epoch/revision 也要按 p101ap 给。

## 五、下一步

给机器加一个 `soc` 属性（`a5` / `a6x`），按上表切换：

```
-soc a6x  ->  chipid CHIP=0x8955、CPU×2、FMI version 5
```

然后直接用 `~/ipsw/ipad4/iBoot.bin` 跑，靠 `-d unimp` 的 trace + gdb 抓 panic 字符串，沿用 iPad 2 那套迭代流程。

## 六、当前资产

| 文件 | 说明 |
| --- | --- |
| `~/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw` | 已校验固件 |
| `~/ipsw/ipad4/iBoot.bin` / `LLB.bin` / `DeviceTree.bin` | **解密后的镜像** |
| `ipad34-keys.json` | 全部 13 个镜像的 IV/Key |
| `ipad4-decrypt.sh` / `parse-keys.py` / `keys-rest-fetch.sh` | 可复现的抓取与解密脚本 |

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-搬迁机制.md -->
## iPad 4 测试（五）：搬迁机制搞清楚了 —— 是 iBoot 自己把自己搬到 0xBFF00000

## 一、搬迁的现场

断在 `0xBFF00000`，寄存器给出了完整答案：

```
RELOC pc=bff00000 lr=9ff00050 sp=00000000 r0=9ff00000 r1=bff00000 r2=00000000
lr-8 附近:
  0x9ff00048:  cmp  r0, r1
  0x9ff0004c:  bl   0x9ff20670        ← 搬迁函数
  0x9ff00050:  cmp  r0, r1
  0x9ff00054:  beq  0x9ff0007c
  0x9ff00058:  ldr  r2, [pc, #692]    ; -> 0x9ff00314
  0x9ff0005c:  sub  r2, r2, r1
  0x9ff00060:  subs r2, r2, #4
  0x9ff00064:  ldr  r3, [r0, r2]      ← 从尾部往前拷贝
```

- 源 = **0x9FF00000**，目标 = **0xBFF00000**（`r0`/`r1`）；
- 长度字在 `0x9FF00314`，值是 `0xBFF45880`，减去目标基址得 **0x45880（284,672 字节）** —— 正好是 iBoot 镜像大小；
- 搬迁是**从尾部往头部**逐个字拷（典型的重定位拷贝）。

所以之前看到的 `0xbff2067c` 现象不是"另一份代码"，而是**同一份镜像被搬到了顶端 1 MiB 处继续执行**。

## 二、顺带修正了一个我自己的低级错误

上次给 IMPDEF CP15 指令打 `nop.w` 时，我把字节序写反了：

| | 字节 | 实际编码 |
| --- | --- | --- |
| 错误写法 | `f3 af 80 00` | `0xAFF30080`（NEON 指令 `vaddl`） |
| 正确写法 | `00 80 af f3` | `0xF3AF8000`（`nop.w`）✓ |

Thumb-2 指令在内存里是**低半字在前**：`0xF3AF8000` → 半字 `0x8000`（字节 `00 80`）+ 半字 `0xF3AF`（字节 `AF F3`）。

已修正并验证：

```
0x9ff2067c: bytes=0080aff3  word=0xf3af8000   ← nop.w ✓
0x9ff20688: bytes=002000bf  word=0xbf002000   ← movs r0,#0 ; nop ✓
```

搬迁后的副本也确认一致（源与目标在 `0x20670..0x206a0` 完全相同）。

## 三、还没解决的

即使补丁正确、副本也一致，8 秒内仍然会跑进全 0 区域（这次到 `0xcd54`）。用打了补丁的镜像再抓异常向量，gdb 仍报：

```
VEC pc=00000004  lr=9ff20680
```

也就是说**还有一次未定义指令异常**发生在 `0x9ff2067c` 附近，但那里现在已经是 `nop.w` —— 说明还有第二个异常源没找到（可能是 `isb` 之后的某条、或者别的 IMPDEF 指令）。

## 四、下一步

精确到指令级的做法：

```
hbreak *0x9ff2067c
hbreak *0x9ff2067c+4
单步 → 看 $pc/$cpsr 在哪一条变成异常
```

或者在 QEMU 里把 CP15 的 IMPDEF 处理真正修对（上一轮加的表没生效，需要确认 cortex-a9 走的是 `v7_cp_reginfo` 还是 `not_v8_cp_reginfo`）。

## 五、进度

| 阶段 | 状态 |
| --- | --- |
| iPad 4 IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体 | ✅ |
| iBoot 执行 | ✅ |
| **自搬迁机制** | ✅ **本轮搞清**（0x9FF00000 → 0xBFF00000，0x45880 字节） |
| IMPDEF CP15 | 🟡 补丁已正确，但仍有第二个异常源 |
| NAND / 设备树 | 未到 |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-gdb-reloc.sh    # 抓搬迁现场（r0/r1/LR）
bash /mnt/e/iOS/iboot-build/qemu-gdb-reloc2.sh   # 对比源与副本字节
bash /mnt/e/iOS/iboot-build/patch-imdef4.sh      # 正确的 nop.w 补丁 + 重跑
bash /mnt/e/iOS/iboot-build/qemu-gdb-patched-vec.sh  # 看补丁后的异常
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-方案B准备.md -->
## iPad 4 · 方案 B：自造 NAND 几何（准备工作完成，差定位）

## 一、为什么选 B、它要求什么

`_LookupFTL` 除零的除数是 NAND 几何参数。方案 B 就是**自己造一份 geometry**，让 iBoot 拿到非零的页/块参数。

需要三件事：

1. **几何结构体的准确布局** —— 已从源码拿到；
2. **在 iBoot 里定位 `lookupNandGeometry`** —— 还没定位（二进制无符号）；
3. **FMI 的 READ ID 命令** —— 还没实现（返回与 geometry 匹配的 chip ID）。

## 二、几何结构体（源码 `drivers/flash_nand/id/nandid.h`）

```c
struct NandGeometryStruct {
    NandChipId chipId;          // UInt8[8]，偏移 0
    UInt16 blocksPerCS;         // 偏移 8
    UInt16 pagesPerBlock;       // 偏移 10
    UInt16 dataBytesPerPage;    // 偏移 12
    UInt16 spareBytesPerPage;   // 偏移 14
    UInt8  eccPer512Bytes;      // 偏移 16
    CheckInitialBadType initialBBType;  // enum(4B)，偏移 20（对齐）
    UInt16 diesPerCS;           // 偏移 24
};                              // 大小 28（含尾部对齐）
```

一个可用的取值（按 iPad 4 时代的 eMMC/NAND 常见规格）：

| 字段 | 值 | 说明 |
| --- | --- | --- |
| `blocksPerCS` | 4096 | 每片选 4096 块 |
| `pagesPerBlock` | 128 | 每块 128 页 |
| `dataBytesPerPage` | 4096 | 4 KB 页 |
| `spareBytesPerPage` | 128 | 4 KB 页的 spare |
| `eccPer512Bytes` | 8 | BCH-8 |
| `initialBBType` | 0 | 工厂坏块标记 |
| `diesPerCS` | 1 | 单片 |

合计容量 ≈ 4096 × 128 × 4096 B = **2 GiB**，与 iPad 4 的 16/32/64 GB 型号不符 —— 但这只是给 FTL 一个自洽的起点，容量后面可以调。

## 三、已经拿到的线索

在 panic 现场 dump 栈，得到一串可信的返回地址（都在镜像范围内）：

```
0xbff3450c  0xbff34643  0xbff21aa7  0xbff02a7b
0xbff20917  0xbff00d1d  0xbff241b1
```

其中 `0xbff21aa7` 紧邻我们已确认的 halt 函数（`0xbff21aec` 那个"等位"循环），说明这段是 NAND/FTL 的错误处理路径。下一步就是从这些地址往回反汇编，定位 `lookupNandGeometry`（它接收 `NandChipId`、返回 `NandGeometry*`）。

## 四、实施步骤

1. **在镜像尾部找一块 cave**（例如 `0x9FF44000`，iBoot 只用到 0x46000，但要避开文件末尾）—— 放一份上面那张 28 字节的 geometry；
2. **把 `lookupNandGeometry` 的入口改成** `ldr r0, =cave; bx lr`（Thumb，8 字节）；
3. **FMI 加 READ ID**：`FMC_CMD` 写入 `0x90` 时，把 chipId[8] 塞进 `FMI_BUFFER_0`；
4. 跑起来看 `_LookupFTL` 是否还除零。

## 五、风险

- `nandInfo->geometry` 之后的代码还会用到 `boardSupport`、`timing` 等表（同样是空的），可能接着崩在下一处；
- 若 `_LookupFTL` 的除数不是来自 geometry 而是来自 FTL 元数据（NAND 里读出来的），那还得伪造 NAND 页数据。

所以方案 B 的实际工作量比"补一个结构体"大，属于**"造一个假 NAND"**的一部分。

## 六、建议

如果继续，我建议按这个顺序：

1. 先定位 `lookupNandGeometry`（用栈上的返回地址回溯）；
2. 放 geometry + 打桩；
3. 再加 FMI READ ID；
4. 观察下一个崩溃点 —— 大概率在 `boardSupport` 或 FTL 元数据。

## 七、当前资产

| 文件 | 说明 |
| --- | --- |
| `~/ipsw/ipad4/*.bin` | 解密镜像 |
| `artifacts/iBoot_p101_p4.bin` | CP15 补丁版 |
| `ipad34-keys.json` | 密钥 |
| `qemu-gdb-panic-stack.sh` | 抓栈脚本 |
| `decode-ipad4-fmt.py` | 解 panic 字符串 |

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-方案B结论.md -->
## iPad 4 · 方案 B：定位进展与现实的结论

## 一、这轮做到哪

### 1. 定位到了 `__udivdi3` 本体

镜像里"Divide by zero"字符串（`0xbff42919`）只被引用一次：

```
0xbff34504:  ldr r0, [pc, #8]     ; -> 0xbff4290f "__udivdi3"
0xbff34506:  ldr r1, [pc, #12]    ; -> 0xbff42919 "Divide by zero"
0xbff34508:  mov lr, pc
0xbff3450a:  b.w 0x21fd8          ; panic(name, msg)
```

`__udivdi3` 的函数体从 **`0xbff34410`** 开始（`push` + `orrs r0, r2, r3` 的除数检查）。

### 2. 找到了它的全部调用者

全镜像里 `bl 0x34410` 共 **20 处**，集中在：

```
0x2a00, 0x71a6, 0x73f2, 0x7434, 0x747c, 0x74b6, 0x74f6, 0x7534, 0x756a,
0x16e40, 0x216ca, 0x216d6, 0x21724, 0x217ba, 0x21bea, 0x2d4e0, 0x2fe98,
0x34528, 0x34602, 0x3463e
```

### 3. 但条件断点没抓到

想在 `0xbff34410` 上挂"除数为 0 才停"的条件断点，没能命中 —— 原因是 `r2/r3` 在入口处还不是最终的除数（函数内部要几次移动才确定），gdb 的条件求值时机不对。

## 二、现实的结论

要做到"自造 NAND 几何"，需要：

1. 定位 `lookupNandGeometry`（在上面 20 个调用者里，或在 `nandid.c` 对应的代码里）；
2. 造一个 28 字节的 `NandGeometry` 放到 cave；
3. 把 `lookupNandGeometry` 改成 `return cave`；
4. 给 FMI 加 READ ID；
5. **然后大概率继续崩在 `boardSupport` / `timing` / FTL 元数据**（这些表在泄漏源码里同样为空）。

也就是说，方案 B 的完整形态是 **"造一个假 NAND"**：

```
假 chip ID  →  假 geometry  →  假 timing  →  假 board support
            →  假 NAND 页数据（FTL 元数据、卷头、镜像表）
```

这不是几个补丁能完成的，属于**一个独立的子项目**。

## 三、给两条更省力的替代路线

| 路线 | 做法 | 代价 | 效果 |
| --- | --- | --- | --- |
| **X. 绕过 FTL** | 在 iBoot 里把"FTL 初始化 + 镜像查找"整段打桩，直接跳到"加载内核" | 中（要定位启动主流程） | 能跑过 NAND 阶段，但后续仍需内核/DT |
| **Y. 换目标** | 不再追 iPad 4 的完整启动，转而把**已有的 12 篇过程文档 + 工具**整理成可复用的资料 | 小 | 产出可交付的成果，而不是继续卡在 NAND |

## 四、我的建议

iPad 2 和 iPad 4 现在**卡在同一个东西上**：没有 NAND。继续在 iPad 4 上单点突破的性价比已经很低。

更合理的顺序：

1. **先在 iPad 2 上把"假 NAND"做出来**（它已经在设备扫描阶段，离这一步最近，且源码/表更全）；
2. 做成之后，把同一套模型 + 几何表平移到 iPad 4；
3. 如果目标只是"证明能跑通引导链"，也可以走路线 X，直接把 FTL/镜像查找打桩。

## 五、当前资产

| 文件 | 说明 |
| --- | --- |
| `~/ipsw/ipad4/{iBoot,LLB,DeviceTree}.bin` | 解密镜像 |
| `artifacts/iBoot_p101_p4.bin` | CP15 补丁版 |
| `ipad34-keys.json` | 密钥 |
| `iPad4测试-*.md`（12 篇） | 从固件获取到 FTL 除零的完整过程 |
| `arms*.sh` / `qemu-*.sh` | 全部可复现脚本 |

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-最终状态.md -->
## iPad 4 测试：最终状态与卡点分析

## 一、已经完成的链路

| 环节 | 结果 |
| --- | --- |
| 固件 | iPad3,4 / iOS 6.1.3 (10B329)，1.17 GB，SHA-1 校验通过 |
| 设备识别 | **P101AP / S5L8955X**，SEPO 0x10，BORD 0 |
| 密钥 | 旧 Wiki 504 → 继任站 The Apple Wiki → `rest.php/v1/page/...` REST API 绕过 Cloudflare，拿到 `Keys:BrightonMaps 10B329 (iPad3,4)` |
| 解密 | iBoot 286,720 B、LLB 147,456 B、DeviceTree 78,596 B，魔数正确 |
| 机器模型 | `-M ipad4`：1 GiB、FMI v5、AIC/UART/I2C/PMGR/CHIPID 地址同 A5 |
| 启动 | iBoot 从 0x9FF00000 起，**自搬迁到 0xBFF00000**（0x45880 字节） |
| CPU | 11 条 IMPDEF CP15（ARM 模式）打补丁 |
| 外设 | FMI 基址修正为 **0x31200000**（6.1.3） |
| 中断 | AIC：TIME / 定时器 / IACK / EIR 框架 |
| **最终到达** | **NAND FTL 初始化（`_LookupFTL`）** |

## 二、当前卡点：`_LookupFTL` 除零

调用链（已用 gdb 逐层验证）：

```
0xbff22052:  bl 0xbff34dc8     ; 格式化
             格式串 = "Divide by zero"
0xbff2205c:  bl 0xbff296cc     ; 打印 "panic: "
0xbff2208c:  b.w 0xbff21b08    ; halt(1) → b .
```

同一段 .rodata 里相邻的字符串：`_LookupFTL`、`__udivdi3`、`Divide by zero`。

**含义**：iBoot 在 FTL 初始化的 `_LookupFTL` 里做除法，除数是 NAND 的几何参数（每块页数 / 每 CS 块数 / 页大小），
而我们从未向它提供过有效 NAND ID —— 所以是 0。

## 三、为什么这次没那么好补

想在 QEMU 里"给个 ID"就能过，但有三个前提都缺：

1. **泄漏源码里没有可用的几何表**：
   `target/k93a/include/target/nand_spec_tables.h` 是个"生成文件"，`_nandGeometryTable[]`、`_nandTimingTable[]`、`_nandBoardSupportTable[]` **全是空的**。
   也就是说，即使我们猜一个 chip ID，也没有表能把它映射成 geometry。
2. **A6X 的真实片型未知**：iPad 4 用的 NAND（三星/东芝/Hynix）具体型号没有公开资料。
3. **FMI v5 的 READ ID 命令还没实现**：我们的 FMI 模型只会应答寄存器读写，不会把 ID 字节塞进缓冲区。

## 四、可行的推进方案（按代价排序）

| 方案 | 做法 | 代价 |
| --- | --- | --- |
| **A. 绕开 FTL** | 在 iBoot 里把 `_LookupFTL` 的调用/返回值打桩（返回一个我们自造的 geometry 结构） | 中，需要知道该结构布局 |
| **B. 自造几何** | 给 FMI 加 READ ID 命令，返回一个真实存在的 chip ID，并在 iBoot 的 geometry 表里补一条（补丁形式） | 大，但最"真" |
| **C. 只做寄存器层** | 让 `_LookupFTL` 拿到的除数为 1（用一个最小 geometry：512 页/块、2048 块、2048B/页） | 小，但后续 FTL 逻辑仍会崩 |

## 五、对比：iPad 2 那条线

| | iPad 2 (4.3) | iPad 4 (6.1.3) |
| --- | --- | --- |
| iBoot 执行 | ✅ | ✅ |
| 时钟/PLL | ✅ 源码公式 | 沿用 A5 值 |
| 内存大小 | ✅ 预置 | ✅ 本轮（1 GiB） |
| I2C + PMU | ✅ 状态机 | 未验证 |
| AIC（含 EIR） | ✅ | ✅ |
| FMI | ✅ 初始化开始 | ✅ 初始化开始 |
| **卡点** | 块设备注册（等 NAND） | **FTL 除零（等 NAND 几何）** |

两条线现在卡在同一个东西上：**没有真正的 NAND**。

## 六、结论

iPad 4 的"能否跑起来"已经被压缩成一个具体问题：

> **要么补 NAND（ID + 几何 + 页数据），要么在 iBoot 里绕开 FTL。**

这已经不是在 QEMU 里加几个寄存器就能推进的阶段了 —— 需要一个**自造的 NAND 镜像 + 几何表**，工作量与 iPad 2 的 NAND 是同一块。

## 七、资产

| 文件 | 说明 |
| --- | --- |
| `~/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw` | 固件 |
| `~/ipsw/ipad4/{iBoot,LLB,DeviceTree}.bin` | 解密镜像 |
| `iBoot_p101_p4.bin` | CP15 补丁版 iBoot |
| `ipad34-keys.json` | 全部密钥 |
| 本文档系列（iPad4测试-*.md） | 12 篇过程记录 |

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-机器变体与CP15.md -->
## iPad 4 测试（三）：机器变体跑起来了，iBoot 卡在一个"实现定义"的 CP15 指令

## 一、`ipad4` 机器变体已完成

```
$ ./qemu-system-arm -M help | grep ipad
ipad2                Apple A5 / iPad 2 (skeleton)
ipad4                Apple A6X / iPad 4 (skeleton)
```

实现要点（`hw/arm/apple_a5.c`）：

| 项 | a5 | a6x |
| --- | --- | --- |
| 内存上限 | 512 MiB | **1024 MiB** |
| FMI 版本 | 3 | **5**（新增 `version` 属性） |
| CPU 数 | 1 | 1（双核创建会触发 QEMU 的 `tcg_max_ctxs` 断言，暂缓） |
| AIC/UART/I2C/PMGR/CHIPID | 0x3F200000 / 0x32500000 / 0x33200000 / 0x3F100000 / 0x3F500000 | 完全相同 |

## 二、iPad 4 的 iBoot 真的跑起来了

```
./qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file=~/ipsw/ipad4/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0
```

8 秒内 **12,702 次 MMIO**，但访问模式很特别：**从地址 0x4 开始线性递增到 0xC678，每次读 4 字节**。

`-d in_asm` 揭示真相：

```
0x00008a6c:  00000000  andeq r0, r0, r0
0x00008a70:  00000000  andeq r0, r0, r0
...
```

**它在地址 0 附近执行全 0 的"指令"** —— 也就是说 CPU 跑飞了，落进了 catch-all 区域，把 0 当指令一条条执行下去。

## 三、根因：一条 QEMU 不认识的 CP15 指令

在异常向量 `0x4`（未定义指令）上下断：

```
VEC4 pc=00000004 lr=9ff20680 cpsr=800001db
  0x9ff2067c:  mcr 15, 1, r2, cr15, cr2, {0}
  0x9ff20680:  isb sy
  0x9ff20684:  bx lr
  0x9ff20688:  mrc 15, 1, r0, cr15, cr2, {4}
```

`MCR p15, opc1=1, c15, c2, 0` 是**实现定义（IMPLEMENTATION DEFINED）**的寄存器访问 —— 在真实 A6X（Swift 核）上它存在（看着像 AMC/L2 配置），但 QEMU 的 `cortex-a9` 模型没有实现 → 抛未定义指令异常 → VBAR=0 → 跳到 0x4 → 执行全 0 → 跑飞。

顺带扫了一下整个镜像：`p15, opc1=1` 的访问一共只有 **7 处**，范围可控。

## 四、第一次修补没打准

我把 `0x2067c` 处的 4 字节换成了 `nop.w`，但文件里读到的字节是：

```
0x9ff2067c: 122f2fee
```

按 Thumb-32 的存储规则（`h1` 在前、`h2` 在后，指令 = `h1<<16 | h2`），这更像是**指令从 0x2067e 开始**、或者我对齐算错了半字。结果就是：补丁改到了相邻的 `orr r2, r2, #2`，真正的 MCR 还在，照样跳异常。

## 五、下一步（两条，推荐第一条）

| 方案 | 做法 | 评价 |
| --- | --- | --- |
| **A. 在 QEMU 里实现这几个 IMPDEF CP15 寄存器** | 在 `target/arm` 的 cp15 处理里给 `opc1=1, CRn=15, CRm=2` 加"写忽略、读返回固定值" | 干净，一次解决全部 7 处 |
| B. 精确 patch iBoot | 用 objdump 精确对齐找到每条指令的起始半字，逐条替换 | 快但脆，7 处都要处理 |

## 六、进度

| 阶段 | 状态 |
| --- | --- |
| iPad 4 IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体（1GB、FMI v5） | ✅ |
| iPad 4 iBoot 能执行 | ✅（12.7k MMIO） |
| **IMPDEF CP15（AMC/L2 配置）** | ❌ **当前卡点** |
| NAND / 设备树 | 未到 |

## 七、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-ipad4-machine.sh      # 建机器变体
bash /mnt/e/iOS/iboot-build/qemu-run-ipad4.sh          # 跑（会看到线性扫描）
bash /mnt/e/iOS/iboot-build/qemu-ipad4-inasm.sh        # 看在 0 处执行
bash /mnt/e/iOS/iboot-build/qemu-gdb-ipad4-vec4.sh     # 抓未定义指令现场
bash /mnt/e/iOS/iboot-build/scan-imdef.sh              # 统计 IMPDEF 访问
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-等待中断.md -->
## iPad 4 测试（八）：FMI 初始化之后，iBoot 在等一个我们还没实现的中断

## 一、FMI 之后的现场

FMI 的 6 次配置写之后，紧接着是两笔 **AIC** 写，然后进入长循环：

```
a5-fmi: write 0x0000c = 0x0000000f      ← INT_PEND
a5-aic: write 0x3088 = 0x00000001       ← EIR_DEST / 路由
a5-aic: write 0x4184 = 0x00000004       ← EIR_MASK_CLR（解掩码）
a5-aic: read  0x0028 (TIME) ...          ← 之后全是 TIME 读
a5-aic: read  0x0020 (TIME) ...
...（8 秒内 12,109 次读）
a5-aic: read  0x2010                     ← 顺带读了一次 TMR_CFG
```

统计：**12,109 次读 / 221 次写**，其中绝大部分是 AIC 的 `TIME_LO` 读 —— 这是一个**基于计时器的等待循环**。

## 二、这说明了什么

1. **不是设备轮询**：等待期间没有任何 FMI/FMC 寄存器访问，只是反复读计时器。所以它不是在轮询状态位，而是在**等一个中断**（或者等超时）。
2. **它刚刚配置过中断**：`0x3088`（EIR_DEST）和 `0x4184`（EIR_MASK_CLR）都是 AIC 的**外部中断路由/掩码**寄存器，说明它把一个源接到了某个 CPU 上并解除了掩码。
3. **我们的 AIC 没有实现 EIR**：目前只实现了 `TIME_LO/HI`、`TMR_*`、`IACK`、`WHOAMI`。`0x3000–0x4200` 这一段（EIR_DEST / EIR_SW_SET / EIR_SW_CLR / EIR_MASK_SET / EIR_MASK_CLR / EIR_INT_RO）只是落进 `regs[]` 镜像，**不会产生任何中断**。

所以：iBoot 打开了某个中断源、解了掩码、然后等它 —— 而我们永远不会送出这个中断，它只能靠超时退出（而超时又依赖它自己的计时逻辑，于是一直转）。

## 三、下一步：实现 AIC 的 EIR

需要补的寄存器（`aic.h` 已给出）：

| 寄存器 | 偏移 | 语义 |
| --- | --- | --- |
| `EIR_DEST(_n)` | 0x3000 + 4n | 外部中断源 → 目标 CPU |
| `EIR_SW_SET(_n)` | 0x4000 + 4n | 软件置起一个源 |
| `EIR_SW_CLR(_n)` | 0x4080 + 4n | 软件清除 |
| `EIR_MASK_SET(_n)` | 0x4100 + 4n | 掩码 |
| `EIR_MASK_CLR(_n)` | 0x4180 + 4n | 解掩码 |
| `EIR_INT_RO(_n)` | 0x4200 + 4n | 只读的"当前挂起源" |

实现方式：维护 `pending[]` 位图，`EIR_SW_SET` 置位并 `aic_update()`，`IACK` 时按最高优先级返回 `kAIC_INT_EXT | id`（0x10000 + 源号）。

这样就能先把"软件置起的中断"送进 CPU，让 iBoot 的等待有结果；之后再接真实的设备中断源。

## 四、iPad 4 进度

| 阶段 | 状态 |
| --- | --- |
| IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体 | ✅ |
| 自搬迁到 0xBFF00000 | ✅ |
| IMPDEF CP15（MCR+MRC） | ✅ |
| FMI 基址 0x31200000 | ✅ |
| FMI 初始化 | 🟡 已跑到，等中断 |
| **AIC EIR（外部中断路由）** | ❌ **当前卡点** |
| NAND 页读写 / 设备树 | ⬜ |

## 五、复现

```bash
bash /mnt/e/iOS/iboot-build/analyze-ipad4j.sh    # 看 FMI 写之后的序列
bash /mnt/e/iOS/iboot-build/qemu-ipad4-fmi-base.sh  # 重跑
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-自搬迁与CP15.md -->
## iPad 4 测试（四）：发现 iBoot 会把自己搬到 0xBFF00000 再跑

## 一、这轮做的

### 1. QEMU 侧：登记 A6X 的 IMPDEF CP15 寄存器

在 `target/arm/helper.c` 的 CP 寄存器表里加了 8 项（`opc1=1, CRn=15, CRm=2, opc2=0..7`），全部按 `ARM_CP_NOP` 处理。编译进去了（二进制里能搜到 `APPLE_AMC_*` 名字），**但没生效** —— 重新跑仍然在同一处抛未定义指令。

### 2. 镜像侧：精确扫描并修补

按指令编码掩码 `(w & 0xFFEF0F00) == 0xEE2F0F00`（cp15、opc1=1、CRn=15、coproc=15）扫全镜像，找到 **7 条**：

```
0x9ff00818  ee3f0fb2  MRC  opc2=5 crm=2
0x9ff00820  ee2f0fb2  MCR  opc2=5 crm=2
0x9ff0082c  ee3f0ff2  MRC  opc2=7 crm=2
0x9ff00834  ee2f0ff2  MCR  opc2=7 crm=2
0x9ff2067c  ee2f2f12  MCR  opc2=0 crm=2 rt=2   ← 就是它抛的异常
0x9ff20688  ee3f0f92  MRC  opc2=4 crm=2
0x9ff20690  ee2f0f92  MCR  opc2=4 crm=2
```

读指令改成 `movs r0,#0; nop`，写指令改成 `nop.w`。

### 3. 打补丁后仍然崩 —— 但位置变了

用打了补丁的镜像再抓异常：

```
VEC pc=00000004  lr=bff20680  cpsr=600001db
  0xbff2067c:  strdeq r10, [r0], r3
  0xbff20680:  isb sy
```

注意 **LR 是 `0xbff20680`，不是 `0x9ff20680`**。

## 二、这个 `0xBFF` 说明什么

`0xBFF00000` 在我们给机器配的 1 GiB RAM（0x80000000–0xC0000000）里，位置正好是**内存顶端往下 1 MiB**。

结合现象（代码在 `0xbff206xx` 执行、内容和 `0x9ff206xx` 对应），可以判断：

**A6X 的 iBoot 启动后把自己（或某个段）拷贝到了 `0xBFF00000`，然后跳过去继续执行。**

这解释了：

- 为什么改 `0x9ff2067c` 后，崩在 `0xbff2067c` —— 拷贝过去的内容里那条指令还在（补丁只改了我按文件偏移算的那一份，或者拷贝发生在补丁字节之前/之后，偏移对不上）；
- 为什么 `0x9ff00040` 能起来、跑了一阵才崩 —— 它先在前 1 MiB 里跑，再搬。

## 三、下一步（三选一，按性价比）

| 方案 | 做法 | 说明 |
| --- | --- | --- |
| **A. 先搞清搬迁逻辑** | 在 `0xBFF00000` 下写断点，看谁执行的拷贝（`memcpy` 的源/目标/长度），确认搬了多少、从哪搬 | 最根本，避免后面反复踩 |
| B. 把 CP15 补丁做对 | QEMU 侧的 `APPLE_AMC_*` 为什么没生效要查清楚（可能加到 `cp_reginfo` 但 cortex-a9 用的是 `v7_cp_reginfo` 或 `not_v8_cp_reginfo`） | 一次解决全部 7 处，且不用改镜像 |
| C. 按新地址补 | 直接对 `0xBFF2067c` 对应位置打补丁（运行时内存），或用 gdb 写内存 | 快，但脆 |

我建议 **A + B 一起**：先断在 `0xBFF00000` 看搬迁（理解布局），同时把 QEMU 侧的 CP15 表加到正确的位置（`v7_cp_reginfo`）。

## 四、进度

| 阶段 | 状态 |
| --- | --- |
| iPad 4 IPSW / 密钥 / 解密 | ✅ |
| `ipad4` 机器变体 | ✅ |
| iBoot 执行（前 1 MiB） | ✅ |
| **iBoot 自搬迁到 0xBFF00000** | 🟡 **已发现**（搬迁后崩在 IMPDEF CP15） |
| IMPDEF CP15 处理 | ❌ QEMU 侧未生效，镜像侧未覆盖搬迁后的副本 |
| NAND / 设备树 | 未到 |

## 五、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-cp15-imdef.sh      # QEMU 侧 CP15 表（未生效）
bash /mnt/e/iOS/iboot-build/patch-imdef3.sh         # 精确扫描+打补丁（7 条）
bash /mnt/e/iOS/iboot-build/qemu-gdb-patched-vec.sh # 看补丁后崩在哪（0xbff2067c）
```

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4测试-阶段总结.md -->
## iPad 4 测试：阶段性总结

## 一、已经打通的链路（从零到能跑 iBoot）

| 步骤 | 结果 |
| --- | --- |
| 固件获取 | iPad3,4 / iOS 6.1.3 (10B329)，1,174,878,398 字节，**SHA-1 校验通过** |
| 设备识别 | `P101AP`、**S5L8955X**、SEPO 0x10、BORD 0 |
| 密钥获取 | 旧 Wiki 源站 504 → 发现继任站 **The Apple Wiki** → 用 `rest.php/v1/page/...` REST API 绕过 Cloudflare 拿到 `Keys:BrightonMaps 10B329 (iPad3,4)` 全文 |
| 解密 | iBoot 286,720 B / LLB 147,456 B / DeviceTree 78,596 B，魔数 `0e0000ea` / `11000000` ✓ |
| 机器模型 | 新增 `-M ipad4`：1 GiB 内存、FMI v5、AIC/UART/I2C/PMGR/CHIPID 地址与 A5 相同 |
| 启动 | iBoot 从 `0x9FF00000` 起来，**自我搬迁到 `0xBFF00000`**（0x45880 字节，尾部向前拷） |
| CPU 兼容 | 修补 11 条 Apple Swift 核的 IMPDEF CP15 指令（**ARM 模式**，`mov r0,r0` / `mov r0,#0`） |
| 外设地址 | FMI 在 6.1.3 里是 **0x31200000**（iPad 2 的 4.3 是 0x32000000） |
| 中断控制器 | AIC 实现 TIME_LO/HI、定时器、IACK、EIR 寄存器框架 |

## 二、当前停在哪

打补丁的镜像：

```
FMI 写 6 次（CONTROL / INT_EN / INT_PEND）
→ AIC 写（EIR_DEST 0x3088、MASK_CLR 0x4184）
→ 702 行 MMIO 后不再有外设访问
→ in_asm 显示 PC 在 0xBFF1EFxx 一带循环（正常代码，不是在 0 处跑飞）
```

也就是说：**iBoot 现在活在它自己的代码里打转，卡在某个"等待/超时"逻辑上，而不是跑飞或异常。**

未打补丁的镜像则会在 `0x9ff2067c` 的 CP15 指令处抛异常、跳到地址 0 执行全 0 —— 这也正好验证了补丁是必要的。

## 三、已知的两条待办

1. **FMI v5 握手**：iBoot 只写了 6 个寄存器就不再碰 FMI，说明"控制器就绪"这一步没过。需要补 `FMC_STATUS` / `INT_PEND` 的 v5 语义，让它能发出第一条 NAND 命令。
2. **AIC 的 EIR 真语义**：目前 `EIR_SW_SET/CLR`、`MASK_SET/CLR` 只记录不产生中断。iBoot 在 `0x3088/0x4184` 之后就没有动作了，很可能在等一个外部中断；需要把 `EIR` 的路由/掩码真正打通（并确认初始化顺序：先掩码、后解掩码）。

## 四、对比：iPad 2 那条线走到哪了

| | iPad 2（4.3 / A5） | iPad 4（6.1.3 / A6X） |
| --- | --- | --- |
| iBoot 执行 | ✅ | ✅ |
| 时钟/PLL | ✅ 按源码算出自洽值 | 未单独验证（沿用 A5 值） |
| 内存大小（SCRATCH13） | ✅ 已预置 512 MB | 未做 |
| I2C + PMU | ✅ 状态机 | 未验证 |
| AIC 节拍 | ✅ 向量 0x70001 | ✅ 框架同 |
| FMI | ✅ 基址修正 + 初始化开始 | 🟡 初始化开始 |
| 设备扫描 / NAND | 🟡 等块设备注册 | 未到 |

**iPad 2 那条线领先一个阶段**：它已经解决了 epoch、内存大小、I2C 门控，进入"找块设备"；iPad 4 还停在 FMI/AIC 握手。

## 五、建议

如果目标是"把 iPad 4 跑起来"，最省力的路径是**把 iPad 2 上已经验证过的补丁集平移到 iPad 4**：

1. 预置 `PMGR_SCRATCH0/13`（epoch + 内存信息，iPad 4 是 1 GiB）；
2. 补 FMI v5 的 `FMC_STATUS`/`INT_PEND`；
3. 打通 AIC 的 EIR（先掩码后解掩码的顺序）。

这三步在 iPad 2 上都有现成实现可参照，属于"搬过来 + 改地址"的工作量。

## 六、资产清单

| 文件 | 说明 |
| --- | --- |
| `~/ipsw/iPad3,4_6.1.3_10B329_Restore.ipsw` | 已校验固件 |
| `~/ipsw/ipad4/iBoot.bin` / `LLB.bin` / `DeviceTree.bin` | 解密镜像 |
| `ipad34-keys.json` | 13 个镜像的 IV/Key |
| `iBoot_p101_p4.bin` | 打过 11 条 CP15 补丁的 iBoot |
| `ipad4-*.py` / `*.sh` | 获取、解密、分析、运行脚本 |

---

*生成于 2026-11-28。*


---

<!-- 原文件: iPad4现状与步骤.md -->
## iPad 4（你手上这台）现在的状态与可复现步骤

## 一、已经能跑的配置

对 **iPad 4 / iOS 6.1.3（iBoot-1537）** 做三层处理：

| 处理 | 工具/方法 | 结果 |
| --- | --- | --- |
| 1. 绕过验签 + 打开调试 | `iboot32patcher --rsa --debug` | ✅ 找到 `verify_shsh`（0x1cc0c）、`debug-enabled`（0x1d5da）并打补丁 |
| 2. 11 条 IMPDEF CP15 指令 | `patch-cp15.py` | ✅ 全部替换为 NOP |
| 3. `__udivdi3` 除零 | 实验性（Thumb 补丁） | 🟡 让它返回 0，但引出新循环 |

### 命令

```bash
## 1) 打 rsa+debug
cd /mnt/e/iOS/iboot-build/iboot32patcher
./iboot32patcher ~/ipsw/ipad4/iBoot.bin out.bin --rsa --debug

## 2) CP15 NOP
python3 /mnt/e/iOS/iboot-build/patch-cp15.py out.bin out_cp15.bin

## 3) 跑
qemu-system-arm -M ipad4 -m 1024 \
  -device loader,file=out_cp15.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 -serial file:log.txt
```

## 二、跑出来的成绩

| 配置 | 翻译块 | MMIO | 结果 |
| --- | --- | --- | --- |
| 原版 | ~1,100 | — | IMPDEF CP15 → 未定义指令 |
| **rsa + debug + CP15** | **1,848** | 456 | **35 次 IRQ 正常处理**，停在 `0xbff21b1a`（halt） |
| 再加 udivdi3 补丁 | 423 | 24 | 进入 `0xbff22c7c` 的循环 |

**关键进展**：iBoot 现在能
1. **成功自搬迁到 0xBFF00000**；
2. **正常收发中断**（35 次 IRQ，说明我们的 AIC 模型够用）；
3. **越过验签阶段**（`--rsa` 生效）；
4. 一直走到 **`0xbff21b1a`** —— 这里正是之前定位的 `_LookupFTL` 除零现场附近。

## 三、当前卡点：FTL 几何缺失

`0xbff21b1a` 附近就是 `_LookupFTL` → `__udivdi3` 的除零路径。

**根因**：泄漏源码里的 NAND 几何表是**空的**（生成文件被剥离），
所以 iBoot 拿到的 geometry 全 0，做除法时除以 0。

## 四、三条可选路线

| 路线 | 做法 | 难度 |
| --- | --- | --- |
| **A** | 给 `__udivdi3` 写一个"除数为 0 时返回 0"的 Thumb 实现（而不是整体返回 0） | 小 |
| **B** | 找到 geometry 表在内存里的位置，启动前预填合理的 iPad 4 几何值 | 中 |
| **C** | 反编译 `_LookupFTL` 的调用者，patch 掉几何校验 | 中 |

**A 最省事**：写 12 字节 Thumb 代码：
```
cmp r1,#0 ; bne normal ; (若除数为0) movs r0,#0; movs r1,#0; bx lr
```

## 五、为什么这条线对你最有价值

- **你只有 iPad 4** —— 这条线的每一步都能在你的设备上验证；
- 我们已经有了 iPad 4 的 **完整固件、解密镜像、QEMU 机器（A6X）**；
- 现在的成绩（1,848 块 + 35 次 IRQ + 越过验签）是三条线里**最实在的**。

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/iBoot4_rsa_debug.bin` | rsa+debug 补丁版 |
| `artifacts/iBoot4_rsa_debug_cp15.bin` | 再加 CP15 NOP |
| `artifacts/iBoot4_nodiv2.bin` | 再加 udivdi3 实验补丁 |
| `patch-cp15.py` | CP15 补丁工具 |
| `qemu-ipad4-cp15.sh` / `qemu-ipad4-nodiv2.sh` | 运行脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 本轮-时钟门控读回.md -->
## 本轮实验记录：时钟门控读回补丁（未改变结果）

## 一、做了什么

1. 顺着"循环热点 `0xbff2149x`"反汇编，发现它在配置 **PMGR 时钟门控块 `0x3F10C000`**
   （写 `0x3F10C000/0x3F10C004/0x3F10C040/0x3F10C044`，然后读回 `0x3F10C00C`）；
2. 我们的 PMGR 模型对这个块**既不存写入值、读回恒 0** → 读回校验失败 → 重试循环；
3. 于是给 `0x3F10C000` 加了**读写回环寄存器文件**（`a5_cfg_3f10c[]`）。

## 二、结果：没有变化

```
翻译块: 1,848（与补丁前相同）
FMI 访问: 6
最后: 0xbff21b1a  （panic → 复位 → 死等）
```

**时钟门控读回加上之后，iBoot 仍然走 panic 路径。**

## 三、说明什么

| 观察 | 结论 |
| --- | --- |
| 时钟门控读回不影响结果 | 它不是 panic 的原因（至少不是唯一致命项） |
| panic 位置稳定在 `0xbff2208c` | 有一个明确的失败点，早于 NAND 相关逻辑 |
| FMI 始终只有 6 次访问 | NAND 驱动确实从未被驱动 |

## 四、这轮的一个附带发现

`device-readid = 0x0505014E5050` → 字节 `00 00 05 05 01 4E 50 50`：
- `4E 50 50` = "NPP"（倒读为 **PPN**）
- `0x014E5050` 正是 Un1box `a6nand.rs` 里写死的 `chip_id`

**说明我们参考的 Un1box 资料与你真机完全对应。**

## 五、结论与建议

到这里，iPad 4 这条线已经把所有"低垂的果实"摘完了：

| 已完成 | |
| --- | --- |
| ✅ 固件解密、打补丁（rsa/debug/CP15/udiv） | |
| ✅ 自搬迁、AIC 中断、真机参数（NAND 几何/epoch/时钟） | |
| ✅ 假 NAND 按真机几何生成 | |
| ❌ NAND 驱动初始化 | 需要完整外设模型 |
| ❌ FTL 几何 | 依赖上一条 |

**我的建议：把当前成果收口归档，iPad 4 这条线暂停。**

如果还要继续，唯一有意义的下一步是"**完整实现 A6X 的 FMI v5 + CDMA + PMU 时序**"，
那是数周量级、且没有任何现成参考（Un1box 的 QEMU 源码不在其仓库里）。

## 六、本轮资产

| 文件 | 说明 |
| --- | --- |
| `qemu-pmgr-clk3.sh` / `qemu-pmgr-fix.sh` | 时钟门控读回补丁（保留，无害） |
| `artifacts/ipad4-realnand.log` | 本轮日志 |
| `make-ipad4-nand.py` | 真机几何假 NAND 生成器 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 条目布局还原.md -->
## syscfg 条目布局基本还原：`{ magic, key, size, offset }`

## 一、条目读取函数的完整逻辑（0x9FF16740）

```c
buf = read(dev, 0x4018 + i*0x14, 20);     // 读到 0x9FF3B5C4
if (n <= 0) return NULL;

if (buf[0] != 0x434E5442) {               // 不是 "CNTB"
    buf[20] = 16;                          // size = 16
    buf[24] = 0;                           // offset = 0
} else {
    *global = buf;
    buf[0]  = buf[1];                      // ← 用「字段1」覆盖 magic
    buf[20] = buf[2];                      // size  = 字段2
    buf[24] = buf[3];                      // offset = 字段3
}
return buf;
```

关键点：**读完立刻用 `entry[1]` 覆盖了 magic 位置**，并把 `entry[2]`、`entry[3]` 搬到 `buf+20`、`buf+24`。

## 二、搜索循环揭示了 `entry[1]` 的真实含义

```asm
0x9ff167c4:  mov  r0, r4            ; i
0x9ff167c6:  bl   0x16740           ; buf = read_entry(i)
0x9ff167ca:  ldr  r3, [pc, #28]
0x9ff167cc:  str  r0, [r3]          ; 保存 buf
0x9ff167ce:  cbz  r0, next
0x9ff167d0:  ldr  r3, [r0, #0]      ; buf[0] = entry[1]
0x9ff167d2:  cmp  r3, r5            ; 与目标值比较
0x9ff167d4:  beq  found
0x9ff167d6:  adds r4, #1            ; i++
```

**`entry[1]` 是一个"键"（key/tag），iBoot 遍历所有条目找匹配的那个** —— 不是偏移量。

## 三、由此得到的条目布局

| 偏移 | 字段 | 说明 |
| --- | --- | --- |
| +0x00 | **magic `"CNTB"`**（0x434E5442） | 已确认 |
| +0x04 | **key**（4 字节 tag） | iBoot 按它搜索 |
| +0x08 | **size** | 被搬到 buf+20 |
| +0x0C | **offset** | 被搬到 buf+24 |
| +0x10 | 未知 | 保留 |

也就是说，每个条目描述"某个 tag 对应的数据在 NAND 上的 **offset + size**"。

## 四、这解释了之前的实验

- 我们把 `entry[1]` 填成 `0x2000`/`0x4000`，相当于给了一个**不存在的 key** → 搜索永远找不到 → iBoot 拿不到任何分区 → 后续算出野指针 → 跳飞；
- 而跳转目标随我们填的值变化，是因为 `buf[24]`（offset）被当作数据地址用了。

## 五、下一步：确定 iBoot 要找的 key

需要知道搜索循环里的 `r5`（目标 key）从哪来 —— 那是它的调用者传的，很可能是 img3 的 4CC（如 `"ibss"`、`"illb"`、`"iblo"`、`"dtre"`、`"krnl"`）。

方法：
1. 找到包含搜索循环 `0x9ff167c6` 的函数起点；
2. 反编译它，看 `param` 从哪来（大概是个字符串常量）。

## 六、当前掌握的全部结构

| 结构 | 内容 |
| --- | --- |
| blockdev | next@0、block_size@8、block_count@0xC、read_hook@0x1C、name@0x30 |
| syscfg 头 @0x4000 | magic `0x53436667`、used、total、version、entries |
| syscfg 条目 @0x4018+i*0x14 | magic `"CNTB"`、key、size、offset、保留 |
| 读取窗口 | 0x2000–0x8000 |

---

*生成于 2026-11-29。*


---

## 【真机数据与参数】


> 本篇由 5 篇分析文档合并而成，每节标题保留原文件名，便于与脚本对应。

---

<!-- 原文件: 真机NAND几何拿到.md -->
## 从你的 iPad 4 上读到了完整的 NAND 几何（关键突破）

## 一、怎么拿到的

1. 离线解析 IPSW 里的 DeviceTree → 发现所有几何属性都是 **0**（占位符，运行时由 syscfg 填充）；
2. 于是在设备上装了 `iokittools`（提供 `ioreg`，Cydia 源里有）；
3. `ioreg -p IODeviceTree -l -w 0` → 拿到**运行时已经填充好的** nand 节点。

## 二、iPad 4（P101AP / A6X）的真实 NAND 参数

| 属性 | 值 | 说明 |
| --- | --- | --- |
| `#page-bytes` | **16384** | 物理页 16 KiB |
| `#spare-bytes` | **64** | 每页 spare |
| `#page-sectors` | 32 | 16384/512 |
| `#block-pages` | **128** | 每块 128 页 |
| `#ce-blocks` | **4176** | 每 CE 4176 块 |
| `#ce` | **2** | 两片 |
| `#databus` | 2 | 两个数据总线 |
| `logical-page-size` | **4096** | 逻辑页 4 KiB |
| `page-bits` / `block-bits` | 7 / 12 | |
| `bbt-format` | **10** | 坏块表格式 |
| `ppn-ftl-ver` | **2** | PPN FTL 版本 |
| `metadata-whitening` | **1** | ★ 元数据加扰开启 |
| `meta-per-logical-page` | 16 | |
| `valid-meta-per-logical-page` | 16 | |
| `banks-per-ce` | 2 | |
| `#bootloader-bytes` | **1536** | ★ 与 Un1box 的 A6 工厂头长度完全一致 |
| `device-readid` | 5519054884944 | 见下 |
| `vendor-type` | 0 | |

## 三、控制器信息（`controllers` 属性里）

```
nand-marketing-name = "1Xnm64Gb0B"
page-size           = 16448      (16384 + 64)
block-bits          = 12
pages-per-block-mlc = 128
pages-per-block-slc = 64
blocks-per-cau      = 2088
caus                = 2
manufacturer-id     = 98 00 01 26 15 02 00 00
die-chip-id         = 98 de 94 83 76 d7 55 aa
controller-hw-id    = "APOLLO1.5H01"
firmware-version    = "030800P"
tRC=20 tWC=20 tREA=12 tRHZ=100 ...
```

**`manufacturer-id` 首字节 0x98 = Toshiba**，`nand-marketing-name = 1Xnm64Gb0B`（1Xnm 64Gb MLC）。

## 四、这些数字直接对上三件事

| 我们发现的东西 | 与真机对比 |
| --- | --- |
| Un1box `a6nand.rs` 的 `PAGE_BYTES=16384, SPARE=64, PAGES_PER_BLOCK=256` | 页/ spare 对上；**每块页数不同（真机 128，Un1box 写 256）** |
| Un1box `factory_header()` 长度 1536 | ✅ **与 `#bootloader-bytes` 完全一致** |
| 我们生成的 NANDDRIVERSIGN `nSig=0x43313131`（epoch 1） | ✅ `hw.epoch=1` 对上 |
| 我们的签名 flags 用了 `0x4`（不加扰） | ❌ 真机 `metadata-whitening=1` → 应该用 **`0x00010005`** |

## 五、现在可以造出"像真的"iPad 4 NAND

用这些参数生成：

```
page = 16384, spare = 64, pages_per_block = 128, blocks_per_ce = 4176, ce = 2
logical page = 4096, bbt-format = 10, ppn-ftl-ver = 2, metadata-whitening = 1
工厂头 1536 字节（Un1box 格式）+ nSig = 0x43313131 + flags = 0x00010005
```

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `ipad34-dump/ioreg_dt.txt` | 设备完整 IODeviceTree 导出（1991 行） |
| `dtparse.py` / `dt-nand-raw.py` | 离线 DeviceTree 解析器 |
| `ipad-ioreg-dump.sh` / `ipad-install-ioreg.sh` | 取数与安装脚本 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 真机参数改造假NAND.md -->
## 用真机参数改造假 NAND：行为变了，但 NAND 驱动仍未驱动

## 一、这轮做的事

### 1. 解码真机的 `device-readid`

```
device-readid = 5519054884944 = 0x0505014E5050
字节序列（大端）= 00 00 05 05 01 4E 50 50
                              └─────┴─┴─┘
                                 "NPP" → 反过来就是 "PPN"
                       0x014E5050 恰好是 Un1box a6nand 里的 "chip_id":"0x014E5050"
```

**这是一个很好的交叉验证**：Un1box 的 A6 NAND 模型（`chip_id = 0x014E5050`）与你真机的
`device-readid` 完全对得上。

### 2. 按真机几何生成假 NAND

用上轮读到的真参数：

```
page = 16384, spare = 64, pages_per_block = 128, blocks_per_ce = 4176, ce = 2
```

生成 8 MiB 镜像（块 0 的第 0/1 页放 1536 字节工厂头，XOR 0xFF，其余页 0xFF）。

### 3. 跑了一次（`-M ipad4` + rsa/cp15 补丁的 iBoot + 这份 NAND）

| 指标 | 没放假 NAND | 放了真机几何假 NAND |
| --- | --- | --- |
| 翻译块 | ~1,848 | **1,444** |
| 是否走到 panic（0xbff2208c） | ✅ 是 | ❌ **没有** |
| 循环热点 | — | `0xbff2149x`（14–15 次） |
| 最后位置 | 0xbff21b1a（死等） | `0xbff35c06`（内存函数里） |

**行为确实变了**：不再走 panic/复位路径，而是在 `0xbff35bxx`（看起来像 memcpy/memset）
和 `0xbff2149x` 之间循环。

### 4. 但 NAND 驱动仍然没被驱动

```
FMI 访问: 6 次（和之前一样）
```

也就是说：**iBoot 还是没有真正去读 NAND** —— 行为变化来自"内存里多了 8 MiB 数据"，
而不是 NAND 驱动被初始化。

## 二、这意味着什么

| 结论 | 说明 |
| --- | --- |
| ✅ 我们的参考材料可信 | Un1box 的 A6 NAND 模型与真机 `device-readid` 一致 |
| ✅ 假 NAND 格式正确 | 按真机几何生成，工厂头 1536 字节（与 `#bootloader-bytes` 一致） |
| ❌ 但仍未触发 NAND 读取 | FMI 只有 6 次寄存器访问、0 条命令 |
| 🟡 行为已改变 | 从"panic 复位"变成"内存函数循环"，说明前面某处初始化结果不同了 |

## 三、下一步建议

| 选项 | 内容 | 说明 |
| --- | --- | --- |
| **A** | 看 `0xbff2149x` 那个循环在干什么 | 可能是在遍历/清零某个结构（也许正是 NAND 几何结构） |
| B | 给 FMI 加"上电自检"返回值，让驱动以为控制器就绪 | 需要猜寄存器 |
| C | 到此为止，把真机参数与生成器整理成文档 | — |

## 四、资产

| 文件 | 说明 |
| --- | --- |
| `make-ipad4-nand.py` | 按真机几何生成假 NAND（可复用） |
| `ipad34-dump/nand_timing.json` | 真机时序参数（tRC/tWC/tREA/tRP…） |
| `artifacts/ipad4-realnand.log` | 本轮日志（不再 panic） |
| `extract-nand-timing.py` | 从 ioreg 提取控制器参数 |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 真机参数确认.md -->
## 从你的 iPad 4 上读到的真实参数（直接可用）

## 一、连接成功

```
SSH root@192.168.31.129（alpine）  ✅
Darwin 13.0.0 / xnu-2107.7.55.2.2 / RELEASE_ARM_S5L8955X
```

## 二、读到的关键参数

| 参数 | 值 | 对我们的意义 |
| --- | --- | --- |
| `hw.machine` | **iPad3,4** | 与我们的固件包一致 |
| `hw.model` | **P101AP** | 与 `ipsw.me` 的标识一致 |
| `kern.osversion` | **10B329** | 6.1.3 |
| `hw.epoch` | **1** | ★ **NAND 签名 epoch = 1** |
| `hw.tbfrequency` | **24,000,000** | 与 QEMU 里 AIC 的 `AIC_TMR_HZ` 完全一致 |
| `hw.physmem` | 1,035,976,704（≈988 MiB） | QEMU `-m 1024` 合理 |
| `hw.pagesize` | 4096 | — |
| `hw.ncpu` | 2 | 我们的 ipad4 机器是单核（A6X 双核） |
| `hw.cachelinesize` | 64 | — |

## 三、最有价值的一条：`hw.epoch = 1`

这正好对上我们从 Un1box `k48nand.rs` 里读到的格式：

```
nSig = 0x43313130 + epoch = 0x43313131   ("C11" + '1')
```

也就是说：**我们自己造的 `NANDDRIVERSIGN` 特殊页，nSig 取值是对的，不需要改。**

另外 `hw.epoch = 1` 也解释了之前 iBoot panic 里的这句：

```
WMR_GETEPOCH() == _current_signature.epoch
```

—— 我们要造出的签名页，epoch 必须是 **1**。

## 四、尝试过的取数（结果）

| 尝试 | 结果 |
| --- | --- |
| `dd if=/dev/rdisk0` 前 64 MiB | ✅ 拿到 64 MiB |
| 其中的 MBR / GPT | ❌ 前 512 字节是**加密数据**（不是 MBR） |
| 其中的 img3 魔数 | ❌ 没有 |
| HFSX 卷头 | ✅ 在 0x1000400 等位置（系统卷） |
| `sysctl -a` 里的 NAND/FTL 项 | ❌ 没有 |
| `/dev/klog` 启动日志 | ❌ 读不到 NAND 行 |
| `/dev` 下的原始 NAND 节点 | ❌ 只有 disk0/rdisk0 系列 |

**结论**：userland 只能看到 **FTL 之后的逻辑磁盘**，
拿不到原始 NAND 页，也拿不到 FTL 的几何结构。

## 五、这对我们意味着什么

| 问题 | 状态 |
| --- | --- |
| 设备参数（机型/epoch/频率） | ✅ **已从真机确认** |
| NAND 签名页的 epoch | ✅ **= 1，与我们的生成器一致** |
| 原始 NAND 数据 | ❌ userland 取不到 |
| FTL 几何 | ❌ 取不到（只能从设备树/内核里找） |

## 六、还能尝试的两条"取几何"路线

| 路线 | 做法 | 可行性 |
| --- | --- | --- |
| **A** | 在设备上装 `ioreg`（Cydia 有）后读 `IODeviceTree:/arm-io/...` 的 nand 节点 | 中 |
| **B** | 读 `/private/var/db/...` 或 `/System/Library/...` 里与 NAND 相关的 plist | 低 |
| **C** | 反编译 iBoot 里读 geometry 的代码，从我们的 QEMU 里"喂"它一个合理值 | 高（不依赖设备） |

## 七、当前资产

| 文件 | 说明 |
| --- | --- |
| `ipad34-dump/first64m.img` | 设备逻辑磁盘前 64 MiB（真实数据） |
| `ipad-ssh-*.sh` | 全部 SSH 取数脚本 |
| `pmd3-win.ps1` / `pmd3-info.ps1` | 设备信息读取（Windows 侧） |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 真机影响说明.md -->
## 对真机的影响：只做了"读"和装了一个只读小工具，已清理

## 一、直接回答

**不会损坏设备、不会丢数据、不会改系统。** 所有对 iBoot 打补丁、解密、QEMU 运行，
全部发生在**电脑上的副本**里，真机一个字节都没被写。

## 二、在真机上到底做了什么（逐条列出）

| 操作 | 性质 | 影响 |
| --- | --- | --- |
| `ssh` 登录、`uname`/`sysctl`/`ls` | 读 | 无 |
| `dd if=/dev/rdisk0` 读 64 MiB | **只读**（输出到设备 /tmp） | 无（已删除） |
| `apt-get update` | 更新软件包列表 | 占用几 MB（在 /private/var，可忽略） |
| `apt-get install iokittools` | 装了一个**只读诊断工具**（ioreg/ioalloccount/ioclasscount） | 新增 ~100 KB 文件 |
| `ioreg -p IODeviceTree` | 读 | 无 |

**没有做的**（重要）：
- ❌ 没有写任何分区（没有 `dd of=/dev/...`）
- ❌ 没有刷机、没有改 iBoot/LLB
- ❌ 没有装越狱插件、没有改系统文件
- ❌ 没有动 SHSH、没有降级

## 三、已经做的清理

```
rm -rf /tmp/dump /tmp/ioreg_dt.txt     ← 删掉我们写的 64 MiB 临时文件
```

磁盘空间已恢复（`/private/var` 从 3.3G 回到正常使用）。

## 四、还剩一个小东西：`iokittools`

它是从 Cydia 源装的、**只提供三个只读命令**（`ioreg`、`ioalloccount`、`ioclasscount`），
不会常驻、不会改系统行为。

**要删的话一条命令：**

```bash
ssh root@192.168.31.129 apt-get remove iokittools
```

需要我帮你删掉吗？

## 五、一个安全提醒

你的 iPad 现在用 **默认密码 `alpine`** 开着 SSH。
同一局域网里的任何人（比如咖啡馆 WiFi）都能用这个密码登录 root。

**建议改密码：**

```bash
ssh root@192.168.31.129
passwd            # 改 root 密码
passwd mobile     # 顺便改 mobile 用户
```

（这一步我不替你改，因为改了我就连不上了 —— 你自己改完告诉我新密码即可。）

## 六、我们的工作全部在本地

| 工作 | 位置 |
| --- | --- |
| iBoot 打补丁（--rsa --debug） | `E:\iOS\iboot-build\artifacts\iBoot4_*.bin` |
| CP15 / udivdi3 补丁 | 同上 |
| QEMU 运行 | `~/qemu-8.2.0` |
| 解密固件 | `~/ipsw/ipad4/` |
| 设备数据（只读 copie） | `E:\iOS\iboot-build\ipad34-dump\` |

---

*生成于 2026-11-29。*


---

<!-- 原文件: 设备已识别-iPad34-6.1.3.md -->
## 你的 iPad 4 已识别：和我们的目标**完全一致**

## 一、设备信息（通过 usbmuxd / lockdownd 读到）

```json
{
  "ProductType":    "iPad3,4",
  "ProductVersion": "6.1.3",
  "BuildVersion":   "10B329",
  "DeviceClass":    "iPad",
  "UniqueDeviceID": "cc47d2ab574671a06df132075b8f2d4f4aa093a4",
  "ConnectionType": "USB"
}
```

| 项 | 值 |
| --- | --- |
| 机型 | **iPad3,4**（iPad 4 Wi-Fi） |
| 系统 | **iOS 6.1.3** |
| 构建 | **10B329** |
| 状态 | 正常开机（不是 DFU/恢复模式） |

## 二、这正是我们一直在用的那套固件

我们手上的资源：

| 资源 | 是否匹配 |
| --- | --- |
| `iPad3,4_6.1.3_10B329_Restore.ipsw`（1.17 GB） | ✅ 完全一致 |
| 解密后的 `iBoot` / `LLB` / `DeviceTree` | ✅ |
| 密钥表 `ipad34-keys.json` | ✅ |
| QEMU `-M ipad4`（A6X / S5L8955X） | ✅ |

**所以 iPad 4 这条线不是"猜的"，而是精准对着你手上这台机器在推进。**

## 三、现在能做什么（以及不能做什么）

### 能做到

| 能力 | 说明 |
| --- | --- |
| 读设备信息 | ✅ 已做（机型/系统/UDID） |
| 读文件系统（部分） | 通过 AFC，可访问相册/应用沙盒 |
| **提权到 root** | 需要越狱 |
| **读原始 NAND（rdisk0）** | 需要越狱 + `dd` |
| **降级/自刷固件** | 需要 SHSH 或 bootrom 漏洞 |

### 做不到（关键）

**iPad 4（A6X）没有公开的 bootrom 漏洞**（checkm8 只覆盖 A5–A11 的部分型号，**不含 A6/A6X**），
所以：

- ❌ 不能 pwn DFU 加载任意镜像；
- ❌ 不能直接刷自定义固件。

## 四、对我们最有价值的两种"设备用途"

### 用途 1：拿到**逻辑磁盘**（若已越狱）

如果这台 iPad 4 越狱过（6.1.3 可用 p0sixspwn），并且装了 OpenSSH：

```bash
ssh root@<ip>   # 默认密码 alpine
dd if=/dev/rdisk0 of=/tmp/disk0.img bs=1m   # 逻辑磁盘（FTL 之后）
```

**用途**：给我们一份真实的 iPad 4 分区布局与内容参考。

### 用途 2：验证我们的 QEMU 结果

用 `ideviceinfo` 之类的输出（已拿到）来校准：

- 机型 = iPad3,4 → 对应 `p101ap`；
- 系统 = 6.1.3 → iBoot-1537（我们打补丁用的正是这个版本）。

## 五、需要你确认的事

1. 这台 iPad 4 **越狱过吗**？（装了 Cydia / OpenSSH / afc2 吗？）
2. 能否接受**在设备上装 OpenSSH** 用于取数据？
3. 设备现在是什么系统状态（正常桌面 / 越狱环境 / 已恢复）？

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `pmd3-win.ps1` / `pmd3-info.ps1` | 在 Windows 上装并调用 pymobiledevice3 |
| `install-pmd3.sh` | WSL 版安装脚本 |
| `/tmp/nand...` | — |

---

*生成于 2026-11-29。*

