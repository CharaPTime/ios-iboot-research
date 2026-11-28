# QEMU 机器与设备模型

> 由 30 篇原始笔记合并而成；每节标题保留原文件名。

---

<!-- 0x3FA00004是GPIO.md -->
## 0x3FA00004 是 GPIO：`rGPIOCFG(1)`

## 一、查清了

`platform/s5l8940x/include/platform/soc/hwregbase.h:183`：

```c
#define GPIO_BASE_ADDR   (0x3FA00000)
#define PIO_BASE_ADDR    (0x3FB00000)
```

`0x3FA00004` = **GPIO 控制器 + 0x04**，按 `drivers/apple/gpio/include/drivers/apple/gpio.h`：

```c
#define rGPIOCFG(_b, _n)          (*(volatile u32 *)((_b) + 0x000 + (_n) * 4))   // 每脚 4 字节
#define rGPIOINT(_b, _n)          (*(volatile u32 *)((_b) + 0x800 + (_n) * 4))
#define rGPIO_SR_EN(_b)           (*(volatile u32 *)((_b) + 0xC4C))
#define rGPIO_FMI_DIFF_SEL(_b)    (*(volatile u32 *)((_b) + 0xC4C))
#define rGPIO_PINSTRAPS_VALID(_b) (*(volatile u32 *)((_b) + 0xC4C))
#define rGPIO_MISC_CTRL(_b)       (*(volatile u32 *)((_b) + 0xC50))
```

所以 iBoot 当时在读的是 **GPIO 第 1 脚的配置寄存器**，返回 0（我们没实现）。

## 二、GPIO 的位定义（同一头文件）

```c
#define DATA_0        (0 << 0)
#define DATA_1        (1 << 0)
#define CFG_GP_IN     (0 << 1)
#define CFG_GP_OUT    (1 << 1)
#define CFG_INT_LVL_HI (2 << 1)
#define CFG_INT_LVL_LO (3 << 1)
#define CFG_INT_EDG_RIS (4 << 1)
#define CFG_INT_EDG_FAL (5 << 1)
#define CFG_INT_EDG_ANY (6 << 1)
#define CFG_DISABLE    (7 << 1)
```

## 三、这意味着什么

iBoot 的早期初始化会：

1. **配置 GPIO**（写 `rGPIOCFG`）；
2. 读某些脚的输入（`DATA_x` 位），比如板级 strap、按键、电源状态；
3. **读 `PINSTRAPS_VALID`（0xC4C）** 判断"strap 是否有效"；
4. 根据结果决定机型/配置。

我们现在让 GPIO 全部读 0 —— 等于告诉 iBoot"所有脚都是 DATA_0、strap 无效"，
它可能因此走了某个分支然后进入延时/关机。

## 四、下一步：把 GPIO 做成寄存器文件

| 项 | 做法 |
| --- | --- |
| `0x000-0x7FF` | 读写回环（寄存器文件），初值 0 |
| `0x800-0xBFF` | 中断寄存器，读写回环 |
| `0xC48 / 0xC4C / 0xC50` | 返回合理值（例如 `PINSTRAPS_VALID = 1`） |
| 输入脚 | 让读回带 `DATA_1`（表示"高"），有些代码会等它变化 |

## 五、提醒：这可能只是又一个"打地鼠"

从 PMGR → FMI → DSIM → CLCD → GPIO，每补一层就前进一层。
**Apple iBoot 这条线的本质是：要把一台 iPad 2 的所有外设都建模出来，才能跑到镜像加载。**

而在没有真实 NAND 数据 + 签名的情况下，即使跑到那一步也过不去。

## 六、状态

| 项 | 状态 |
| --- | --- |
| 0x3FA00000 身份 | ✅ GPIO |
| GPIO 寄存器布局 | ✅ 已从源码取得 |
| GPIO 模型 | ❌ 未实现（现在读 0） |
| 文档 | 61 篇 |

---

*生成于 2026-11-29。*


---

<!-- CLCD之后的新halt.md -->
## CLCD 之后：iBoot 落在 `0x9FF09BA4` 的自旋

## 一、CLCD 的位条件被满足了

已知的两个等待：

| 等待 | 条件 |
| --- | --- |
| 1 | `tst #2` → 要求 **bit1 置位** |
| 2 | `tst #0x100` → 要求 **bit8 清零** |

一个值就能同时满足：**`0x00000002`**（bit1 置位、bit8 为 0）。

改完之后 CLCD 的访问从 **6,627 次降到 16 次** —— 两个等待都顺利通过。

## 二、但紧接着 iBoot 走进了 halt

```
MMIO 从 7,226 行降到 762 行
最后执行的块：
  0x9ff09b66:  bl   0x9ff091dc
  0x9ff09b76:  tst.w r2, #2
  0x9ff09b7a:  beq  0x9ff09b8e
  ...
  0x9ff09ba0:  bl   0x9ff182ec
  0x9ff09ba4:  b    0x9ff09ba4      ← 自旋（halt）
```

这是一个**新的错误分支**：`0x9ff09b76` 在测某个值的 bit1，不满足就跳到 0x9ff09b8e，最终在 `0x9ff09ba4` 停住。

也就是说：CLCD 的两个等待虽然过了，但**后续某个检查（很可能是面板时序/像素时钟的读数）没通过**。

## 三、当前进度全景

```
BootROM → LLB → iBoot
   ├─ 时钟/PMGR            ✅
   ├─ 内存                 ✅
   ├─ I2C/PMU              ✅（空应答）
   ├─ NAND（假设备）        ✅ 入口注册绕过控制器
   ├─ DSIM（MIPI）          ✅ 状态机通过
   ├─ CLCD（LCD 控制器）     ✅ 位条件通过
   ├─ 面板初始化             🟡 卡在 0x9FF09BA4 的 halt
   ├─ syscfg / 镜像查找      ⬜
   ├─ img3 校验             ⬜
   └─ kernelcache           ⬜
```

## 四、下一步

1. 在 `0x9FF09BA4` 处读寄存器里的字符串指针（之前用过多次的手法），确认 halt 的具体原因；
2. 反汇编 `0x9FF09B20`–`0x9FF09B80`，看 `r2` 是从哪个寄存器读来的（大概率是面板的 PLL/像素时钟状态）；
3. 按需要给那个寄存器补位。

## 五、还差什么（更新）

| # | 缺口 | 状态 |
| --- | --- | --- |
| 1 | DSIM 状态机 | ✅ |
| 2 | CLCD 位条件 | ✅ |
| 3 | **面板初始化（PLL/像素时钟）** | 🟡 当前卡点 |
| 4 | PMU 电压语义 | ⬜ |
| 5 | syscfg / 镜像查找 | ⬜ |
| 6 | img3 签名校验 | ⬜ |
| 7 | 设备树 dtre | ⬜ |
| 8 | kernelcache 加载 | ⬜ |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `qemu-clcd-bits.sh` | CLCD 位条件（0x02） |
| `artifacts/clcd2.log` | 本轮日志 |
| `artifacts/fsm3.log` | DSIM 状态机成功的日志 |

---

*生成于 2026-11-29。*


---

<!-- DSIM生效-CLCD待做.md -->
## DSIM 状态机生效，iBoot 推进到 LCD 控制器（CLCD）

## 一、DSIM 状态机的结果

按"读一次前进一阶段"实现：

| 阶段 | 返回值 | 满足的等待 |
| --- | --- | --- |
| 0 | `0x00000000` | "等某些位清零" |
| 1 | `0x00100000` | "等 bit20 置位" |
| 2+ | `0x00FFFFFF` | "等 0x10F / 0x2F0 / 0x400000 置位" |

写操作时把阶段重置为 0（模拟"重新配置 → 重新等状态"）。

**效果**：DSIM 的访问次数从 **6,497 次降到 60 次**，所有等待都在一两轮内通过。

## 二、iBoot 走到了 LCD 控制器

DSIM 之后，轮询目标变成 **`0x39200050`** —— 依据 `hwregbase.h:109`，`0x39200000` 是 **CLCD（LCD 控制器）**。

```asm
0x9ff024b8:  str  r3, [r1]        ; 写 CLCD
0x9ff024ba:  ldr  r3, [pc, #0x24] ; -> 0x39200050
0x9ff024be:  tst.w r3, #2
0x9ff024c2:  beq  0x9ff024ba       ; 等 bit1 置位
```

加了"CLCD 读返回全 1"的桩之后，这个等待通过，但立刻卡在下一个：

```asm
0x9ff025f0:  ldr.w r4, [pc, #0x2e4]
0x9ff025f4:  ldr   r3, [r4]
0x9ff025f6:  tst.w r3, #0x100
0x9ff025fa:  bne   0x9ff025f0       ; 这次是"等 bit8 清零"
```

**和 DSIM 一样，CLCD 也需要状态机**（有的等待要求置位、有的要求清零），静态全 1 不行。

## 三、当前所处的启动阶段

```
BootROM → LLB → iBoot
   ├─ 时钟/PMGR         ✅
   ├─ 内存              ✅
   ├─ I2C/PMU           ✅（空应答）
   ├─ NAND（假设备）     ✅ 入口注册绕过控制器
   ├─ DSIM（MIPI 显示）  ✅ 状态机通过
   ├─ CLCD（LCD 控制器） 🟡 需要状态机
   ├─ 屏幕输出           ⬜
   ├─ syscfg/镜像查找    ⬜
   ├─ img3 校验          ⬜
   └─ kernelcache        ⬜
```

**iBoot 已经走到了"点亮屏幕"这一步之前** —— 这在没有真实 NAND 的情况下已经是相当深的位置。

## 四、还差什么（更新）

| # | 缺口 | 状态 |
| --- | --- | --- |
| 1 | DSIM 状态机 | ✅ 完成 |
| 2 | **CLCD 状态机** | 🟡 当前卡点（同样是"有的位要 1、有的要 0"） |
| 3 | PMU 电压语义 | ⬜ |
| 4 | syscfg 后续读取 | ⬜ |
| 5 | img3 签名校验 | ⬜ |
| 6 | 设备树 dtre | ⬜ |
| 7 | kernelcache 加载 | ⬜ |

## 五、下一步

把 CLCD 也做成状态机（照 DSIM 的模式）：

- 阶段 0：`0x00000000`（等 bit8 清零）
- 阶段 1：`0x00000002`（等 bit1 置位）
- 阶段 2+：`0x0000FFFF`（其它"置位"类等待）
- 写操作重置阶段

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `qemu-dsim-fsm.sh` / `qemu-dsim-ff2.sh` | DSIM 状态机 |
| `qemu-add-clcd.sh` | CLCD 全 1 桩（待改状态机） |
| `artifacts/fsm3.log` / `clcd.log` | 两轮日志 |
| `resolve-pool2.py` | 解析轮询地址 |

---

*生成于 2026-11-28。*


---

<!-- DSIM需要状态机.md -->
## DSIM 需要"状态机"而不是静态值

## 一、两个互相矛盾的轮询条件（实测）

iBoot 在 DSIM（`0x39500000`）上先后做了两次不同的等待：

### 等待 1：**等某些位清零**

```asm
0x9ff0f69a:  ldr  r3, [pc, #0xd4]      ; -> DSIM base
0x9ff0f69c:  ldr  r3, [r3]
0x9ff0f69e:  tst  r2, r3               ; r2 = (r1<<4) | 0x200
0x9ff0f6a0:  bne  0x9ff0f69a           ; (r2 & status) != 0 就继续等
```

### 等待 2：**等特定位置起**

```asm
0x9ff0f5a0:  ldr  r3, [pc, #0x1cc]     ; -> DSIM base
0x9ff0f5a2:  ldr  r3, [r3]
0x9ff0f5a4:  tst.w r3, #0x100000       ; bit20
0x9ff0f5a8:  beq  0x9ff0f5a0           ; 没置位就继续等
```

### 等待 3：**等 low bits 全部置起**

```asm
0x9ff0f62c:  ldr  r3, [pc, #0x140]     ; -> DSIM base
0x9ff0f62e:  movw r2, #0x10f
0x9ff0f632:  ldr  r3, [r3]
0x9ff0f634:  ands r3, r2
0x9ff0f636:  cmp  r3, r2
0x9ff0f638:  bne  0x9ff0f62c           ; (status & 0x10F) != 0x10F 就继续等
```

## 二、实测结果

| DSIM 返回值 | 结果 |
| --- | --- |
| `0xFFFFFFFF`（全 1） | 卡在等待 1（要求某些位为 0） |
| `0x00000000`（全 0） | 通过等待 1，卡在等待 2（要求 bit20=1） |
| `0x00100000`（bit20） | 通过等待 2，卡在等待 3（要求 0x10F 全置） |

**三个条件无法用同一个静态值同时满足** —— 这说明真实 DSIM 的状态是**随操作阶段变化**的：

```
配置 → 等就绪(清) → 等 PLL(bit20) → 等通道使能(0x10F) → ...
```

## 三、正确做法：小型状态机

`hw/arm/apple_a5.c` 里的 DSIM 模型应该改成：

1. 维护一个 `phase` 计数；
2. 每次**读**时 `phase++`，按阶段返回不同的值：
   - phase 0 → `0x00000000`（等待 1 通过）
   - phase 1 → `0x00100000`（等待 2 通过）
   - phase 2+ → `0x00100FFF`（等待 3 通过）
3. 每次**写**（iBoot 配置 DSIM）时把 phase 重置为 0。

这样每个等待都能"立刻通过"，iBoot 会认为显示已经初始化完成。

## 四、当前进度（方案 B 之后）

| 阶段 | 状态 |
| --- | --- |
| 入口注册假 blockdev | ✅ 生效 |
| NAND 路径 | ✅ 通过（FMI 双地址映射后） |
| DSIM 显示初始化 | 🟡 卡在状态机（三个矛盾条件） |
| 后续（PMU/CLCD/syscfg/img3/DT） | ⬜ |

## 五、还差什么（更新版）

| # | 缺口 | 状态 |
| --- | --- | --- |
| 1 | DSIM 状态机 | 🟡 已定位，待实现（本轮） |
| 2 | CLCD/LCD 面板 | ⬜ |
| 3 | PMU 电压语义 | ⬜ |
| 4 | syscfg 后续读取 | ⬜ |
| 5 | img3 签名校验 | ⬜ |
| 6 | 设备树 dtre | ⬜ |
| 7 | kernelcache 加载 | ⬜ |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `qemu-add-dsim.sh` | DSIM 最小模型（当前返回 0x100000） |
| `artifacts/dsim.log` / `dsim2.log` / `dsim3.log` | 三轮轮询证据 |
| `resolve-pool-395.py` | 解析轮询地址的小工具 |

---

*生成于 2026-11-28。*


---

<!-- FMI基址修正.md -->
## 关键修复：4.3 的 FMI 基址是 0x32000000，不是 0x31200000

## 一、怎么发现的

上一轮以为"设备上下文是 NULL"，gdb 一看并不是：

```
CTX r5=9ff34c58  r2=[r5+16]=32000010
结构体 [r5] 起 20 字：
0x9ff34c58: 0x32000000 0x32000004 0x32000008 0x3200000c
0x9ff34c68: 0x32000010 0x32000020 0x32000030 0x32000034
0x9ff34c78: 0x32000038 0x3200003c 0x32000040 0x32000044
0x9ff34c88: 0x32000048 0x3200004c ...
```

这是一张**寄存器地址表**，基址 **0x32000000** —— 不是我们在 iOS 9 源码 `hwregbase.h` 里看到的 `0x31200000`。

再查 4.3 的设备树：

```
base 0x32000000: 6 次
base 0x31200000: 0 次
```

**4.3 时代的 A5 内存映射里 FMI 就在 0x32000000**（iOS 9 的 `hwregbase.h` 换了地址）。我们之前把 FMI 模型挂在 0x31200000，所以 iBoot 的所有访问都落到 catch-all 上——这也解释了为什么"只碰了 6 个寄存器就没了"。

## 二、改完立刻有反应

```c
// 以设备树为准
static const hwaddr A5_FMI_BASES[4] = { 0x32000000, 0x32100000, 0x32200000, 0x32300000 };
```

重跑：**FMI 访问 6 次 → 18 次**，而且出现了真正的初始化序列：

```
write FMI_CONFIG(0x00)  = 0
write FMI_HW_VERSION(0x30) = 2          // 写只读寄存器（忽略）
write FMI_CONTROL(0x04) = 0x4038
write FMI_INT_PEND(0x0C) = 2
write FMI_CONFIG(0x00)  = 1  -> read 1
write FMI_CONFIG(0x00)  = 5  -> read 5
write FMI_CONFIG(0x00)  = 0xD
write FMI_DATA_SIZE(0x34) = 0
write FMI_INT_EN(0x10)   = 5
write FMI_RANDOMIZER(0x4C) = 1
write FMI_CONTROL(0x04)  = 0x204138
write FMI_CONFIG(0x00)   = 1
```

这是 h2fmi 的 **init 流程**（配置 → 中断使能 → 随机化器 → 控制寄存器），说明驱动这次真的跑起来了。

## 三、还没到发命令

`CMD: 0` —— 还没有 NAND 命令。init 之后它又回到了那个等待循环，说明：

1. init 可能中途 return（某个状态位没满足），或者
2. init 完成了，等待循环在等的是别的设备（不是 NAND）。

下一步只需一次 gdb：在 init 函数返回处断下来看返回值，或者看 `FMI_CONTROL = 0x204138` 之后它在等哪个状态位（我们的 `STATUS` 恒返回 1，可能需要 `INT_PEND` 的特定 bit 才会继续）。

## 四、进度

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指、AIC、chipid、I2C、节拍、PLL、内存 | ✅ |
| **h2fmi 基址修正（0x32000000）** | ✅ **本轮关键修复** |
| h2fmi init 流程 | 🟡 **已开始**（18 次寄存器访问） |
| NAND 命令 / 页面读写 | ⬜ 下一步 |
| UART ×7 | ⚠️ 已映射 |
| 设备树 | ❌ |

## 五、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-gdb-ctx.sh      # 看上下文里的寄存器地址表
python3 /mnt/e/iOS/iboot-build/dt-fmi.py         # 确认设备树里 FMI 基址
bash /mnt/e/iOS/iboot-build/qemu-fmi-base.sh     # 改基址后重跑
```

> 教训：**iOS 9 源码里的 `hwregbase.h` 不能直接当 4.3 的地址表用**。设备树才是每个版本的真值来源——这次的 0x31200000 vs 0x32000000 就是实例。

---

*生成于 2026-11-24。*


---

<!-- I2C状态机卡点.md -->
## 追 NULL 指针的结果：不是 NULL，是 I2C 寄存器；卡在"传输状态机"上

## 一、gdb 现场（在 `0x9ff0929a` 断下）

```
r0=00000080 r1=9fff7f77 r2=00000001 r3=00000100
r4=00000000 r5=ffffffff r6=9ff37264 r7=9fff7f4c
sp=9fff7f30 lr=9ff182cf pc=9ff0929a

栈顶:  0x33200014  0x9ff37330  0x3f106000  0x00000000 ...
```

**关键点：`[sp]` 不是 NULL，而是 `0x33200014` —— I2C0 的 `SMSTA` 寄存器。** 上一条指令是 `ldr r0,[sp]`，下一条 `ldr r3,[r0]` 读的就是它。

所以之前"NULL 轮询"的判断要修正：真正在 0 地址上读的那 1 万多次是**另一处**代码（另一个空指针），而这个死循环是**在等 I2C 的传输状态位**。

反汇编对应的逻辑：

```asm
0x9ff0929c:  ldr r3, [r0]          ; r3 = SMSTA
0x9ff0929e:  tst.w r3, #0x200000   ; 测 bit21（kS5L8940XIICSMSTAmtn）
0x9ff092a2:  beq 0x9ff092ba        ; 没置位 -> 走超时分支
0x9ff092a4:  ...                   ; 置位 -> 成功路径（清 mtn、返回）
```

## 二、试的修法：让 I2C 在事务完成时置 `xen|mtn`

```c
if (val & MTXFIFO_STOP) {
    s->smsta = SMSTA_XEN | SMSTA_MTN;   /* bit27 + bit21 */
}
```

重跑还是停在同一个循环（MMIO 808 行、串口 0 字节）。说明 `platform_irq`/I2C 这条路径要的不止一个 bit —— 它在等的是**完整的状态机**：

- 事务开始时 `SMSTA = xen|mtn`（驱动自己写，用来清 mtn）
- 传输结束后硬件把 `mtn` 置起、`xip` 清掉
- 超时则 `mto`（bit23）置起
- 读路径还要 `MRXFIFO` 的 `EMPTY` 位与 `MCNT` 的计数一致

我们现在是"写 STOP 就立刻完成"，中间缺少 **START→地址→数据→STOP 的状态迁移**，所以驱动判断不了自己处在哪一步。

## 三、要真正修好，需要给 I2C 实现一个最小状态机

```
IDLE → START(写 addr) → TX(data...) → STOP → DONE
IDLE → START(写 addr|1) → 写 READ|STOP|len → 产出 len 个字节 → DONE
```

状态位映射（`aic.h` 同级的 `iic.h` 已给出）：
- `XFSTA` bit28-31 = 状态机状态（0=IDLE），bit0-20 = 计数
- `SMSTA` bit28 = xip（进行中）、bit27 = xen（使能/完成）、bit24 = jam、bit23 = mto（超时）、bit20 = mrf（收到数据）

同时要挂一个**最小的 PMU 从设备**（Dialog D1946），否则读回来的字节是 0，iBoot 会认为 PMU 型号不对。

## 四、另一个待查：1 万多次读地址 0

那是另一条路径（不在 `0x9ff0929c` 这个循环里）。等 I2C 通了之后如果它还在，就说明还有一处空指针解引用——很可能就是"设备结构体没从 DT 里拿到"的那条。

## 五、结论与建议

- 这轮**修正了一个错误判断**：卡点不是"NULL 指针"，而是"I2C 状态机没实现"；
- 下一步工作量明确：I2C 状态机（~150 行）+ 最小 PMU 从设备（~100 行）；
- 或者继续用"打桩"路线（把这段 I2C 等待 patch 掉），但要接受后面还有类似的设备语义要补。

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-gdb-null.sh    # gdb 看栈上的指针
bash /mnt/e/iOS/iboot-build/qemu-i2c-mtn.sh     # 试 mtn 修法 + 重跑
```

产物：`artifacts/mtn.log`、`artifacts/mtn-serial.txt`。

---

*生成于 2026-11-24。*


---

<!-- I2C状态机完成.md -->
## I2C 状态机做出来了：**未打任何补丁的 iBoot 也能走过 I2C 阶段**

## 一、实现的东西

`hw/misc/apple_a5_iic.c` 重写成一个小状态机 + 挂在总线上的迷你 PMU：

```
IDLE ──START(addr, bit0=方向)──> TX（数据字节：第一个是寄存器地址，其后是值）
                              └> RX（写 READ|STOP|len 后产出 len 个字节）
任一阶段写 STOP ──> DONE：SMSTA = xen | mtn，XFSTA 回 idle
```

寄存器语义仍按 `drivers/apple/iic/iic.h`：

| 寄存器 | 行为 |
| --- | --- |
| `MTXFIFO 0x00` | START/STOP/READ 位 + 数据；写事务里自动维护 PMU 寄存器指针 |
| `MRXFIFO 0x04` | 从 RX FIFO 弹出，空时返回 `EMPTY(bit8)` |
| `MCNT 0x08` | `(rx<<8) | tx` |
| `XFSTA 0x0C` | 事务中 `bit28`（active），完成后 0 |
| `SMSTA 0x14` | 事务中 `xen|xip`，完成 `xen|mtn`，收到数据时置 `mrf(bit20)` |
| `VERSION 0x28` | 3 |

PMU：256 字节寄存器文件，写存读回（`0x00/0x01` 预置成非零的"芯片 ID"占位）。

## 二、效果：不再需要打补丁

对照（都是**原始未打补丁的 4.3 iBoot**）：

| 版本 | 卡点 |
| --- | --- |
| 只有 catch-all I2C（最早的版本） | `0x33200014` 轮询 1815 次后超时 |
| 上一版"写 STOP 就完成"的假 I2C | 仍卡在 `0x9ff0929c` 的 SMSTA 位轮询 |
| **本版状态机** | **I2C 阶段通过**，MMIO 从 13,518 行降到 912 行 |

而在此之前，要越过这一步得靠把 `0x9ff092a2` 的 `beq` 改成 `nop`（`iBoot_dtskip.bin`）。现在**不用补丁了**。

## 三、现在唯一剩下的是中断

### 开节拍（AIC timer 生效）

```
最后执行: 0x9ff17c86  b .     ← halt
gdb: r5 = 0x9ff2c11c → 字符串 "platform_irq"
```

**iBoot 在 IRQ 处理函数里 panic。**

### 关掉节拍（对照实验）

```
最后执行: 0x9ff007b4  wfi     ← 正常空闲，等中断
```

无 IRQ 时它能安稳地停到 `wfi`。所以：

- I2C 修好了（真的推进）；
- 剩下的问题**完全隔离在 IRQ 分发**这一块：我们的 AIC 给的中断让 `platform_irq` 认为不合理。

## 四、下一步：把 `platform_irq` 的期望对齐

需要确认三件事（都可用 gdb 直接看）：

1. **中断向量入口**：`0x9ff19740`（`___arm_irq`），断在这里看它跳去哪；
2. **IACK 返回值是否被接受**：我们回 `0x70000`（`kAIC_INT_TMR`），但 iBoot 的 timer handler 可能期望按 CPU 号区分（`0x70000 + cpu`）；
3. **AIC 的 per-CPU 寄存器**：`WHOAMI_Pn(0x5000+n*0x80)`、`TMR_CFG_Pn`、`TMR_ISR_Pn` —— 我们只实现了全局那一组，`aic.c` 在 `AIC_VERSION>=1` 时会用 per-CPU 版本，A5 是 `<1`，但 IRQ 处理里仍可能读 `WHOAMI`。

最快的办法还是那一套：`break *0x9ff19740` → 单步跟到 `platform_irq` 的 panic 分支，看它比较的是哪个寄存器/哪个 bit。

## 五、当前状态

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指 | ✅ |
| AIC TIME_LO/HI | ✅ |
| PMGR scratch（epoch） | ✅ |
| chipid | ✅ |
| **I2C ×3（状态机 + PMU）** | ✅ **新完成**（无补丁通过） |
| UART ×7 | ⚠️ 已映射，未走到输出 |
| **AIC 节拍中断** | 🟡 能送达，但 `platform_irq` panic |
| 设备树 / NAND | ❌ |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-i2c-sm.sh     # 编译状态机版 I2C
bash /mnt/e/iOS/iboot-build/qemu-run-sm.sh     # 开节拍跑（会看到 platform_irq panic）
bash /mnt/e/iOS/iboot-build/qemu-no-tick.sh    # 关节拍对照（会看到 wfi）
bash /mnt/e/iOS/iboot-build/qemu-gdb-halt4.sh  # gdb 抓 panic 现场
```

> 注意：`qemu-no-tick.sh` 会在 `aic_tmr_arm()` 里插一段 `if (1) { timer_del(); return; }` 作为对照开关，下次要做节拍时记得去掉。

---

*生成于 2026-11-24。*


---

<!-- PLL值推进到设备扫描.md -->
## PLL 值按源码算出来之后，iBoot 一路推进到"设备扫描"

这轮是本项目到目前为止**推进最大**的一次：从"卡在时钟初始化除零"一路走到"扫描设备表"。

## 一、按源码公式算出的 PLL 值

`platform/s5l8940x/pmgr/pmgr.c` 里的解码逻辑：

```c
freq = 2 * OSC_FREQ * M / P / (1 << S);
M = (ctl >> 3) & 0x3FF;  P = (ctl >> 14) & 0x3F;  S = ctl & 0x7;
/* 并且要求 ctl & REAL_LOCK 才会退出等待锁的循环 */
```

参数也直接给了（`PMGR_CLK_CFG` 表）：

| PLL | P | M | S | 算出的频率 | CTL 值 |
| --- | --- | --- | --- | --- | --- |
| PLL0 | 6 | 250 | 1 | 1000 MHz | `0xA80187D1` |
| PLL1 | 12 | 425 | 1 | 850 MHz | `0xA8030D49` |
| PLL2 | 14 | 311 | 1 | 533 MHz | `0xA80389B9` |

编码 = `ENABLE(31) | REAL_LOCK(29) | LOAD(27) | P<<14 | M<<3 | S`。

**效果：MMIO 从 113 行暴涨到 12,983 行** —— iBoot 开始真正跑时钟/电源流程。

## 二、接着是两个"状态位"问题

### 1. 时钟门控的 ack 位（`0x9ff17740`）

```asm
ldr  r3, [ip]         ; ip = 0x3F101080
lsrs r3, r3, #4
and  r3, r3, #0xf
cmp  r2, r3           ; r2 = 0xF（期望）
bne  0x9ff1772e       ; 不相等就重试
```

它在等 PMGR+0x1080 这类寄存器的 **bit4-7 = 0xF**（ack）。我们让 `0x3F101000-0x3F102000` 读回 `0xFF` 后，这个循环通过。

### 2. 内存大小（`platform_get_memory_size`）

```c
if ((rPMGR_SCRATCH0 & kPlatformScratchFlagMemoryInfo) != 0)
        memory_size = (rPMGR_SCRATCH13 & 0xffff) * 1024 * 1024;
else
        panic("memory not yet inited\n");
```

真机是 LLB/MIU 初始化后写这两个寄存器。我们预置：

- `SCRATCH0 = 0x10000000 | (1<<2)`（epoch + memory-info 标志）
- `SCRATCH13 = (vendor<<28) | 512`（512 MB）

但 gdb 发现 iBoot 早期把 bit2 清掉了（现场读到 `0x10000001`），所以又把它做成**写时粘滞**（`w |= (1<<2)`）。

**效果：MMIO 再涨到 7,235 行**，`memory not yet inited` 的 panic 消失。

## 三、新卡点：在扫描一张设备表

现在它循环在：

```asm
0x9ff102fc:  mov  r0, fp
0x9ff102fe:  bl   0x9ff18960
0x9ff10306:  ldr  r1, [sp, #4]
0x9ff10308:  rsb  r3, r1, r0
0x9ff1030c:  lsls r2, r3, #3
0x9ff1030e:  rsb  r4, r3, r2
0x9ff10312:  add.w r3, r4, r6
0x9ff10316:  ldr  r3, [r3, #0x4c]     ; 表项 +0x4C
0x9ff10318:  cmp  r3, #0
0x9ff1031a:  beq  0x9ff102fc          ; 为 0 就继续找
```

这就是"遍历设备/驱动表，找到第一个可用的条目"——条目里的回调是 0（没有 NAND，没有块设备），所以它空转。

**换句话说：iBoot 已经走完了时钟、电源、内存信息，现在真的开始找存储设备了。** 这正好是之前 README 预判的"NAND 是最重的一块"。

## 四、进度

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指 | ✅ |
| AIC TIME_LO/HI | ✅ |
| PMGR scratch（epoch + memory-info） | ✅ |
| chipid | ✅ |
| I2C ×3 + PMU 状态机 | ✅ |
| AIC 节拍 + 向量 0x70001 | ✅ |
| UART ×7 | ⚠️ 已映射 |
| **时钟/PLL（源码公式）** | ✅ **本轮完成** |
| **时钟门控 ack / 内存大小** | ✅ **本轮完成** |
| **设备表扫描** | 🟡 **已进入**，等一个可用设备（NAND） |
| NAND / 设备树 | ❌ 下一块 |

## 五、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-pll-values.sh    # PLL 值（MMIO 12983）
bash /mnt/e/iOS/iboot-build/qemu-pmgr-ack.sh      # 门控 ack
bash /mnt/e/iOS/iboot-build/qemu-sticky-mem.sh    # 内存信息 + 粘滞 bit2（MMIO 7235）
bash /mnt/e/iOS/iboot-build/qemu-gdb-scratch.sh   # 看 SCRATCH 实际值
```

---

*生成于 2026-11-24。*


---

<!-- QEMU-AIC与chipid报告.md -->
## AIC 计时器 + chipid：iBoot 走过了时钟初始化，停在一个自旋点

这轮把"轮询的计数器"从猜变成了**按源码实现**，并补齐了 chipid。iBoot 现在能干净地跑过时钟初始化，最后停在一个 `b .` 自旋。

---

## 一、之前那 9160 次轮询，源码里写得很清楚

我最初只是"猜" `0x3F200020/0x3F200028` 是个计数器，加了 10 行特判让它继续跑。查源码后确认这不是猜：

```c
// drivers/apple/aic/include/drivers/aic/aic.h
#define AIC_BASE_ADDR   (0x3F200000)          // platform/s5l8940x/.../hwregbase.h:166
#if AIC_VERSION < 1                            // A5 就是 < 1
#define rAIC_TIME_LO  (*(volatile u_int32_t *)(AIC_BASE_ADDR + 0x0020))
#define rAIC_TIME_HI  (*(volatile u_int32_t *)(AIC_BASE_ADDR + 0x0028))
#endif
```

**`0x3F200020` / `0x3F200028` 就是 Apple AIC 内建的自由运行计数器（TIME_LO / TIME_HI）**，iBoot 用它做延时和超时。顺带说明两件事：

1. 我们机器模型里 AIC 原来映射在 `0x0F200000`（设备树里的低地址），但 iBoot 实际访问的是 **`0x3F200000`**（源码里的高别名）——地址改对了，轮询就不再依赖特判；
2. 同一条线索把另外两个地址也对上了：**`0x3F500000` = CHIPID_BASE_ADDR**（iBoot 读了 5 次），**UART0 = `0x32500000`**（不是设备树里的 `0x02500000`）。

## 二、这轮改了什么

| 改动 | 依据 |
| --- | --- |
| AIC 增加 `TIME_LO(0x20)`/`TIME_HI(0x28)`，用 QEMU 虚拟时钟按 **24 MHz** 递增 | `aic.h:55-56` + `AIC_TIMER_HZ` 量级 |
| AIC 基址 `0x0F200000` → **`0x3F200000`** | `hwregbase.h:166` |
| UART0 基址 `0x02500000` → **`0x32500000`** | `hwregbase.h:54` |
| catch-all 里补 **chipid**：`+0x00` CFG_FUSE0 = `0x00000007`（生产+安全+Darwin 域）、`+0x10` ECIDLO、`+0x14` ECIDHI = `0x4400`（revision 0x21） | `chipid.h:17-23`、`chipid.c:67-120` |
| 删掉上一轮的 timer 特判 | 已由 AIC 正式提供 |

## 三、现在的执行轨迹

加完 AIC 计时器后（已无特判），8 秒内 MMIO 从 13,770 行降到 **113 行**，序列是：

```
read/write 3fa00040/48/64/70/74/288/28c/290    ← 时钟分频/配置（写入值 0x1e = 30）
write      3f10100c                            ← PMGR
write      3f106000 = 1                        ← PMGR 锁/使能
read       3f500000                            ← CHIPID（现在返回 0x7）
write      3f10302c = 0 / 3f103024 = 1 / 3f103020 = 0x80000000 / 3f10302c = 4
write      3f103020 = 0
read AIC  TIME_LO/HI                           ← 真正的延时读（0x1a788a ≈ 72 ms @24MHz）
```

然后用 `-d in_asm` 看最后执行到哪：

```
0x9ff01310:  ldr r2,[pc,#0x14] ; mov.w r3,#0x80000000 ; str r3,[r2]
0x9ff01318:  movs r3,#4 ; str r3,[r1] ; str r0,[r2] ; bx lr
...
0x9ff17c86:  e7fe   b 0x9ff17c86      ← 自旋，永不退出
```

**iBoot 执行了约 4700 个翻译块，做完时钟/PMGR 初始化，然后进入 `0x9ff17c86` 的死循环。**

## 四、这个死循环是什么

`b .` 在 iBoot 里是两种东西之一：

1. `panic()` 的最后一句（打印后停机）；
2. `platform_not_supported()` / 某个 `for(;;);` 的兜底。

要确认得知道 4.3 这个地址的函数名——我们手上的 235 个符号是 **9.0** 的，地址不能直接套用。不过可以给两个高概率判断：

- 时钟初始化之后 iBoot 的下一步是 **NAND/镜像容器**（要读 LLB 之后的 iBoot、DeviceTree、logo）；我们完全没有 NAND，读必然失败；
- 4.3 的 iBoot 在找不到可启动镜像时，走的是"打印错误 + 停机"，而不是重启，这和我们看到的一致（MMIO 完全停止，没有复位）。

所以**下一步的瓶颈不是时钟，而是存储**：要么实现 NAND（工作量大），要么用 4.3 的 `patch_iboot.py` 思路把容器读取打桩（你目录里已经有现成的两个 patch 脚本 + `iBoot_patched.bin`）。

## 五、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-real-aic.sh    # AIC 计时器 + 地址修正
bash /mnt/e/iOS/iboot-build/qemu-add-chipid.sh  # chipid
bash /mnt/e/iOS/iboot-build/qemu-run-iboot.sh   # MMIO 轨迹
bash /mnt/e/iOS/iboot-build/qemu-inasm.sh       # 看最后执行到哪（-d in_asm）
```

产物：`artifacts/iboot-unimp.log`、`artifacts/iboot-inasm.log`。

## 六、下一步三选一

| 选项 | 工作量 | 收益 |
| --- | --- | --- |
| A. 跑 `iBoot_patched.bin`（跳过容器读取），看它能不能走到显示/串口 | 小（现成的镜像） | 最快看到"有没有输出" |
| B. 实现 NAND 最小模型（只支持读 image table） | 大 | 真正解决瓶颈 |
| C. 先给 AIC/PMGR 补语义（中断、门控读回） | 中 | 为后面内核阶段铺路 |

我建议先 **A**：你目录里已经有 `iBoot_patched.bin`（两处容器读取被替换成 `movs r0,#0; bx lr`），直接换镜像跑一次，就能知道"没有 NAND 时 iBoot 到底能不能走到 UI/串口"——这一步几乎零成本，却能决定后面是补 NAND 还是补显示。

---

*生成于 2026-11-24。*


---

<!-- QEMU-AIC节拍与platform_irq.md -->
## AIC 节拍中断：第一拍打通了，但 iBoot 在 `platform_irq` 里 panic

## 一、实现的内容

按 `drivers/apple/aic/include/drivers/aic/aic.h`（AIC_VERSION < 1，A5）补了：

| 寄存器 | 地址 | 实现 |
| --- | --- | --- |
| `rAIC_GLB_CFG` | 0x0010 | 存 IEN 位，只有置位才允许 CPU 收 IRQ |
| `rAIC_WHOAMI` | 0x2000 | 返回 0（cpu0） |
| `rAIC_IACK` | 0x2004 | 有 pending 时返回 `0x70000`（`kAIC_INT_TMR`）并清 pending |
| `rAIC_TMR_CFG` | 0x2010 | bit0=EN，写入后按 `TMR_CNT` 装载 QEMU 定时器 |
| `rAIC_TMR_CNT` | 0x2014 | 倒计数初值；到期时间 = count / 24 MHz |
| `rAIC_TMR_ISR` | 0x2018 | bit0 = PCT（周期到），IACK 时清 |
| `rAIC_TMR_ST_SET/CLR` | 0x201C/0x2020 | CLR 清 pending（驱动用它 ack 软件定时器） |

到期回调 `aic_tmr_expire()` 置 pending + ISR.PCT → `aic_update()` 拉高 CPU 的 IRQ 线。

## 二、结果：中断确实进去了，但立刻 panic

跑 `iBoot_dtskip.bin`（跳过 NULL 轮询的那版）：

```
timer expired 次数: 1
IACK -> 0x70000 次数: 1
最后执行: 0x9ff17c86  b .        ← 又是 halt
```

用 gdb 在 halt 处断下，读寄存器里的字符串指针：

```
HALT r0=1  r5=9ff2c11c  lr=9ff18181
0x9ff2c11c: "platform_irq"
```

**panic 发生在 `platform_irq`（IRQ 异常处理入口）里。** 也就是说：中断通路（AIC → CPU IRQ → 异常向量 → 分发）**是通的**，但我们的中断让 iBoot 的异常处理器认为"这个中断不合理"。

## 三、最可能的原因

`platform_irq` 里大致做这些事（源码 `platform/s5l8940x/init.c` 的 IRQ 处理 + `aic.c:238-250`）：

```c
uint32_t vector = _aic_read_reg(&rAIC_IACK);
if (vector == 0) {
    /* 只有确实有 pending 源时才认为是 bug */
    panic("IACK=0 but sources are pending\n");
}
... 按 vector 分发到已注册的 handler ...
```

两种不匹配：

1. **中断来得太早**：我们是在 iBoot 写 `TMR_CNT` 时就启动了定时器，而它注册"定时器 handler"可能更晚。第一拍落下时 handler 还没注册 → 分发失败 → panic。
2. **AIC 状态不完整**：iBoot 的 EIR（外部中断路由）掩码、IPI 掩码、`SMSTA/TMR_ST` 语义我们都没实现，`platform_irq` 在确认"这个中断是否被允许"时读到的全 0，判定为非法中断。

## 四、下一步的三条修法（按成本排序）

1. **把第一拍推迟**：`aic_tmr_arm()` 里给首次到期加一个固定延迟（比如 5 ms，而不是 count/24MHz），等 iBoot 把初始化跑完、handler 注册好；同时让定时器**自动重装**（到期后按 `TMR_CNT` 再装一次），否则只跳一拍调度就停。
2. **补 EIR 掩码语义**：`rAIC_EIR_MASK_SET/CLR`（0x4100/0x4180）和 `rAIC_EIR_SW_SET/CLR`（0x4000/0x4080）——至少让"被 mask 的源不产生 pending"。
3. **用 gdb 直接看 panic 的那一行**：在 `platform_irq`（0x9ff2c11c 附近）下断点，单步看它是因为哪个分支跳进 panic 的。这是最快定位的办法，和上一轮定位 `miu_init: Epoch Mismatch` 的方法完全一样。

## 五、进度

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指 | ✅ |
| AIC 计时器 TIME_LO/HI | ✅ |
| PMGR scratch（epoch） | ✅ |
| chipid | ✅ |
| I2C ×3 | ✅ |
| UART ×7 | ⚠️ 已映射 |
| **AIC 节拍中断** | 🟡 **第一拍已送达、IACK 已读**，但 `platform_irq` panic |
| 设备树 / NAND | ❌ 待实现或打桩 |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-aic-tick.sh        # 编译带节拍的 AIC
bash /mnt/e/iOS/iboot-build/qemu-run-tick.sh        # 跑，统计 timer expired / IACK
bash /mnt/e/iOS/iboot-build/qemu-gdb-halt3.sh       # gdb 抓 panic 现场
python3 /mnt/e/iOS/iboot-build/qemu-panic3-strings.py  # 解码字符串
```

产物：`artifacts/tick.log`、`artifacts/iBoot_dtskip.bin`。

---

*生成于 2026-11-24。*


---

<!-- QEMU-I2C实现与设备树缺失.md -->
## I2C 通了：iBoot 走出了 I2C 阶段，现在卡在"设备指针是 NULL"

## 一、实现的最小 I2C

新设备 `hw/misc/apple_a5_iic.c`，三个实例挂在 `0x33200000 / 0x33300000 / 0x33400000`（源码 `hwregbase.h:72-74`）。寄存器语义完全按 `drivers/apple/iic/iic.c` 的两条路径来：

```c
/* 写路径 iic_write() */
rSMSTA = xen | mtn;
rMTXFIFO = WRITE | START | (addr & ~1);
... 每个字节 ...; 最后一个字节 |= STOP;
SPIN_W_TMO_WHILE(!(rSMSTA & xen));     // 等 xen
if (rSMSTA & mtn) { ... }              // NAK 检查

/* 读路径 */
rMTXFIFO = START | (addr | 1);
rMTXFIFO = READ | STOP | len;
while ((dat = rMRXFIFO) & EMPTY) { ... }   // 等数据
```

模型做法：**写 STOP 时立刻把 `SMSTA` 置成 `xen`（无 `mtn`）**，读请求时让 `MRXFIFO` 返回一个数据字节（`EMPTY` 位清零）；`XFSTA` 恒为 idle，`VERSION` 返回 3。

## 二、效果：I2C 轮询彻底消失

| 指标 | 加 I2C 前 | 加 I2C 后 |
| --- | --- | --- |
| MMIO 行数（8 秒） | 13,518 | **811** |
| `0x33200014`（SMSTA）轮询 | 1,815 次 | **0 次** |
| 卡点 | I2C 等超时 | 新的轮询（见下） |

也就是说 iBoot 顺利走完了 I2C/PMU 探测，进入下一阶段（时钟重新配置：`0x3FA00280/284 = 0x230` 等写入）。

## 三、新卡点：通过 NULL 指针轮询

`-d in_asm` 的最后几个翻译块：

```asm
0x9ff0929a:  ldr r0, [sp]      ; r0 = 某个指针
0x9ff0929c:  ldr r3, [r0]      ; 读它指向的寄存器
0x9ff0929e:  tst.w r3, #0x200000   ; 测 bit21
0x9ff092a2:  beq 0x9ff092ba
...循环...
```

而 MMIO 日志里 **451 次读地址 0** —— 说明 `r0` 是 **NULL**：iBoot 拿一个空指针当设备寄存器基址在轮询 bit21，永远等不到。

**这是"设备查找失败"的典型表现**：某个设备（UART 或 I2C 或 PMU）的实例指针没被初始化，因为查找它需要**设备树**——而我们**根本没有提供设备树**。iBoot 的 `uart_init()` / `i2c_init()` 都是"从 DT 里找 compatible 节点 → 拿到 reg 基址 → 填全局指针"，找不到就留 NULL。

## 四、下一步：把设备树喂进去

我们手上已经有现成的设备树：

```
E:\iOS\ipad2-4.3\out\DeviceTree.dec      59,776 字节（Apple 私有 dtre 格式）
```

需要做的：

1. **确定 iBoot 期望 DT 在哪个地址**。真机上 LLB 把 DT 读进 RAM 并在某个固定位置/全局变量里留下指针；iBoot 4.3 的入口附近会读它。定位方法：在 `0x9ff0929c` 断下来，看 `[sp]` 的上级来源（哪个全局变量），或者直接在 iBoot 里找 DT 魔数 `dtre` 的引用。
2. 用 `-device loader,file=DeviceTree.dec,addr=<那个地址>` 预置；
3. 重新跑，观察那些 NULL 轮询是否消失、`debug-uarts` 是否找到串口。

如果 DT 地址一时找不到，还有个更快的替代方案：**直接在 0x0 附近放一份"假设备树"或者干脆在 iBoot 里 patch 掉这条轮询**（等价于你 `patch_iboot.py` 的做法），先看后面还有什么。

## 五、当前状态总结

| 阶段 | 状态 |
| --- | --- |
| CPU / RAM / 取指执行 | ✅ |
| AIC 计时器（TIME_LO/HI） | ✅ 按源码实现 |
| PMGR scratch（epoch 校验） | ✅ 预置 0x10 |
| chipid（fuse/revision） | ✅ 返回 0x7 / rev 0x21 |
| I2C 控制器 ×3 | ✅ 最小模型，轮询已满足 |
| UART ×7 | ⚠️ 已映射，但 iBoot 还没走到输出 |
| **设备树** | ❌ **缺失 → 设备查找返回 NULL，当前卡点** |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-add-i2c.sh     # 编译最小 I2C
bash /mnt/e/iOS/iboot-build/qemu-epoch-0x10.sh  # 跑
bash /mnt/e/iOS/iboot-build/qemu-inasm2.sh      # 看最后执行块（会发现 NULL 轮询）
```

产物：`artifacts/epoch-mmio.log`（811 行）、`artifacts/i2c-inasm.log`。

---

*生成于 2026-11-24。*


---

<!-- QEMU-UART全映射与I2C寄存器表.md -->
## UART 全映射：没出字，但把下一个设备（I2C/PMU）的寄存器表挖出来了

## 一、这轮做了什么

按源码 `hwregbase.h:54-67` 把 UART 模型映射到**全部 7 个串口**（`0x32500000` + n×0x100000，IRQ 21..27），只有 UART0 接 `-serial`：

- `hw/char/apple_a5_uart.c`：加 `console` 属性，只有 `console=true` 的实例才 `qemu_chr_fe_init(serial_hd(0))`（否则 6 个实例抢同一个后端会冲突）；
- `hw/arm/apple_a5.c`：循环创建 7 个 UART，各接一个 AIC 中断。

## 二、结果：串口仍然是空白

| 指标 | 上轮（1 个 UART） | 这轮（7 个 UART） |
| --- | --- | --- |
| MMIO 行数 | 13,485 | 13,518 |
| 串口字节 | 1 | 1（`0x03`） |
| 卡点 | `0x33200014` 轮询 | 同一处 |

访问分布几乎没变：

```
11293  read 0              ← 读 0 地址（空指针表？）
 1815  read 33200014       ← I2C 状态机寄存器 SMSTA
   23  read 33200000       ← I2C MTXFIFO
   13  read 33200004       ← I2C MRXFIFO
    8  read 3f101098/84/80
   40  read 3fa002b4/ac/84
```

**结论：iBoot 根本没走到串口输出，它卡在 I2C/PMU 初始化**（`0x33200014` 轮询 1815 次，配合 AIC 计时器超时重试）。UART 全映射这个动作本身没错，只是顺序上还轮不到它。

## 三、顺手把 I2C 的寄存器表从源码挖出来了

```c
// drivers/apple/iic/iic.h:18-26
#define IIC_BASE_ADDR   0x33200000      // hwregbase.h:72
#define IIC_SPACING     0x00100000      // 三个控制器：0x332/0x333/0x334
#define rMTXFIFO(_i)  (IIC_BASE_ADDR + i*SPACING + 0x00)   // 发送 FIFO
#define rMRXFIFO(_i)  (IIC_BASE_ADDR + i*SPACING + 0x04)   // 接收 FIFO
#define rMCNT(_i)     (... + 0x08)                          // 收发计数
#define rXFSTA(_i)    (... + 0x0C)                          // 传输状态
#define rSMSTA(_i)    (... + 0x14)                          // ← 我们轮询的正是这个
#define rIMASK(_i)    (... + 0x18)
#define rCTL(_i)      (... + 0x1C)
#define rVERSION(_i)  (... + 0x28)
#define rFILTER(_i)   (... + 0x38)
```

关键位定义（同文件 28-52 行）：

| 寄存器 | 位 | 含义 |
| --- | --- | --- |
| `MTXFIFO` 写 | bit10 | 读/写方向（1=读） |
| | bit9 | **STOP** |
| | bit8 | **START** |
| | bit0-7 | 数据字节 |
| `MRXFIFO` 读 | bit8 | FIFO 空 |
| `XFSTA` | bit28-31 | 状态机状态（0=IDLE） |
| `SMSTA` | bit28 | xip（传输进行中） |
| | bit27 | xen（使能） |
| | bit24 | jam（总线仲裁丢失） |
| | bit23 | **mto（超时）** |
| | bit20 | mrf（收到数据） |

iBoot 轮询 `SMSTA` 大概率是在等 `xip` 清掉 / `mto` 置位——我们返回 0（既不是"进行中"也不是"超时"），它就永远等下去，只能靠自己的超时逻辑退出。

## 四、下一步：最小 I2C + PMU 模型

实现要点（按依赖顺序）：

1. **控制器**（`hw/i2c/apple_a5_iic.c`，新文件）：
   - `MTXFIFO` 写入时按 `START/STOP/方向` 位拼事务；
   - `SMSTA` 在事务完成后返回 `xen`（bit27）且 `xip=0`、不含 `mto`；
   - 读事务把从设备返回的字节放进 `MRXFIFO`（bit8 空标志按实际设置）；
   - `XFSTA`/`MCNT` 返回与事务一致的计数。
2. **PMU 从设备**（Dialog D1946，`drivers/dialog/pmu/power.c` 里有寄存器用法）：
   - 先只实现"能应答"：写寄存器存起来，读寄存器返回最后写入值；
   - 关键寄存器（芯片 ID、电压设定）给合理常量，否则 iBoot 会认为 PMU 不对。
3. 迭代方式不变：`-d unimp` 看访问顺序 + `gdb` 在等待点断下来看它期待的位。

预期：I2C 通了之后，iBoot 会继续做电源/电压配置，然后才会初始化显示和 `debug-uarts` 里真正的那个串口。

## 五、另一个待查线索

**11,293 次读地址 0** 很反常。两种可能：

- iBoot 在读一个"空指针表"（比如某个设备指针没初始化，解引用 NULL）；
- 或者它在读 0 地址的设备树/向量表（我们的 catch-all 在 0 处是 IO，返回 0）。

这个数字远大于 I2C 轮询（1815），说明有一条更热的循环。等 I2C 通了再看它是否消失；如果仍在，就说明还有一块更基础的设备没实现。

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-all-uarts.sh        # 7 个 UART + 重编
bash /mnt/e/iOS/iboot-build/qemu-epoch-0x10.sh       # 跑（注意脚本末尾会被 timeout 的 124 打断）
bash /mnt/e/iOS/iboot-build/analyze-epoch-log.sh     # 统计
```

产物：`artifacts/epoch-mmio.log`、`artifacts/epoch-serial.txt`。

---

*生成于 2026-11-24。*


---

<!-- QEMU-epoch修复与I2C线索.md -->
## 选项 A 的结果：patched 镜像没救场，但用 gdb 挖出了真正的 panic —— 修完 iBoot 活了过来

## 一、patched 镜像：卡在同一处

`qemu-a5/iBoot_patched.bin`（容器读取被 `movs r0,#0; bx lr` 打桩）和 `iBoot_patched2.bin`（再加 `'krnl'` 查询桩）都在 `0x9ff17c86` 的 `b .` 停下，MMIO 与未打桩版本完全一样。

**结论：卡点不在容器读取，在更早的初始化里。**

## 二、用 gdb 定位 panic

```bash
gdb-multiarch -q -batch -x halt.gdb     # QEMU -S -gdb tcp::12345
(gdb) break *0x9ff17c78
(gdb) continue
r0=1  r5=9ff30c08  lr=9ff18181 ...
```

`r5 = 0x9ff30c08` 指向 `.rodata` 里的一个字符串 —— 读出来是 **`miu_init`**，旁边还有 **`panic: `** 和 **`miu_init: Epoch Mismatch\n`**。

再顺着字符串引用找到真正的比较点（4.3 镜像，`0x9ff17578`）：

```asm
ldr r3, [pc, #24]      ; -> 0x3F106000   (PMGR_SCRATCH0)
ldr r4, [r3]           ; r4 = SCRATCH0
bl  0x1db8c            ; r0 = platform_get_security_epoch()
cmp.w r0, r4, lsr #24  ; epoch  vs  SCRATCH0>>24
beq 0x17592            ; 相等则继续
ldr r0, = "miu_init" ; ldr r1, = "Epoch Mismatch"
bl  0x180cc            ; panic()
```

这段和泄漏源码 **一字不差**：

```c
// platform/s5l8940x/miu/miu.c:182-195
rPMGR_SCRATCH0 |= (platform_get_security_epoch()) << 24;
if ((rPMGR_SCRATCH0 >> 24) != platform_get_security_epoch()) {
        panic("miu_init: Epoch Mismatch\n");
}
```

**4.3 的固件和 iOS 9 的源码在这条路径上完全一致** —— 这是这份泄漏代码真实性最硬的一次交叉验证。

## 三、根因与修复

在比较处下断点，拿到实际值：

```
EPOCH r0=00000010   SCRATCH0(r4)=11000001   (r4>>24 = 0x11)
```

- iBoot 算出的 epoch 是 **0x10**；
- SCRATCH0 的高字节是 **0x11**（我上一轮按 img3 的 SEPO 猜的），而且低字节还被写成了 1。

真实流程里 **SCRATCH0 的 epoch 是上一级（LLB）写进去的**，我们跳过了 LLB 直接跑 iBoot，所以没人写它。修法：

```c
/* 跳过 LLB，机器初始化时预置 SCRATCH0 的高字节 = 0x10（实测值） */
static uint32_t a5_pmgr_scratch[8] = { [0] = 0x10000000u };
```

## 四、修完之后：iBoot 真的活了

同一镜像、同样 8 秒：

| | 修之前 | 修之后 |
| --- | --- | --- |
| MMIO 行数 | 113 | **13,485** |
| 最后位置 | `0x9ff17c86` 自旋 | 仍在跑（超时被 kill） |
| 串口 | 0 字节 | 1 字节（`0x03`，还不足以判断） |

访问分布（这是下一步的设备清单）：

```
11179  read 0             ← 读 0 地址（疑似空指针表/NULL 读）
 1805  read 33200014      ← 0x33200000 区：疑似 I2C，读状态位轮询
   40  read 3fa002b4/ac/84  ← 时钟
    8  read 3f101098/84/80  ← PMGR
    7  read 3fa00290/8c/88/74/70/64/48/40
    7  read 32b00004 / 32a00004 / 32900004 / 32800004 / 32700004 / 32600004
                              ← 逐个探测 UART 寄存器（offset 4 = 状态/LSR）
```

两条关键线索：

1. **`0x33200000` 区**：1805 次读 `+0x14` → 典型的"I2C 事务等状态位"轮询；这个区在 A5 上是 I2C 控制器。iBoot 到这里开始**通过 I2C 和 PMU（Dialog D1946）对话**（设电压/上电时序），我们没有 I2C 模型，所以它一直等到超时，再读 AIC 计时器判断超时，然后重试。
2. **`0x32500000`–`0x32B00000` 全部 UART**：iBoot 在探测所有串口（`debug-uarts` 的逻辑），每个都读 `+0x04`。我们的 UART 只映射了 `0x32500000`，其余几个落到 catch-all —— 这解释了为什么串口没有输出：它可能选中的是别的 UART。

## 五、下一步（明确的设备清单）

| 优先级 | 设备 | 依据 | 工作 |
| --- | --- | --- | --- |
| 1 | **I2C @ 0x33200000**（+ 0x33300000 / 0x33400000 / 0x32000000） | 1805 次轮询 `+0x14` | 实现控制器状态机 + 挂一个 PMU 从设备（Dialog D1946） |
| 2 | **UART ×6**（0x325..0x32B） | 每个都读 `+0x04` | 把 UART 模型映射到全部 6 个基址 |
| 3 | **PMU/DWI** | I2C 通了之后必然访问 | 电压/上电时序寄存器 |

其中 **UART 全映射是零成本的**（改一行机器代码），我建议下一次先做这个 —— 万一是 UART 选错窗口，串口可能立刻出字。

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-run-patched.sh   # 先确认 patched 镜像也卡同一处
bash /mnt/e/iOS/iboot-build/qemu-gdb-halt.sh      # gdb 定位 panic
bash /mnt/e/iOS/iboot-build/qemu-gdb-epoch.sh     # 读 epoch / SCRATCH0 实际值
bash /mnt/e/iOS/iboot-build/qemu-epoch-0x10.sh    # 预置 epoch 后重跑
bash /mnt/e/iOS/iboot-build/analyze-epoch-log.sh  # 结果统计
```

产物：`artifacts/epoch-mmio.log`（13,485 行）、`artifacts/epoch-serial.txt`、`artifacts/patched1.log`。

---

*生成于 2026-11-24。*


---

<!-- QEMU-wfi与AIC中断.md -->
## 跳过设备树等待之后：iBoot 进入了 `wfi` 空闲循环 —— 它现在等的是中断

## 一、先确认 DT 是怎么来的

查了 9.0 源码的 `lib/devicetree/devicetree.c`：`dt_init()` 只是把内部状态清零，**DT 不是从上级传指针进来的**，而是 iBoot 自己从固件分区把 `dtre` 镜像读出来再 `load_and_set_device_tree()`。

而我们扫过 4.3 的整个镜像，**没有任何 `dtre` 魔数** —— 印证了这一点：DT 是外部数据，由 NAND 里的镜像表提供。

所以刚才那个 NULL 轮询（`ldr r0,[sp]; ldr r3,[r0]; tst r3,#0x200000`）是"设备指针没查到时"的自然结果，根因就是**没有 NAND、没有设备树**，和 README 里"iBoot 要活下来需要 NAND/AES/时钟"的判断一致。

## 二、实验：把那条轮询跳过

用最小补丁（把 `0x9ff092a2` 的 `beq` 改成 `nop`）绕开 NULL 轮询，看它还能走多远：

```
patch 0x9ff092a2: 0ad0 -> 00bf     (beq -> nop)
```

结果：

- MMIO 918 行（比不补丁的 811 行还多一点，说明确实往下走了）
- 最后停在：

```asm
0x9ff18a08:  bl 0x9ff2bb70
0x9ff2bb70:  push {r7, lr}
0x9ff2bb74:  blx 0x9ff007b4
0x9ff007b4:  wfi                    ← 等待中断
```

**`wfi` = 空闲。iBoot 不再死等设备，而是进入了"等中断"的正常空闲循环**（对应源码里 `arch_cpu_idle()` / task 调度的 `wfi`）。

## 三、这意味着什么

卡点从"缺设备"变成了"缺中断"。iBoot 的系统节拍（tick）来自 **AIC 内建的定时器**（源码 `aic.h` 里 `rAIC_TMR_CFG(0x2010)` / `rAIC_TMR_CNT(0x2014)` / `rAIC_TMR_ST_SET(0x201C)`，中断向量 `kAIC_INT_TMR = 0x70000`）。

我们的 AIC 模型目前只实现了 TIME_LO/HI，**没有实现定时器比较与中断触发**，所以 CPU 永远收不到 IRQ，就停在 `wfi`。

## 四、下一步：给 AIC 加"节拍中断"

具体做法（都在 `hw/intc/apple_a5_aic.c` 里）：

1. 用 QEMU 的 `timer_new_ns()` 建一个 1 ms 周期定时器；
2. 到点把 `pending` 里"定时器向量"（对应 `kAIC_INT_TMR`）置位，并调用 `aic_update()` → 拉高 CPU 的 IRQ 线；
3. 实现 `rAIC_TMR_CFG(0x2010)` / `rAIC_TMR_CNT(0x2014)` / `TMR_ISR(0x2018)` / `TMR_ST_SET/CLR(0x201C/0x2020)` 的读写语义；
4. 实现 `rAIC_WHOAMI(0x2000)` 返回 CPU 号、`rAIC_IACK(0x2004)` 返回当前最高优先级中断并清 pending（iBoot 的异常处理会读它）；
5. 验证：`wfi` 之后应该能看到中断处理、`task` 调度开始跑，MMIO 序列继续前进。

预期下一步的卡点会回到"设备树/NAND"——因为节拍跑起来后，iBoot 会继续尝试找启动镜像。但那时我们已经证明**中断通路是通的**，这是内核阶段（XNU）的前提。

## 五、当前进度

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指执行 | ✅ |
| AIC 计时器 TIME_LO/HI | ✅ |
| PMGR scratch（epoch 校验） | ✅ |
| chipid | ✅ |
| I2C ×3 | ✅ 最小模型 |
| UART ×7 | ⚠️ 已映射，未走到输出 |
| **AIC 节拍中断** | ❌ **新卡点（`wfi` 等中断）** |
| 设备树 / NAND | ❌ 需要实现或打桩 |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-skip-dt-poll.sh   # 打补丁并跑
bash /mnt/e/iOS/iboot-build/analyze-dtskip.sh      # 看结果（最后是 wfi）
```

产物：`artifacts/iBoot_dtskip.bin`、`artifacts/dtskip.log`、`artifacts/dtskip-serial.txt`。

---

*生成于 2026-11-24。*


---

<!-- QEMU运行iBoot报告.md -->
## 在 QEMU 里跑起真机 iBoot：第一次执行成功

目标：把你 `qemu-a5` 里的三个设备模型接进 QEMU，加载解密后的真机 iBoot，让它真的开始执行。
结果：**成功了** —— iBoot 跑过了复位入口、时钟初始化的等待循环，开始访问 PMGR/时钟门控寄存器。

---

## 一、构建过程（踩了 6 个坑，全部记录）

| # | 问题 | 原因 | 解决 |
| --- | --- | --- | --- |
| 1 | `configure: /bin/sh^M: bad interpreter` | qemu-ios 是 Windows 检出，全树 CRLF | 全树 `sed 's/\r$//'`（只处理文本） |
| 2 | `undefined symbol ARM_V7MP` | QEMU 8.2 的 `target/arm/Kconfig` 只有 `ARM`/`AARCH64`，没有 CPU 型号符号 | Kconfig 里去掉 `select ARM_V7MP`，只留 `select PL310` |
| 3 | `libvhost-user` 找不到 `standard-headers/linux/virtio_config.h` | qemu-ios 树里 subproject 文件残缺 | 放弃 qemu-ios，改用**官方 QEMU 8.2.0** tarball |
| 4 | `libvduse/atomic.h: expected identifier before '.'` | 该文件是 LFS 指针/残缺 | 同上，官方 tarball 干净 |
| 5 | `apple_a5_uart.c: 'error_abort' undeclared` | 少了 `qapi/error.h` | 三个设备文件补 include |
| 6 | `cpu.h included from common code` | `hw/intc`、`hw/char` 里引了 `target/arm/cpu.h`（目标相关代码不能进 common） | 从 char/intc 两个文件移除该 include |
| 7 | `RAMBlock "a5.ram" already registered` | machine 自建 RAM 与 `default_ram_id` 同名 | 删掉 `default_ram_id`，RAMBlock 改名 `a5.ram.0` |

构建结果：

```
$ ./qemu-system-arm -M help | grep ipad
ipad2                Apple A5 / iPad 2 (skeleton)
```

QEMU 在 WSL：`~/qemu-8.2.0/build/qemu-system-arm`（86 MB）。

## 二、第一次运行（未加任何设备）

用 4.3 的解密镜像（`iBoot-1072.59`，229,376 字节，加载到 `0x9FF00000`，入口 `0x9FF00040`）：

```bash
timeout 8 qemu-system-arm -M ipad2 -m 512 \
  -device loader,file=out/iBoot.bin,addr=0x9FF00000,force-raw=on \
  -device loader,addr=0x9ff00040,cpu-num=0 \
  -serial file:serial.txt -d unimp,guest_errors -D unimp.log
```

8 秒内 13,770 行 MMIO 日志，统计如下：

```
9160 read  3f200028
4580 read  3f200020        ← 死循环轮询计数器
   3 read  3f500000
   1 write 3f1012ac ... 递减到 3f10124c  ← 一串时钟门控寄存器写入
```

**结论：iBoot 在跑，而且卡在等一个 32 位计数器（`0x3F200020`/`0x3F200028`）**——我们没有任何设备，读回 0，所以永远等。

## 三、加一个 10 行的计时器桩，iBoot 就走了下去

在 catch-all 里对这两个地址返回虚拟时钟推导的递增值（1 tick = 1 µs）：

```c
if (off == 0x3F200020) return ticks & 0xffffffff;
if (off == 0x3F200028) return (ticks >> 32) & 0xffffffff;
```

再次运行，8 秒内只剩 **117 行** MMIO（说明不再死循环），访问序列变成：

```
read/write 3fa00040/48/64/70/74/288/28c/290    ← 0x3FA00000 一带，PMGR/时钟寄存器
write      3f10302c / 3f103020                 ← 时钟门控
write/read 3f10100c                            ← PMGR 另一组
write/read 3f106000
read       3f500000                            ← 疑似 UART / 某个状态寄存器
```

**这是一条真实的启动路径**：复位 → 建立栈/CPU 初始化 → 时钟初始化（写门控、轮询计数器确认频率）→ 访问 PMGR → 然后停在新的一步（大概率在等某个设备就绪位，读回 0 就卡住）。

串口还没有输出，因为 iBoot 的 console 要等 UART 时钟/引脚就绪才会初始化；而且它可能用的不是我们实现的 `0x02500000`（`0x3F500000` 这次出现了 5 次读，值得怀疑是 UART 的另一个窗口）。

## 四、这个里程碑意味着什么

1. **机器模型可用**：CPU（cortex-a9）+ RAM + 全空间 catch-all 已经足够让真机固件跑起来；
2. **调试闭环建立**：`-d unimp` 的日志顺序就是设备清单，从上到下按顺序补设备即可；
3. **下一块设备的选择有据可依**：先做 `0x3F200000`（计时器/时钟）和 `0x3F100000`（门控）的语义，再确认 `0x3F500000` 是不是 UART —— 这三块通了，串口就该有输出，也就是 M1 的验收物。

## 五、怎么复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-vanilla.sh    # 下载 QEMU 8.2 + 接入设备模型 + 构建
bash /mnt/e/iOS/iboot-build/qemu-add-timer.sh  # 加计时器桩并重编
bash /mnt/e/iOS/iboot-build/qemu-run-iboot.sh  # 跑 iBoot，产出 serial/unimp 日志
```

产物：`artifacts/iboot-unimp.log`（MMIO 全量）、`artifacts/iboot-serial.txt`、`artifacts/iboot-stderr.txt`。

## 六、下一步（按依赖顺序）

1. **`0x3F200000` 计时器**：真实实现（32-bit 递增计数器 + 比较/中断寄存器），而不是 catch-all 里的特判；
2. **`0x3F100000` PMGR**：时钟门控/复位寄存器，读回"已使能"位，写忽略；
3. **确认串口基址**：从 iBoot 的 `platform_init_setup_clocks` / `uart_init` 里找 MMIO 常量（我们已有的 235 个符号可以帮定位），或从设备树里确认；
4. 串口出字之后，iBoot 就会打印 banner，接着就轮到 NAND/DT 那两块（真正的硬骨头）。

---

*生成于 2026-11-24。QEMU：`~/qemu-8.2.0`（官方 8.2.0 + apple_a5 三件套）。*


---

<!-- cave挪位成功-读64次.md -->
## cave 挪位成功：未定义指令消失，假设备被读了 64 次

## 一、这轮的关键改动

把我们的代码/数据从 `.bss` 之后（`0x9FF3E100`，会被栈压到）挪到 **`0x81200000` 起**（DRAM 前部，远离栈、堆、镜像）：

| 用途 | 新地址 |
| --- | --- |
| trampoline | `0x81200000` |
| read_hook 桩 | `0x81200200` |
| blockdev 结构 | `0x81201000` |
| 假 NAND 数据 | `0x81000000` |

lookup 的补丁也同步改成跳到 `0x81200000`。

## 二、结果：三个指标全面改善

| 指标 | 挪位前 | 挪位后 |
| --- | --- | --- |
| Undefined Instruction | 1 次 | **0 次** ✓ |
| read_hook 被调用 | 0 次 | **64 次** ✓ |
| 结束状态 | halt（异常） | 跑进 DRAM 全 0 区（`0x8124B7D8`） |

**这证实了之前的判断：未定义指令就是 cave 被栈覆盖导致的。**

更重要的是：**iBoot 真的在从我们的假 NAND 读数据了（64 次）**。

## 三、现在的问题

读完之后，iBoot 跳去了 `0x8124B7D8` —— 那是 DRAM 里我们没放过东西的地方（全 0），于是它一条条执行 `andeq r0,r0,r0`（等效 NOP）跑飞。

原因很可能是：**我们给的 syscfg 太简陋**。

目前假 NAND 的 0x4000 处只有：

```
+0x00  magic   = 0x53436667
+0x04  version = 0x00010000
+0x08  entries = 1
```

只有 12 个字节有内容，后面全是 0。iBoot 解析时按 `entries` 去遍历条目，读到全 0 的条目就可能算出无效的地址/长度并跳过去。

## 四、下一步：把 syscfg 补成合法结构

1. 用 Ghidra 反编译 **syscfg 解析函数**（引用 `"SysCfg: version 0x%08x with %d entries using %d "` 的那个，字符串在 `0x9FF309B8`）；
2. 从反编译里读出 syscfg 头的完整字段（magic / version / entries / 每条目的结构）；
3. 按格式造一份最小但合法的 syscfg（比如 entries=0，或一条指向有效数据的条目）；
4. 重跑，看是否能走到"找到 nand_firmware 分区 → 加载镜像"。

## 五、状态

| 项 | 状态 |
| --- | --- |
| 假 blockdev 注入 | ✅ 已生效 |
| AIC 中断 | ✅ 正常 |
| cave 位置 | ✅ 已修（0x81200000） |
| **read_hook 被调用** | ✅ **64 次** |
| syscfg 格式 | ❌ 太简陋，导致跳飞 |
| 下一步 | Ghidra 反编译 syscfg 解析器 |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/iBoot_fakebdev3.bin` | 指向新 cave 的 iBoot |
| `/tmp/bdev_safe2.bin` | 结构（0x81201000） |
| `/tmp/rb4.bin` | 拷贝型 read_hook（0x81200200） |
| `/tmp/lk3.bin` | trampoline（0x81200000） |
| `/tmp/fake_nand.bin` | 假 NAND（含 12 字节 syscfg 头） |
| `artifacts/rb4.log` | `-d int` + `in_asm` 日志 |

---

*生成于 2026-11-28。*


---

<!-- 中断向量修正与除零.md -->
## 中断向量修对了，接着撞上"除零"——时钟寄存器的语义问题

## 一、这轮修好的两件事

### 1. I2C 状态机（上一轮）已验证：无补丁通过 I2C 阶段

`apple_a5_iic.c` 现在是真正的状态机（START → TX/RX → STOP → DONE）+ 迷你 PMU 寄存器文件，**原始未打补丁的 iBoot 不再卡在 `0x33200014` 轮询**。

### 2. IRQ 向量：iBoot 只认 `0x70001`

`platform_irq` 的反汇编（`0x9ff0152c`）：

```asm
ldr  r3, [pc, #84]      ; -> 0x70001
cmp  r2, r3             ; 向量 == 0x70001（kAIC_INT_PVT_TMR）？
beq  0x154a             ; 是 -> 当定时器处理
adds r3, #3             ; 0x70004（SW timer）
cmp  r2, r3
bne  0x1542             ; 都不是 -> panic "Unrecognized IRQ vector: %x"
```

我们原来 IACK 返回 `0x70000`（`kAIC_INT_TMR`），所以必然 panic。改成 **`0x70001`** 后，"Unrecognized IRQ vector" 消失。

## 二、新 panic：`__udivdi3` / Divide by zero

gdb 断在 panic 函数，拿到：

```
PANIC r0=9ff347b0 ("__udivdi3")  r1=9ff347a0 ("Divide by zero")  lr=9ff2a4e5
栈: 0x9ff41b64  0x9ff09297  0x33200014  0x00000000  0x3f100038 ...
```

- 返回地址 `0x9ff09297` → 调用点在 **`0x9ff09292`**，正是时钟/PLL 配置那段代码；
- 栈上还压着 `0x3F100038`（PMGR 寄存器）——除数的来源大概率就在 PMGR/时钟块里。

代码上下文（`0x9ff0927a` 附近）：

```asm
927a: ldr  r2, [pc, #116]     ; 0x92f0 -> 某个寄存器偏移
927c: orr  r1, fp, #1
9280: orr  r1, r1, #0x100
9284: str  r1, [r4, r2]       ; 写时钟配置
9286: ldr  r1, [sp, #40]
9288: and  r3, r1, #0xff
928c: orr  r3, r3, #0x600
9290: str  r3, [r4, r2]
9292: bl   0x1829c            ; ← 返回地址 0x9297 落在这里
```

也就是说：写完时钟配置之后调用的那个辅助函数里做了 64 位除法，而除数（来自某个寄存器/结构体字段）是 0。

## 三、试过的办法：让 0x3FA00000 / 0x3F100000 变成可读回的寄存器文件

```c
/* 读回自己写入的值，避免 divisor 读成 0 */
static uint32_t a5_cfg_3fa0[0x10000/4];
static uint32_t a5_cfg_3f10[0x10000/4];
```

重跑仍然是同一个 `__udivdi3` panic —— 说明除数不是"我们没读回写入值"造成的，而是**某个寄存器/字段本身应该有一个非零的硬件值**（比如 PLL 频率、分频比），而我们返回 0。

## 四、下一步：把除数的来源钉死

最直接的做法（和之前定位 `miu_init: Epoch Mismatch`、`Unrecognized IRQ vector` 完全同一套）：

1. gdb 断在 `0x9ff2a4e5`（panic 点），看 `r0/r1/r2/r3` 里作为被除数/除数的 64 位值；
2. 再往上断在 `0x9ff09292` 的 `bl`，看它进函数前 `r0..r3`；
3. 顺着函数体找到 `ldr` 从哪个地址取值 —— 那个地址就是要补的时钟寄存器。

已知线索：栈上有 **`0x3F100038`**（PMGR + 0x38）。源码 `platform/s5l8940x/include/platform/soc/pmgr.h` 里应该有对应的寄存器名（很可能是"PLL 状态/频率"之类），补一个合理值（例如 24 MHz 或 800 MHz 量级）就能过。

## 五、当前进度

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指 | ✅ |
| AIC TIME_LO/HI | ✅ |
| PMGR scratch（epoch） | ✅ |
| chipid | ✅ |
| I2C ×3 + PMU 状态机 | ✅（无补丁通过） |
| AIC 节拍中断 + 向量 | ✅（0x70001 已被接受） |
| UART ×7 | ⚠️ 已映射，未走到输出 |
| **时钟/PLL 寄存器语义** | ❌ **新卡点（除零）** |
| 设备树 / NAND | ❌ |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-vec-0x70001.sh   # 向量修正 + 跑
bash /mnt/e/iOS/iboot-build/qemu-panic-args.sh    # 抓 panic 参数（会看到 __udivdi3）
bash /mnt/e/iOS/iboot-build/qemu-cfg-mirror.sh    # 寄存器读回实验（未解决问题）
```

---

*生成于 2026-11-24。*


---

<!-- 关机例程定位.md -->
## 真相：`0x9FF09BA4` 不是崩溃，是"关机例程"

## 一、反编译把这段代码说清楚了

`FUN_9ff09b0c`（halt 所在的函数）反编译结果：

```c
void FUN_9ff09b0c(char param_1)
{
  if (param_1 == 1) {
    FUN_9ff0ec24();
    FUN_9ff09aa4(0, 1, auStack_21);
    local_2c[1] = 0x12;
    FUN_9ff2b0f0(local_2c + 2, DAT_9ff09bdc, 9);      // 拷贝 9 字节
    FUN_9ff092fc(0, 0x78, local_2c + 1, 10);          // I2C 写：寄存器 0x78，10 字节
    for (i = 0x61; i != 0x71; i++) {                  // 0x61..0x70 循环
      FUN_9ff091dc(0, 0x79, &local_2d, 1, local_2c, 1, 1);   // I2C 读：寄存器 0x79
      if ((local_2c[0] & 0xe0) > 0x5f && (local_2c[0] & 2)) {
        local_2c[0] &= ~2;
        FUN_9ff0979c(0, i, local_2c[0], 0);           // I2C 写回
      }
    }
  }
  ...
  FUN_9ff0979c(0, 0x1b, param_1, 0);                  // I2C 写 PMU 0x1B
  FUN_9ff182ec();                                     // 刷新/打印
  for (;;);                                           // ← 无限循环
}
```

## 二、这段代码在干什么

- 用 I2C（`FUN_9ff092fc` 写、`FUN_9ff091dc` 读、`FUN_9ff0979c` 再写）操作 **PMU 的寄存器 0x78/0x79/0x1B**；
- 0x61..0x70 是一串"逐个关断"的循环（很像是**逐个关闭电源域**）；
- 最后写 `PMU 0x1B`，然后 **`for(;;)` 永久停住**。

**这是 iBoot 的"关机/断电"例程**，不是崩溃，也不是异常 —— 函数本身就设计成不返回。

## 三、这说明什么

我们的 CLCD 位条件让"显示初始化"看起来通过了，但 iBoot 随后**主动选择了关机**。

可能原因（按概率）：

1. 显示初始化后面还有**面板/时序检查**没通过 → 走"无显示"降级路径 → 关机；
2. 或者它认为"没有可启动的镜像"（假 blockdev 提供的 syscfg/镜像不完整）→ 关机；
3. 也可能是 CLCD 的其它寄存器返回 0x02 让它判断"屏幕不存在"。

## 四、下一步

1. 在 `FUN_9ff09b0c` 入口下断点，看**谁调用了它**（`lr`）—— 调用者的分支条件就是"为什么关机"；
2. 反编译那个调用者，看它检查了什么（大概率是 CLCD/DSIM 的某个状态或 syscfg）；
3. 按需要补对应的位或数据。

## 五、当前状态

| 项 | 状态 |
| --- | --- |
| DSIM 状态机 | ✅ |
| CLCD 位条件 | ✅ |
| **iBoot 主动关机** | 🟡 已定位到 `FUN_9ff09b0c`（PMU 关机例程） |
| 后续（syscfg/镜像/img3/内核） | ⬜ |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ghidra_panel.c` | 关机例程与 I2C 辅助函数的反编译 |
| `artifacts/clcd2.log` | 走到关机前的日志 |
| `find-func-at.py` | 地址 → 函数的查询工具 |

---

*生成于 2026-11-29。*


---

<!-- 关机原因-5秒超时.md -->
## 关机原因查明：**5 秒启动超时**

## 一、断点命中在 `0x9FF00C4E`

```
0x9ff00c40:  ldr  r0, [pc, #612]    ; -> 0x9FF37CC0（一个全局计时基准，两个 0）
0x9ff00c42:  ldr  r2, [pc, #628]    ; -> 0x00000000
0x9ff00c44:  movs r3, #0
0x9ff00c46:  ldmia r0, {r0, r1}     ; (r0,r1) = (0,0)
0x9ff00c48:  bl   0x9ff18c24        ; 检查
0x9ff00c4c:  cbz  r0, 0x9ff00c52    ; 返回 0 就继续
0x9ff00c4e:  bl   0x9ff16b7c        ; 否则 -> 关机
```

旁边还有一个常量 **`0x004C4B40` = 5,000,000**。

## 二、检查函数反编译

```c
bool FUN_9ff18c24(uint32 p1, uint32 p2, uint32 p3, uint32 p4)
{
  longlong t = FUN_9ff18be4();                    // 读当前时间（微秒级）
  return (uint64)(p3:p4) <= (uint64)(t - (p2:p1)); // 已过时间 >= p3:p4 ?
}
```

调用参数：`p1=0, p2=0`（起始时间为 0）、**`p3=0x4C4B40`（5,000,000）、`p4=0`**。

也就是说：

> **如果开机以来的时间 ≥ 5,000,000 微秒（5 秒），就判定"启动超时" → 关机。**

## 三、结论

iBoot 不是"初始化失败"，而是**在 5 秒的启动超时窗口内没有成功启动**，于是走关机流程。

而它之所以启动不成功，是因为：

- 我们给的假 blockdev 虽然能被读，但**没有提供有效的启动镜像**（syscfg 只有头、没有条目；img3 也没有）；
- 于是 iBoot 一直重试，直到 5 秒超时 → 关机。

这也解释了几件事：

1. 为什么某些运行能跑 6,000+ 行 MMIO 后"停住"——那是在超时窗口里重试；
2. 为什么给不同的寄存器值会走到不同的等待点——**重试路径不同**；
3. 为什么最后总是 `for(;;)`——**超时后的关机例程**。

## 四、下一步

要让它"启动成功"，需要让假 blockdev 提供**完整的启动镜像**：

| 需要提供 | 现状 |
| --- | --- |
| syscfg 头 | ✅（magic/version/entries） |
| **syscfg 条目** | ❌ 全 0，iBoot 无法定位分区 |
| **img3 镜像表** | ❌ 没有 |
| **DeviceTree（dtre）** | ❌ 没有 |
| **kernelcache** | ❌ 没有 |

或者：**把超时检查 patch 掉**（把 `cbz` 改成无条件跳过去），让它在超时后继续重试 —— 但这只是把问题推后。

## 五、当前完整状态

| 阶段 | 状态 |
| --- | --- |
| 时钟/PMGR/内存/I2C | ✅ |
| NAND（假 blockdev） | ✅ 可读 |
| DSIM / CLCD | ✅ |
| **5 秒启动超时** | 🟡 **已查明（这是关机的真正原因）** |
| syscfg 条目 / img3 / DT / 内核 | ❌ 缺失 |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ghidra_check.c` | 超时检查函数反编译 |
| `artifacts/ghidra_poweroff_caller.c` | 关机链路反编译 |
| `qemu-gdb-four-sites.sh` | 四分支断点脚本 |

---

*生成于 2026-11-29。*


---

<!-- 关机链路4个分支.md -->
## 关机链路已定位到 4 个早期失败分支

## 一、完整调用链

```
某处失败判断
   └─ FUN_9ff16b7c   （关机/复位包装）
        ├─ FUN_9ff16b5c()
        ├─ FUN_9ff18ea8()
        ├─ FUN_9ff00a84(0)
        ├─ FUN_9ff09be0()  （→ FUN_9ff09b0c，PMU 断电 + for(;;)）
        └─ for(;;)
```

## 二、`FUN_9ff16b7c` 有 4 个调用点，都在启动早期

| 调用点 | 前后文 |
| --- | --- |
| `0x9FF00C4E` | `bl 0x18c24` → `cbz r0, +` → 非零则关机 |
| `0x9FF00F86` | `cmp r0,#0` → `beq` → 否则 **先 `bl 0x2ae78`（打印）再关机** |
| `0x9FF01004` | `bl 0x19334` → `cmp r0,#0` → `bne` 循环 → 否则关机 |
| `0x9FF0A924` | 另一处早期检查 |

这四处都是"**重试/检查失败 → 关机**"的典型形态。

## 三、现在的判断

我们看到的关机，是 iBoot 在**早期初始化**里某个检查反复失败后主动断电 —— 不是显示/面板的问题，而是更早的一步（很可能与我们绕过 NAND 控制器有关，或者某个设备初始化没通过）。

## 四、下一步（很明确）

1. 在 4 个调用点各下一个断点，看**实际上命中哪一个**；
2. 命中点如果前面有 `bl 0x2ae78`（打印），就去读它打印的字符串 —— 那会直接告诉我们失败原因；
3. 按原因补对应的设备或状态。

## 五、当前完整状态

| 阶段 | 状态 |
| --- | --- |
| 时钟/PMGR/内存/I2C | ✅ |
| NAND（假 blockdev 入口注册） | ✅ |
| DSIM（状态机） | ✅ |
| CLCD（位条件） | ✅ |
| **早期失败检查 → 关机** | 🟡 已定位到 4 个分支 |
| syscfg / 镜像 / img3 / 内核 | ⬜ |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ghidra_poweroff_caller.c` | 关机包装与 PMU 断电例程的反编译 |
| `/tmp/ipad2full.dis` | iPad 2 iBoot 全量反汇编（便于 grep 调用点） |
| `find-shutdown-callers.sh` | 调用点查找脚本 |

---

*生成于 2026-11-29。*


---

<!-- 字段类型实验与cave位置.md -->
## 字段类型实验：未定义指令与结构体内容无关

## 一、三轮实验

| 实验 | 结构体填充 | Undefined Instruction |
| --- | --- | --- |
| 1 | 所有未知字段 = 函数桩 | 1 次 |
| 2 | 未知字段 = 0 | 1 次 |
| 3 | 未知字段 = 数据缓冲指针 | 1 次 |

**三种填法结果完全一致**（都是 1 次未定义指令 + 3 次 IRQ + 最终 halt）。

## 二、顺带修了一个真 bug

trampoline 里用了 `r4` 却没保存（ARM ABI 里 r4 是 callee-saved），会破坏调用者寄存器。
已改成 `push {r4, lr}` / `pop {r4, pc}`。

```asm
_lk:
    push    {r4, lr}
    ldr     r1, =0x9FF2BC8C      /* "nand_firmware" */
    mov     r2, r0
1:  ldrb    r3, [r1]
    ldrb    r4, [r2]
    cmp     r3, r4
    bne     2f
    cmp     r3, #0
    beq     3f
    adds    r1, r1, #1
    adds    r2, r2, #1
    b       1b
3:  ldr     r0, =0x9FF3E100
    pop     {r4, pc}
2:  movs    r0, #0
    pop     {r4, pc}
```

**但修完 r4 后异常依旧** —— 说明它不是根因。

## 三、结论：异常与"我们填了什么"无关

三种完全不同的填充都得到同一结果，说明未定义指令**不是**由结构体字段类型引起的。

剩下的可能：

1. **我们的 cave 被覆盖**：`0x9FF3E100`（结构）/`0x9FF3E300`（trampoline）位于 .bss 之后、栈之下。
   iBoot 的栈从 `0x9FFF7400` 向下生长，若调用很深，可能压到 `0x9FF3E3xx` **把 trampoline 的代码覆盖成栈数据** → 执行到那里就是未定义指令。
2. **patched lookup 的返回语义**：原函数有 `push {r4-r7,lr}`，我们只替换了前 8 字节，函数体剩余部分仍在——虽然不可达，但若有人跳到 `0x9ff1b96c` 之后（例如从符号表/表项），会执行被截断的代码。

## 四、下一步

1. **把 cave 挪到栈够不到的地方**（例如 `0x9FF3E600` 再往下靠栈反而更危险；更稳的是放到 **`0x9FFF8000` 以上**、或者干脆放进镜像文件的尾部空洞）；
2. 或者干脆**不 patch lookup**，改用"预置链表头"的方案 —— 但之前发现链表头在 .bss 会被清零，这需要先 patch 掉那次清零（我们只 patch 了入口那一次）。
3. 用 `-d int` 配合"在未定义指令处打印 PC"的 QEMU 补丁，拿到确切地址。

## 五、当前状态

| 项 | 状态 |
| --- | --- |
| 假 blockdev 注入 | ✅ trampoline 生效、hook 被调用 |
| AIC 中断 | ✅ 正常 |
| r4 未保存 bug | ✅ 已修 |
| 结构体字段类型 | ✅ 已证明**不是**根因 |
| **未定义指令** | ❌ 仍在，怀疑 cave 被栈覆盖 |
| 下一步 | 把 cave 挪到安全位置 / 打印出错 PC |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `lookup_hook2.s` | 修好 r4 的 trampoline |
| `/tmp/bdev_zero.bin` / `/tmp/bdev_data.bin` | 两种字段填法 |
| `artifacts/fld-zero.log` / `fld-data.log` / `lk2.log` | 三轮 `-d int` 日志 |
| `qemu-field-type-test.sh` / `qemu-lk2.sh` | 复现脚本 |

---

*生成于 2026-11-28。*


---

<!-- 安全桩测试-问题在字段类型.md -->
## 安全桩测试：问题不在 read_hook，在结构体里别的字段

## 一、实验设计

把 `read_hook` 换成一个**绝不写内存**的桩：

```asm
_rb_safe:
    ldr r0, [sp]     /* 直接返回请求的长度，假装读成功 */
    bx  lr
```

如果异常消失 → 说明是桩写坏了内存；如果异常还在 → 说明问题在别处。

## 二、结果：异常依旧

```
Undefined Instruction 次数: 1
IRQ 次数: 3
结束: 0x9FF17C86（halt 自旋）
```

**换了不写内存的桩，未定义指令异常照样发生。**

## 三、结论

问题不在 `read_hook` 的内存写操作，而在于：

**我们把结构体里所有偏移都填成了"代码地址"（`fail` 桩），但其中某些字段其实是「数据指针」**。
iBoot 拿到我们的 `fail` 桩地址当数据指针去解引用，读到的是一堆机器码，于是走到未定义指令。

也就是说：**"所有字段都填函数指针"这个兜底策略是错的** —— 代码和数据指针被混为一谈。

## 四、正确的做法：从反编译里逐字段确认

现在有 Ghidra，可以直接把"使用这个设备的函数"反编译出来，逐个看 `dev + 偏移`：

已知的：

| 偏移 | 类型 | 依据 |
| --- | --- | --- |
| 0x1C | **函数指针**（read_hook） | `(**(code**)(dev+0x1c))(...)` |
| 0x30 | **字符串**（name） | `strcmp(dev+0x30, name)` |

待确认的：`0x00 next`（指针）、`0x08/0x0C/0x10`（几何数值）、`0x20/0x24/0x28/0x2C`（未知）、`0x40+`（未知）。

方法：在 `ghidra_strrefs.txt` / `ghidra_funcs.txt` 里找到调用 `lookup_blockdev` 的函数，反编译后统计 `param + 偏移` 的用法，区分"取值"和"调用"。

## 五、下一步（明确）

1. 反编译 `FUN_9ff1c810` 的所有调用者（它们拿到设备后必然要读字段）；
2. 列出每处偏移与用途类型（调用 / 取值 / 字符串）；
3. 按真实布局重建结构体：**函数指针指向桩，数据字段填合理数值，未知的填 0**；
4. 重跑。

## 六、当前状态

| 项 | 状态 |
| --- | --- |
| 假 blockdev 注入链路 | ✅ 已验证（trampoline 生效、hook 被调用） |
| AIC 中断链路 | ✅ 实测正常 |
| read_hook 是否写坏内存 | ✅ **排除**（安全桩同样异常） |
| **结构体字段类型混淆** | ❌ **当前卡点** |
| 下一步 | Ghidra 反编译调用者，逐字段确认类型 |

## 七、资产

| 文件 | 说明 |
| --- | --- |
| `safe_hook.s` | 安全桩 |
| `/tmp/bdev_struct_safe.bin` | 安全版结构 |
| `artifacts/safe.log` | `-d int` + `in_asm` 日志 |
| `qemu-safe-hook.sh` | 复现脚本 |

---

*生成于 2026-11-28。*


---

<!-- 方案A-没有UART.md -->
## 方案 A 的结论：这条 iBoot 根本没有初始化 UART

## 一、源码层面的门控

`include/debug.h`：

```c
#ifndef DEBUG_UART_ENABLE_DEFAULT
## define DEBUG_UART_ENABLE_DEFAULT  0     /* 默认关闭 */
#endif
```

`drivers/uart/uart.c` 的 `uart_init()`：

```c
for (port = 0; port < UARTS_COUNT; port++)
    uart_hw_init(port, UART_BAUDRATE);        /* 一定会做硬件初始化 */

#if DEBUG_UART_ENABLE_DEFAULT
    DebugUartReady |= kPowerNVRAMiBootDebugIAPSerial | kPowerNVRAMiBootDebugAltSerial;
#endif
```

也就是说：
- **硬件初始化（写 UART 寄存器）无条件执行**；
- **但"允许输出"的开关 `DebugUartReady` 默认是 0**，只有在 NVRAM 里设置了 iBoot 调试位（或编译期 `DEBUG_UART_ENABLE_DEFAULT=1`）时才会打开。

## 二、实测：UART 寄存器一次都没被访问

| 日志 | UART（0x32500xxx）访问次数 |
| --- | --- |
| `reg4.log` | **0** |
| `clcd2.log` | **0** |
| `fsm3.log` | **0** |

`hwregbase.h` 里 UART0 = `0x32500000`，我们的 QEMU 也映射了这块区域 —— 但 **iBoot 从头到尾没碰过任何 UART 寄存器**。

## 三、由此得到的结论

不是"输出去被门控了"，而是 **`uart_init()` 压根没执行**（或者这条路径在更早的地方就分叉了）。

这解释了：

1. 为什么串口只有一个字节（那是 QEMU 自己的 `^C`）；
2. 为什么我们只能靠断点和 `-d in_asm` 猜它在哪里失败。

## 四、要真正打开输出，需要做

| 方式 | 说明 |
| --- | --- |
| patch `DebugUartReady` | 找到这个全局变量，在启动早期把它置成非 0 |
| patch `uart_init` 里的 `#if` 分支 | 让 `DebugUartReady` 无条件被赋值 |
| patch 输出函数 | 找到"写 UART 前判断 `DebugUartReady & mask`"的地方，改成无条件写 |

三种都需要先定位符号（可通过 Ghidra 里的字符串/寄存器访问模式找到 `uart_hw_init`）。

## 五、对整体判断的修正

之前我推测"卡在 syscfg 解析"。现在多了一个更早的可能性：**这条 iBoot 在 UART 初始化之前就已经分叉**（我们的入口 hook、等待补丁可能把流程带偏了）。

**建议的下一步**：用未打补丁的原版 iBoot（仅保留必要的时钟/内存模型）重新跑一次，确认它到底能走多远 —— 以区分"我们的补丁带偏"与"设备模型不足"。

## 六、状态

| 项 | 状态 |
| --- | --- |
| 串口输出 | ❌ 这条 iBoot 不初始化 UART |
| 断点/单步 | ✅ 可用（当前主要手段） |
| 定位"是否被补丁带偏" | ⬜ 下一步建议 |

---

*生成于 2026-11-29。*


---

<!-- 方案B生效与还差什么.md -->
## 方案 B 生效：iBoot 真的进到显示初始化了 —— 以及"还差什么"

## 一、B 方案的实现与结果

### 做法

**在入口跳到 `main` 之前，先把假 blockdev 注册进链表**：

```asm
_entry_hook:
    push    {r4, lr}
    ldr     r0, =0x81201000      /* 我们的 blockdev */
    ldr     r3, =0x9ff1b32d      /* register_blockdev | thumb 位 */
    blx     r3
    pop     {r4, lr}
    ldr     r3, =0x9ff00b51      /* main | thumb */
    bx      r3
```

镜像里把入口池子的 `main` 指针（`0x9FF0030C`）改成 `0x81202001`，让启动先走 hook。

### 踩到的关键坑

`bx`/`blx` 到 Thumb 函数时**地址最低位必须是 1**。第一次忘了，结果 CPU 切到 ARM 状态执行垃圾，跑飞到低地址。
加上 `| 1` 之后就正常了。

### 结果：一路进到显示初始化

| 阶段 | 现象 |
| --- | --- |
| 注册 | entry hook 执行 7 次、`register_blockdev` 成功 |
| 回到 main | 正常，iBoot 开始跑真实初始化 |
| FMI 轮询 | 发现它用的是 **0x31200000**（不是设备树的 0x32000000）→ 两个地址都映射后通过 |
| 现在 | 轮询 **`0x39500000`（DSIM，MIPI 显示接口）** 5776 次 |

**MMIO 从 0 涨到 6,485 行，说明 iBoot 已经走完了 NAND 路径，进入显示初始化。**

## 二、顺手发现并修掉的问题

| 问题 | 修复 |
| --- | --- |
| `bx` 到 Thumb 函数缺最低位 | 改 `0x9ff1b32d` |
| FMI 有两个地址（DT 0x32000000 / 代码 0x31200000） | 两个都映射 |
| `.bss` 尾部是堆和栈 | cave 挪到 `0x81200000` |

## 三、还差什么（按启动顺序）

### 现在这一步之后

| # | 缺的东西 | 说明 |
| --- | --- | --- |
| 1 | **DSIM（0x39500000）模型** | iBoot 在等显示 PLL/DSI 就绪位；至少要让状态位"立刻就绪" |
| 2 | **LCD/CLCD 控制器** | 真正的面板初始化（pinot/CLCD），到这一步才会有画面 |
| 3 | **PMU 真实语义** | 电压/上电时序（目前 I2C 只是空应答） |
| 4 | **syscfg 后续读取** | `FUN_9ff1b5d4(dev, 0x2000, 0, 0x6000)` 之后会按 syscfg 定位分区 |
| 5 | **img3 签名校验** | 我们给的假镜像没有 SHSH/CERT，会被拒 |
| 6 | **设备树（dtre）** | 需要从假 NAND 提供合法的 DT 载荷 |
| 7 | **kernelcache 加载** | 最后一步 |

### 结构性的缺口

| 缺口 | 影响 |
| --- | --- |
| NAND 控制器（h2fmi）没有真实实现 | 现在靠"入口注册 + nop 等待点"绕过；一旦 iBoot 走其他 NAND 路径就会再卡 |
| 没有真实的 NAND ID/几何/FTL | 只能支持"单分区、线性读取"这种假布局 |
| 设备模型都是"够用级" | AIC 的 EIR、PMU、DSIM 都只实现了最小子集 |

## 四、整体项目状态

| 方向 | 状态 |
| --- | --- |
| iOS 9 源码仓库（2613 文件） | ✅ |
| WSL 构建 + 测试（17/19） | ✅ |
| 符号恢复（4 种方法，235 符号） | ✅ |
| QEMU `ipad2` / `ipad4` 两台机器 | ✅ |
| AIC / UART / I2C+PMU / FMI / PMGR / chipid | ✅（够用级） |
| iPad 2 iBoot 执行 | ✅ **进到显示初始化** |
| iPad 4 iBoot 执行 | ✅ 进到 NAND FTL（卡几何） |
| Ghidra 工程 + 三套导出脚本 | ✅ |
| 假 blockdev（含入口注册） | ✅ **生效** |

## 五、下一步建议

1. **先做 DSIM 的最小模型**（让状态位就绪）—— 这一步最便宜，做完就能知道后面是显示还是别的；
2. 然后按需要补 PMU 电压语义；
3. 想真正"跑起来"，最终还是要面对 img3 签名与设备树。

---

*生成于 2026-11-28。*


---

<!-- 方案X-SRAM与QEMU陷阱.md -->
## IPad 4 · 方案 X 第二步：补上 0x7FE00000 的 SRAM（含一个 QEMU 陷阱）

## 一、做了什么

给 a6x 机器加了一块 **2 MiB 的 SRAM**，范围 `0x7FE00000 – 0x80000000`，紧贴 DRAM 下方：

```c
MemoryRegion *sram = g_new(MemoryRegion, 1);
memory_region_init_ram(sram, NULL, "a6x.sram", 0x200000, &error_fatal);
memory_region_add_subregion(sysmem, 0x7FE00000, sram);
```

## 二、踩到的 QEMU 陷阱

第一次加完**没生效** —— 写 `0x7FE48344` 依然落到 catch-all。

原因：**catch-all 覆盖 `0x0 – 0x80000000`，而且是在 SRAM 之后添加的**。QEMU 里重叠的 subregion，后添加的会遮住先添加的。

修法：把 SRAM 的 `add_subregion` **移到 catch-all 之后**（和 UART/I2C 那些设备一样的顺序）。

这也解释了机器代码里那句注释为什么重要：

```c
/*
 * Catch-all first; the real devices below are added afterwards and
 * therefore take precedence on overlapping ranges.
 */
```

## 三、修好之后

```
MMIO: 704 行
0x7FE4xxxx 的写不再出现在 catch-all 日志里（SRAM 生效）
尾部:
  write 3a101038 = 0x100        ← 又一个新区域（0x3A10xxxx）
  read  3f1001a4 -> 0
  write 3f1001a4 = 0x1f         ← PMGR
  read  3f100238 -> 0
  write 3f100238 = 0
  write 08e1501f = 0            ← 地址可疑（0x08E1501F）
```

## 四、新出现的线索

1. **`0x3A10xxxx`**：又一块没建模的区域（在 A6X 上可能是某个外设/内部总线），只出现一次写；
2. **`0x08E1501F`**：这个地址很可疑 —— 低 2 位不为 0、且落在低地址区，像是**指针算错**或结构体字段被当成地址用（很可能与之前 `_LookupFTL` 除零留下的垃圾值有关，因为 X 方案就是让 panic 直接返回）。

## 五、下一步

1. 把 `0x3A100000` 一带也补成"可读写存储"（先不猜语义），看是否继续推进；
2. 关注 `0x08E1501F` 这种"垃圾指针" —— 如果它后面变成真正的访问，说明 X 方案带来的副作用开始显现；
3. 更根本的还是**造 NAND**，那样就不需要 X 这种"让 panic 返回"的暴力手段了。

## 六、进度

| 阶段 | 状态 |
| --- | --- |
| iPad 4 IPSW / 密钥 / 解密 | ✅ |
| ipad4 机器（1 GiB + FMI v5） | ✅ |
| 自搬迁 / CP15 / FMI 基址 / AIC | ✅ |
| 跑到 `_LookupFTL` 除零 | ✅ |
| X：panic 返回（越过 FTL） | ✅ |
| **0x7FE00000 SRAM** | ✅ **本轮** |
| 0x3A100000 区域 | ❌ 新出现 |
| NAND / 设备树 | ❌ |

## 七、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-x-panic-return.sh   # 生成 X 镜像
bash /mnt/e/iOS/iboot-build/qemu-a6x-sram2.sh        # SRAM（正确顺序）+ 重跑
```

---

*生成于 2026-11-28。*


---

<!-- 方案X-打地鼠与新区域.md -->
## iPad 4 · X 方案继续：0x3A100000 补完，又冒出 0x39200000

## 一、这轮做了什么

按计划给 `0x3A100000` 补了 1 MiB 可读写存储（同样加在 catch-all 之后）：

```c
MemoryRegion *blk = g_new(MemoryRegion, 1);
memory_region_init_ram(blk, NULL, "a6x.blk3a", 0x100000, &error_fatal);
memory_region_add_subregion(sysmem, 0x3A100000, blk);
```

## 二、结果：又往下走了一点，然后撞上新区块

```
MMIO: 672 行
尾部:
  write 39200058 = 0x40500803      ← 新区块 0x39200000
  write 3920005c = 0x04F0BC1F
  write 39200060 = 0x07FF05FF
  read  3f1001a4 -> 0
  write 3f1001a4 = 0x1F            ← PMGR
  read  3f100238 -> 0
  write 3f100238 = 0
  write 08E1501F = 0               ← 那个可疑地址还在
```

规律很清楚：**每补一块区域，它就走几步，然后撞上下一块**：

```
0x7FE00000（SRAM） → 0x3A100000 → 0x39200000 → …
```

## 三、这说明什么

iBoot 现在处在**硬件初始化序列**里，按顺序"戳"各个 IP 块（这些写值像配置字：`0x40500803`、`0x07FF05FF`）。

它之所以能一路走，是因为 X 方案让 panic 变成了"直接返回"；但**每个块的真实语义我们都没有**，所以：

- 写得进去、读不回来正确值；
- 一旦某个块要求"读回校验"，就会走进错误分支（比如 `0x08E1501F` 这种垃圾指针）。

## 四、要不要继续"打地鼠"

我的判断：**不值得**。

理由：

1. 每补一块只能多走几行，且**没有验证手段**（不知道真机上这些寄存器该返回什么）；
2. 这些块的真实身份（AMC？DWI？ISP？）需要更多逆向才能确认；
3. 即使把这一串都补完，最终还是要面对 **NAND + 设备树** —— 那才是真正的门槛。

## 五、建议

| 选项 | 说明 |
| --- | --- |
| **A. 转去造 NAND** | 在 iPad 2 上先做（它离得最近），成功后平移到 iPad 4 |
| **B. 暂停 iPad 4** | 已有 15 篇文档 + 全部脚本，随时可续 |
| C. 继续打地鼠 | 每轮多走几行，但看不到终点 |

## 六、进度

| 阶段 | 状态 |
| --- | --- |
| IPSW / 密钥 / 解密 | ✅ |
| ipad4 机器（1 GiB + FMI v5 + SRAM） | ✅ |
| 自搬迁 / CP15 / FMI 基址 / AIC | ✅ |
| 跑到 `_LookupFTL` 除零 | ✅ |
| X：panic 返回 + SRAM + 0x3A100000 | ✅ |
| **0x39200000 及后续区块** | 🟡 打地鼠 |
| NAND / 设备树 | ❌ 真正的门槛 |

## 七、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-a6x-blk3a.sh   # 加 0x3A100000 并重跑
```

---

*生成于 2026-11-28。*


---

<!-- 方案X结果与缺口清单.md -->
## 方案 X 结果 + 全部缺口清单

## 一、X 做了什么

把 panic 的包装函数（`0xbff21fd8`）改成 `bx lr`，让"致命错误打印"变成"直接返回"：

```
before: 82b0f0b5    (push {r4,r5,r6,r7,lr} ...)
after : 7047f0b5    (bx lr)
```

## 二、X 的结果

iBoot 确实越过了 `_LookupFTL` 的除零 panic，继续跑了：

```
MMIO: 713 行
- 151 次读地址 0
- 时钟/PMGR 写（3fa00394 / 3fa001ec / 3f1010d0 ...）
- 然后开始写 0x7FE48344、0x7FE48EAC，读 0x7FF1B670
```

**它开始访问 `0x7FE4xxxx` / `0x7FF1xxxx` 这一段**——在我们机器里这属于 catch-all（只记录、不保存），因为 RAM 只映射了 `0x80000000` 以上。

这说明：iBoot 认为那里有一块**可用的内存/寄存器区**（很可能是 A6X 的 SRAM 或某个内部缓冲区），而我们的机器没有建模。

## 三、缺什么（按启动顺序）

### iPad 4（A6X / 6.1.3）

| # | 缺的东西 | 现象 | 说明 |
| --- | --- | --- | --- |
| 1 | **`0x7FE00000` 一带的内存区** | 写 `0x7FE48344` 无效 | 可能是 SRAM/内部缓冲；需要确定大小和属性 |
| 2 | **NAND 完整模型** | `_LookupFTL` 除零 | chip ID + geometry + timing + board support + FTL 元数据 + 页数据 |
| 3 | **设备树（dtre）** | 设备枚举为空 | 需要从 NAND 读或注入 |
| 4 | **PMU（Dialog）** | 电压/上电时序 | I2C 从设备，需按 D1946 寄存器语义建模 |
| 5 | **显示（CLCD/pinot）** | 无输出 | 只有到 UI 阶段才需要 |
| 6 | **AIC EIR 的真实源** | 中断等待 | 目前只有软件置起，没有真实设备中断源接入 |

### iPad 2（A5 / 4.3）

| # | 缺的东西 | 现象 |
| --- | --- | --- |
| 1 | **NAND / 块设备** | 设备扫描循环等不到块设备 |
| 2 | **设备树** | 设备指针为 NULL |
| 3 | PMU / 显示 | 同上 |

### 两条线共同的缺口

| 缺口 | 影响 |
| --- | --- |
| **假 NAND（镜像表 + FTL 元数据）** | 两条线都卡在这 |
| **设备树注入** | 没有 DT，所有设备查找失败 |
| **真实的时钟频率表** | 目前 PLL 值是"按源码公式凑的"，未与真机核对 |
| **AIC 外部中断源** | 无法验证中断驱动的驱动（FMI/PMU/USB） |

## 四、下一步的最短路径

```
1. 补 0x7FE00000 内存区（几十行）        ← 立刻能看到 X 之后还能走多远
2. 造一份最小 NAND 页数据 + geometry      ← 让 _LookupFTL 有非零除数
3. 注入设备树                            ← 让设备枚举成功
4. 接 PMU（I2C 从设备）                  ← 让电源/电压流程通过
```

## 五、项目整体产出（截至现在）

| 类别 | 内容 |
| --- | --- |
| 源码仓库 | `E:\iOS\iboot`（2613 文件，干净 git 仓库，tag `import-642c76d`）|
| 文档 | 源码导读、iPad 2 引导路径、WSL 构建报告、符号恢复报告、QEMU 系列 10+ 篇、iPad 4 系列 13 篇 |
| 工具 | IPSW 下载/扫描、img3 校验、密钥抓取（含绕过 Cloudflare 的 REST API 方案）、解密流水线、符号匹配（shape/k-gram/anchor/链接顺序）、QEMU 机器与设备模型、gdb 调试脚本 |
| QEMU | `ipad2` / `ipad4` 两台机器；AIC（含 EIR）、UART×7、I2C+PMU、FMI、PMGR/chipid 模型 |
| 固件 | iPad 2 4.3/9.0、iPad 4 6.1.3 的解密镜像与密钥表 |

---

*生成于 2026-11-28。*


---

<!-- 方法C-未定义指令.md -->
## 方法 C 结果：不是数据异常，是「未定义指令」

## 一、用 `-d int` 看到的真相

```
Taking exception 5 [IRQ] on CPU 0            × 多次
  → AArch32 mode switch irq → svc PC 0x9ff19740
  → Exception return to svc PC 0x9ff0074c

最后：
Taking exception 1 [Undefined Instruction] on CPU 0
  ...with ESR 0x0/0x2000000
  AArch32 mode switch und → svc PC 0x9ff197d0
```

两个重要结论：

1. **中断链路是通的**：我们的 AIC 定时器中断被 iBoot 正常接收并处理（`0x9ff19740` 是 IRQ 入口），返回也正常 —— 这一块之前的工作是有效的；
2. **最终失败不是数据异常，而是「未定义指令」异常**（向量 1，ESR 0x2000000）。

之前看到 `"arm_exception_abort"` 是 iBoot 的**未定义指令处理函数**里报的 panic 文案，误导了我们。

## 二、这意味着什么

不是"访问了非法内存"，而是**执行了一条 CPU 不认识的指令**。两种可能：

- iBoot 跳进了一段数据区（函数指针指向数据）；
- 或者执行了我们桩里被写坏的指令（比如 `fail` 桩在 0x9FF3E21C，若寄存器/字节序出错会解出非法指令）。

考虑到我们的 `read_hook` 桩是手写 Thumb，**最可能是桩本身或其调用约定有问题**（例如把第 5 个参数 len 读错了位置，导致拷贝长度异常，进而把栈/返回地址写坏）。

## 三、下一步（很具体）

1. **检查 `read_hook` 桩**：
   - 目前实现读 `[sp, #20]` 取 len（5 个 push 之后），但 `read_hook` 的调用者可能把 len 放在了别的位置；
   - 先用一个"只返回固定值、不做拷贝"的桩替换，看异常是否消失 —— 可以立刻区分"桩写坏内存"还是"iBoot 自己跳飞"。
2. **确认未定义指令的地址**：
   - `-d int` 只给了向量，没有给 PC；
   - 可以在 QEMU 的 `arm_cpu_do_unaligned_access` / 异常入口加一行 `fprintf(env->pc)`，或者在 `translate.c` 的未定义指令分支加日志。

## 四、当前状态

| 项 | 状态 |
| --- | --- |
| Ghidra 工具链 | ✅ 1111 函数 + 1454 字符串引用 |
| `register_blockdev` / `lookup_blockdev` / 偏移 | ✅ 已确认 |
| 假 blockdev + trampoline | ✅ 已生效（桩被调用） |
| AIC 中断链路 | ✅ 实测正常（IRQ 进出都对） |
| **最终失败原因** | **未定义指令异常（向量 1，ESR 0x2000000）** |
| 下一步 | 定位未定义指令地址 → 判断是桩写坏还是 iBoot 跳飞 |

## 五、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/iBoot_fakebdev2.bin` | trampoline 版 |
| `/tmp/bdev_struct3.bin` / `/tmp/bdev_stub.bin` / `/tmp/lk_cave.bin` | 结构 / hook 桩 / trampoline |
| `artifacts/int.log` | `-d int` 的完整异常记录 |
| `qemu-int-log.sh` | 复现脚本 |

---

*生成于 2026-11-28。*


---

<!-- 补丁静默失败与PMGR.md -->
## 发现一个补丁静默失败：寄存器镜像其实一直没生效

## 一、问题所在

之前我一直说"把 `0x3FA00000` / `0x3F100000` 做成可读回的寄存器文件，但没用"。这轮用 gdb 直接读内存才发现真相：

```
(gdb) break *0x9ff2a598 if $r2 == 0 && $r3 == 0
HELPER r0=0 r1=0 r2=0 r3=0 r5=00000000 r8=3f100038 lr=9ff175d7
  *0x3f100038 = 0x00000000        ← 我们"设置"的值根本读不到
  *0x3f100000 = 0x00000000
```

回到源码一查：`a5_unimp_read()` 里**根本没有那两段分支**。原因是我用 python 的 `str.replace()` 打补丁，**替换目标没匹配上时它会静默返回原串**（我只在部分地方加了 `assert`），于是函数定义加进去了、调用点却没插进去 —— 补丁一直是空转。

## 二、修正补丁机制后

带断言重做，确认插进去了：

```
113:        v = a5_cfg_3fa0[(off - 0x3FA00000ULL) >> 2];
115:        v = a5_pmgr_clock_read(off - 0x3F100000ULL);
```

这次寄存器真的能读到了，**行为立刻变了**：

| | 打补丁前 | 补丁真的生效后 |
| --- | --- | --- |
| MMIO 行数 | 950 | **113** |
| 卡点 | 时钟初始化除零（`0x175d7`） | 更早的除零（`0x18bf1`），栈上能看到 `0xA0000032`（我给 PLL_CTL 的值） |

## 三、这说明什么

1. **机制对了**：寄存器语义确实会改变 iBoot 的行为，方向没错；
2. **数值不对**：我给 PLL 的 `0xA0000032`（ENABLE|LOCK|倍频字段）和 `PLL_PARAM = 0` 这组值不合真机，导致它换了个地方除零（`PLL_PARAM` 参与频率计算，为 0 就除不了）。

## 四、下一步

要给出**自洽的一组 PMGR/PLL 值**，得从源码里把编码算出来：

- `platform/s5l8940x/include/platform/soc/pmgr.h`：`rPMGR_PLLx_CTL` 的位定义（ENABLE bit31 / EXT_BYPASS bit30 / REAL_LOCK bit29，以及倍频/分频字段）
- `platform/s5l8940x/pmgr/pmgr.c`：`clocks_get_frequency()` 如何从 CTL/PARAM 反推频率（通常是 `ref * (mult) / (div)`）

按那个公式填一组"24 MHz 参考 → 800 MHz CPU / 400 MHz DDR"的值，才是自洽的；拍脑袋给数字只会把除零挪个地方。

## 五、进度

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指 | ✅ |
| AIC TIME_LO/HI | ✅ |
| PMGR scratch（epoch） | ✅ |
| chipid | ✅ |
| I2C ×3 + PMU 状态机 | ✅ |
| AIC 节拍 + 向量（0x70001） | ✅ |
| UART ×7 | ⚠️ 已映射 |
| 寄存器镜像机制 | ✅ **本轮修复（之前静默失效）** |
| **PMGR/PLL 频率值** | ❌ 需要按源码公式算 |
| 设备树 / NAND | ❌ |

## 六、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-gdb-helper2.sh   # 看寄存器到底读回什么
bash /mnt/e/iOS/iboot-build/qemu-fix-mirror2.sh   # 带断言重打补丁 + 重编
bash /mnt/e/iOS/iboot-build/qemu-pmgr-clock.sh    # 跑（MMIO 113）
```

---

*生成于 2026-11-24。*


---

<!-- 除零定位MIU.md -->
## 除零定位：发生在 MIU（DRAM）时序计算里，除数是 0

## 一、这次断到了真正的那次除法

用条件断点（只在除数为 0 时停）：

```
(gdb) break *0x9ff2a4c8 if $r2 == 0 && $r3 == 0
DIV0 r0=00000000 r1=00000000 r2=00000000 r3=00000000 lr=9ff2a5af
   被除数 = 0x00000000_00000000
   除数   = 0x00000000_00000000
```

- `0x9ff2a4c8` 是 `__udivdi3` 的入口（函数体里第一件事就是 `orrs r1, r2, r3; bne ...` 判断除数是否为 0，为 0 就 `panic("Divide by zero")`）；
- 调用它的地方在 `0x9ff2a5a1..0x2a5ab`（`mov.w r1,#0; mov.w r3,#0; bl __udivdi3`）；
- 栈上更上一层的返回地址是 **`0x9ff175d7`** —— 这个地址落在 **`miu_init`** 的范围里（我们之前定位 `miu_init: Epoch Mismatch` 时那段代码在 `0x17578-0x17596`）。

**也就是说：iBoot 已经走过了 I2C、走过了中断向量，现在进到 MIU（DRAM 控制器）初始化，在算 DRAM 时序时除以了一个 0。**

## 二、为什么会是 0

MIU 初始化的典型逻辑是：

```
timing = f(DRAM 时钟频率 / 分频)
```

而"DRAM 时钟频率"来自 PMGR/PLL 寄存器（我们只做了 scratch 读回，其余返回 0）。所以除数是 0。

这也解释了之前那次失败的实验：我把 `0x3FA00000` / `0x3F100000` 两页做成"读回写入值"，但 iBoot **并没有写**这些频率寄存器（真机上是 ROM/LLB 或硬件熔丝给定的），所以读回仍然是 0。

## 三、下一步：给时钟/PLL 一个真实值

需要确定 iBoot 读的具体寄存器。两条线索：

1. 栈上的上一帧 `0x9ff175d7` —— 反汇编它前面的几条指令，就能看到 `ldr` 从哪个地址取"频率"；
2. 源码 `platform/s5l8940x/miu/miu.c` 里 `miu_initialize_dram()` 会调用 `clocks_get_frequency(...)`，而 `platform/s5l8940x/pmgr/pmgr.c` 里定义了各个时钟的寄存器（PLL_CTL / PLL_STATUS 之类，基址 `0x3F100000`）。

修法：在机器模型里给这些 PLL 寄存器补上"合理的编码值"（例如 24 MHz 参考、800 MHz CPU、400 MHz DDR），让 `clocks_get_frequency()` 能算出非零值。

## 四、进度

| 阶段 | 状态 |
| --- | --- |
| CPU/RAM/取指 | ✅ |
| AIC TIME_LO/HI | ✅ |
| PMGR scratch（epoch） | ✅ |
| chipid | ✅ |
| I2C ×3 + PMU 状态机 | ✅（无补丁通过） |
| AIC 节拍 + 向量（0x70001） | ✅ |
| UART ×7 | ⚠️ 已映射，未走到输出 |
| **MIU/DRAM 初始化** | 🟡 **已进入**，卡在"时钟频率寄存器为 0"导致的除零 |
| 设备树 / NAND | ❌ |

## 五、复现

```bash
bash /mnt/e/iOS/iboot-build/qemu-gdb-div0.sh   # 条件断点抓除零现场
bash /mnt/e/iOS/iboot-build/disasm-udivdi3.sh  # 反汇编 __udivdi3
```

---

*生成于 2026-11-24。*

