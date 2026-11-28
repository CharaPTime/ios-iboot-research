# 逆向出的数据结构

> 由 3 篇原始笔记合并而成；每节标题保留原文件名。

---

<!-- NAND签名页生成器.md -->
## 按 Un1box 格式生成 NAND 签名页（可用工具）

## 一、拿到了完整布局

从 `k48nand.rs` 的 `special_page()` 还原出的**特殊页结构**（4096 字节数据 + 12 字节 spare）：

| 偏移 | 内容 |
| --- | --- |
| `0x00` | magic 字符串（如 `"NANDDRIVERSIGN"`） |
| `0x10` | `hdr_ver`（u32，NANDDRIVERSIGN 用 0） |
| `0x14`..`0x33` | 8 个候选块号（u32 ×8，缺省 `0xFFFFFFFF`） |
| `0x34` | payload 长度（u32） |
| `0x38` | payload 本体 |
| spare（12 字节） | `0xA5`×10，然后 `0x00 0x00` |

NANDDRIVERSIGN 的 payload（8 字节）：

| 偏移 | 内容 |
| --- | --- |
| payload+0 | **nSig** = `0x43313130 + epoch`（`"C11" + '0'+epoch`） |
| payload+4 | **flags** = `0x4`（不加扰）或 `0x00010005`（加扰） |

## 二、已经写成可复用工具

`E:\iOS\iboot-build\make-nand-sig-page.py`：

```python
page, meta = nand_signature(epoch=1, flags=0x4, page_size=4096, cand=(0,))
```

实测输出：

```
page[0:14]  = b'NANDDRIVERSIGN'
hdr_ver     = 0
cand[0]     = 0x00000000
payloadlen  = 8
nSig        = 0x43313131   ("C11" + epoch 1)
flags       = 0x00000004
spare       = a5a5a5a5a5a5a5a5a5a5 0000
```

生成的文件：`/tmp/nand_driversign_page.bin`（4108 字节）。

## 三、一个必须说清楚的限制

这张表是 **FIL/WMR 层**（iBoot 的 NAND 文件系统层）校验的东西，它位于 **h2fmi 控制器驱动之上**。

而我们目前 iPad 2 那条线是**用假 blockdev 直接替换了 `nand_firmware` 设备**，
**绕过了整个 NAND 驱动栈** —— 所以这张签名页暂时用不上。

**它真正的用途是：等我们实现了 h2fmi（或在 FreeiBoot 里补 NAND）时，用它来构造"iBoot/FTL 认为合法"的 NAND。**

## 四、三条线现在的位置

| 线 | 状态 | 这张表的作用 |
| --- | --- | --- |
| Apple iBoot（iPad 2） | 卡在 h2fmi sequencer | 实现 h2fmi 后可用于构造合法 NAND |
| FreeiBoot（iPad 1/A4） | 已修 Thumb/ARM，卡在启动早期数据异常 | 可用于 K48 NAND 镜像生成 |
| Un1box 参考 | 已提取 NAND 签名/特殊页/VFL 布局 | — |

## 五、下一步（三选一）

| 选项 | 内容 |
| --- | --- |
| **A** | 继续 FreeiBoot 的 iPad 1 调试（数据异常，`DFAR=映射下界-4`） |
| **B** | 回到 Apple iBoot iPad 2，按 Un1box 的 FMSS/NAND 语义补 h2fmi |
| **C** | 把 FreeiBoot 改成 `IPT2G` 目标，用 Un1box 的 iPod touch 2G 机器作参考 |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `make-nand-sig-page.py` | 特殊页生成器（可直接调用） |
| `un1box/crates_lighttouch-firmware_src_k48nand.rs` | 格式来源（50 KB） |
| `/tmp/nand_driversign_page.bin` | 生成出的签名页样例 |

---

*生成于 2026-11-29。*


---

<!-- syscfg头格式.md -->
## syscfg 头格式搞清楚了（Ghidra 反编译）

## 一、`FUN_9ff16844` 的完整逻辑

```c
undefined4 FUN_9ff16844(void)
{
  if ((((*DAT_9ff168a8 == 0) &&
        (iVar3 = lookup_blockdev(...), iVar3 != 0)) &&
       (iVar4 = (*(code *)(iVar3 + 0x1c))(iVar3, &local_2c, 0x4000, 0, 0x18), 0 < iVar4)) &&
      (local_2c == DAT_9ff168ac)) {                      /* magic 检查 */
    FUN_9ff2ae78(DAT_9ff168b0, local_20, local_18, local_28, local_24);
    FUN_9ff1b5d4(iVar3, 0x2000, 0, 0x6000);              /* 再读一段 */
    *piVar1 = iVar3;
    *puVar2 = local_18;
    return 1;
  }
  return 0;
}
```

而它打印的字符串是：

```
"SysCfg: version 0x%08x with %d entries using %d of %d bytes\n"
```

参数顺序是 `(local_20, local_18, local_28, local_24)`，于是可以反推偏移：

| 偏移 | 字段 | 依据 |
| --- | --- | --- |
| +0x00 | **magic**（`0x53436667`） | `local_2c == DAT_9ff168ac` |
| +0x04 | **used bytes** | 第一个 `%d` 的对应位置（local_28） |
| +0x08 | **total bytes** | 第二个 `%d`（local_24） |
| +0x0C | **version** | `0x%08x`（local_20） |
| +0x10 | **entries** | 最后一个 `%d`（local_18） |
| +0x14 | 保留 | — |

读取长度是 **0x18 = 24 字节**，偏移 **0x4000**。

## 二、按新格式重建的 syscfg

```
+0x00  0x53436667   magic
+0x04  0x00000018   used = 24
+0x08  0x00002000   total = 8 KiB
+0x0C  0x00010000   version
+0x10  0x00000000   entries = 0
+0x14  0
```

## 三、跑出来两种结果（需要说明的不确定）

| 运行 | 假 NAND 内容 | 读桩次数 | 结束位置 |
| --- | --- | --- | --- |
| 上一轮 | magic + version + entries（字段错位） | **64 次** | 跑进 DRAM 全 0 区 |
| 这一轮 | 按正确偏移重建 | **0 次** | `wfi`（空闲等中断） |

第二行"0 次读、直接 wfi"有点反直觉：说明这次 iBoot 根本没走到 syscfg 检查函数（`FUN_9ff16844`），
而是从别的地方进入了空闲循环 —— 可能因为 entries=0 让它觉得"没有有效 syscfg"而走了 DFU/空闲分支，
也可能是本次运行的时序/中断差异。

**这一点还没定论，需要下一轮确认。**

## 四、下一步

1. 在 `FUN_9ff16844` 入口下断点，确认它是否被调用、magic 比较是否通过；
2. 若通过，单步看 `FUN_9ff1b5d4` 之后的走向；
3. 若没调用，追它是被谁调用的（`FUN_9ff1bfa0` 里出现过 `FUN_9ff16844(DAT_9ff0dc34)`）。

## 五、状态

| 项 | 状态 |
| --- | --- |
| 假 blockdev 注入 | ✅ 生效 |
| read_hook 可被调用 | ✅ 已验证（64 次那轮） |
| **syscfg 头格式** | ✅ **已从反编译还原** |
| syscfg 之后的行为 | 🟡 两轮结果不一致，待确认 |
| 下一步 | 断在 `FUN_9ff16844` 确认 |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `artifacts/ghidra_syscfg.c` | syscfg 相关函数反编译 |
| `/tmp/fake_nand2.bin` | 按正确偏移构造的假 NAND |
| `artifacts/syscfg.log` | 本轮 `-d int` + `in_asm` |
| `qemu-syscfg2.sh` | 复现脚本 |

---

*生成于 2026-11-28。*


---

<!-- syscfg条目格式确定.md -->
## syscfg 条目格式找到了（最后一项新发现）

## 一、反编译出的条目结构

`0x9FF16740` 处的函数（syscfg 条目读取器）：

```asm
0x9ff16746:  ldr r3, [pc,#0x64]     ; -> 0x9FF3B5EC（entries 计数）
0x9ff1674a:  ldr r3, [r3]
0x9ff1674c:  cmp r3, r0             ; if (entries <= index) 越界返回
0x9ff16750:  ldr r0, [pc,#0x68]     ; -> 0x9FF3B5E8（设备指针）
0x9ff16752:  lsls r3, r1, #4        ; index * 16
0x9ff16754:  lsls r2, r1, #2        ; index * 4
0x9ff16758:  ldr r5, [pc,#0x6c]     ; -> 0x9FF3B5C4（缓冲）
0x9ff1675a:  ldr r0, [r0]
0x9ff1675c:  adds r2, r2, r3        ; index * 20 (0x14)
0x9ff1675e:  add.w r2, r2, #0x4000  ; + 0x4000
0x9ff16762:  adds r2, #0x18         ; + 0x18
0x9ff16766:  movs r1, #20           ; 长度 20
0x9ff1676e:  ldr r4, [r0, #0x1c]    ; dev->read_hook
0x9ff16770:  blx r4                 ; 读 20 字节
0x9ff16772:  cmp r0, #0
0x9ff16774:  ble 越界/失败
0x9ff16776:  ldr r2, [r5]           ; 条目首字
0x9ff16778:  ldr r3, [pc,#0x70]     ; -> 0x434E5442
0x9ff1677a:  cmp r2, r3             ; 与魔数比较
```

## 二、由此得到的格式

| 项 | 值 |
| --- | --- |
| syscfg 头 | `0x4000`，0x18 字节 |
| **条目表起始** | **`0x4018`** |
| **条目大小** | **`0x14`（20 字节）** |
| **条目魔数** | **`0x434E5442`**（ASCII "CNTB"，容器表标记） |

也就是说：第 `i` 个条目在 `0x4018 + i*0x14`，首字必须是 "CNTB"。

## 三、实测结果（诚实记录）

按这个格式造了「1 个 CNTB 条目」的假 NAND，重跑：

| 指标 | 结果 |
| --- | --- |
| 读桩命中 | **0 次** |
| 结束 | `wfi`（空闲） |

和上一轮（读 64 次后跳飞）完全不同 —— 说明**数据的细微差异会让 iBoot 走不同分支**，而我们对"它到底期望什么"的理解还不完整（条目里 16 字节的其余字段含义未明）。

## 四、这一项的结论

- **格式已经确定**：`0x4018 + i*0x14`、魔数 `"CNTB"`、每条 20 字节；
- **但条目内容语义未明**：剩下 16 字节大概是"偏移/长度/类型/校验"，需要继续逆向消费者（`FUN_9ff16740` 之后的代码）才能确定；
- 另外还有一个未验证的猜想：iBoot 可能要求**多个条目**（比如分别描述 LLB/iBoot/DT/kernel 的位置）。

## 五、整个项目现在的状态

| 层 | 状态 |
| --- | --- |
| 源码仓库 / 构建 / 测试 | ✅ |
| 符号恢复（235 符号） | ✅ |
| QEMU 两台机器 + 10 余设备模型 | ✅ |
| 假 blockdev（register/lookup/结构/两设备名） | ✅ 验证到读取 |
| iPad 2：时钟/内存/I2C/NAND/DSIM/CLCD | ✅ |
| **syscfg 条目格式** | ✅ **本轮确定（0x4018+i*0x14, "CNTB"）** |
| syscfg 条目语义 | 🟡 未完全还原 |
| img3 镜像表 / 签名 | ⬜ |
| iPad 4：CP15/FMI/AIC，卡 FTL 几何 | 🟡 |

## 六、下一步

继续逆向 `FUN_9ff16740` 之后的代码（条目被读取后如何被使用），确定 16 字节字段的含义；
或者直接按"最可能的布局"（offset u32 / size u32 / type u32 / flags u32）造一条，试出正确组合。

---

*生成于 2026-11-29。*

