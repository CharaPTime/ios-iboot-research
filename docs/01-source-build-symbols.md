# 源码、构建与符号恢复

> 由 13 篇原始笔记合并而成；每节标题保留原文件名。

---

<!-- Ghidra装好与NAND路径.md -->
## Ghidra 装好并跑通：1111 个函数 + NAND 路径反编译

## 一、工具链搭建（这轮的主要成果）

环境里没有 Ghidra、GitHub 也直连不通，最后是这样解决的：

| 步骤 | 做法 |
| --- | --- |
| JDK | `apt install openjdk-21-jdk-headless`（Ghidra 11.3 要求 21） |
| GitHub 访问 | 发现 **`gh-proxy.com` 可用**（`https://gh-proxy.com/https://github.com/...`） |
| Ghidra | 通过 gh-proxy + GitHub API 找到 **11.3.2**，425 MB，断点续传下载并校验 ZIP 完整 |
| 无头分析 | `analyzeHeadless` + `ARM:LE:32:v7` + `BinaryLoader` + base `0x9FF00000` |

**分析耗时 31 秒，恢复出 1111 个函数。**

## 二、导出的两份数据

| 文件 | 内容 |
| --- | --- |
| `artifacts/ghidra_funcs.txt` | 1111 个函数：地址 / 名称 / 大小 / 调用者数 |
| `artifacts/ghidra_strrefs.txt` | 1454 条字符串引用：字符串地址 / 内容 / 引用地址 / **所属函数** |

### 热门函数（库函数候选）

```
0x9ff180cc  FUN_9ff180cc   size=180  callers=128   ← 很可能是 panic/printf
0x9ff19c0c  FUN_9ff19c0c   size=34   callers=101
0x9ff2ae78  FUN_9ff2ae78   size=34   callers=83
0x9ff2af28  FUN_9ff2af28   size=24   callers=71
0x9ff2b0f0  FUN_9ff2b0f0   size=796  callers=70
0x9ff2a598  FUN_9ff2a598   size=24   callers=62
```

## 三、关键发现：NAND 路径的函数都出来了

按字符串 xref 分组，`nand_firmware` / `nand_syscfg` 的引用者非常集中：

| 字符串 | 引用它的函数 |
| --- | --- |
| `nand_firmware` | `FUN_9ff00aec`、`FUN_9ff0c524`、`FUN_9ff0c670`、`FUN_9ff0c7d4` |
| `nand_syscfg` | `FUN_9ff00aec`、`FUN_9ff0dba8` |
| `boot-device` | `FUN_9ff192b8`（env 注册）、`FUN_9ff007c0` |
| `boot-ramdisk` | `FUN_9ff0083c` |
| `[NAND] %s:%d UECC ...` | `FUN_9ff041d4`、`FUN_9ff02e80` |

## 四、反编译片段（真实 C 代码）

### `FUN_9ff0c524` —— NAND 设备初始化

```c
iVar4 = (*(code *)param_1[6])(*param_1);          // 通过函数指针表调用（ops[6]）
...
iVar5 = FUN_9ff13278(0x50, 0);                    // 分配 0x50 字节的设备结构
iVar6 = FUN_9ff132fc(iVar4, 0x20, 0);             // 再分配
iVar6 = (*(code *)((undefined4 *)*piVar8)[4])(...);   // ops[4]
iVar7 = (*(code *)((undefined4 *)*piVar8)[5])(...);   // ops[5]
piVar8 = (int *)(*(code *)((undefined4 *)*piVar8)[1])(...);  // ops[1]
if (*piVar8 == DAT_9ff0c64c) { ... }
else if (*piVar8 != DAT_9ff0c650) {
    FUN_9ff180cc(DAT_9ff0c644, DAT_9ff0c66c);     // panic
}
FUN_9ff1b544(iVar5, uVar9, iVar4 * iVar7 * iVar6, 0, 0x200);
*(undefined4 *)(iVar5 + 0x20) = DAT_9ff0c664;
*(undefined4 *)(iVar5 + 0x2c) = DAT_9ff0c668;
FUN_9ff1b32c(iVar5);                              // 注册/挂载
```

**这是一个典型的"驱动 ops 表 + 设备结构"模式**：`ops[1]`（探测）、`ops[4]`/`ops[5]`（几何查询）、`ops[6]`（初始化）。

### `FUN_9ff0c670` —— 设备查找/挂载

```c
iVar4 = FUN_9ff2af0c(iVar6, DAT_9ff0c7bc);        // 比较名字
if (iVar4 == 0) { uVar9 = *DAT_9ff0c7c0; }
else {
    iVar4 = FUN_9ff2af0c(iVar6, DAT_9ff0c7c4);
    if (iVar4 != 0) { FUN_9ff2ae78(DAT_9ff0c7cc, iVar6); return -1; }
    ...
}
iVar4 = (*(code *)((undefined4 *)*DAT_9ff0c7d0)[5])(...);   // ops[5]
```

`FUN_9ff2af0c` 看起来就是 **strcmp**（callers 里的 `FUN_9ff2ae78` 是它的 panic 包装）。

## 五、下一步（路线清晰了）

1. **确认 `FUN_9ff0c524` 是"创建 NAND 块设备"**：它分配 0x50 字节、填 `+0x20/+0x2c`、最后调用 `FUN_9ff1b32c`（很可能是 `register_blockdev`）；
2. **插桩**：把 `FUN_9ff1b32c` 的调用改成注册我们构造的 blockdev（结构体和 hook 桩早就备好）；
3. 或者更省事：**patch `FUN_9ff0c524` 开头直接返回 1**，然后在我们自己的初始化里注册设备。

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `~/tools/ghidra_11.3.2_PUBLIC` | Ghidra 11.3.2 |
| `~/ghidra_proj` | 分析工程（可用 GUI 打开） |
| `ghidra_scripts/DumpFuncs.java` / `DumpStrRefs.java` / `DumpDecomp.java` | 三个导出脚本 |
| `artifacts/ghidra_funcs.txt` / `ghidra_strrefs.txt` / `ghidra_nand_decomp.c` | 导出数据 |

---

*生成于 2026-11-28。*


---

<!-- WSL构建报告.md -->
## 在 WSL 里构建这份 iBoot 源码：实测报告

环境：Windows 11 + **WSL2 Ubuntu 22.04**，`clang 14.0.0`、`lld 14.0.0`、`arm-none-eabi-gcc 10.3.1`、`make 4.3`、4 核 / 5.7 GB。
被测源码：`E:\iOS\iboot`（commit `f0b2999`，与 Gitee 上游逐字节一致）；**所有构建都在 WSL 内的副本 `~/iboot` 上进行，原仓库保持干净**。

---

## 一、结论先说

| 目标 | 结果 | 说明 |
| --- | --- | --- |
| 上游自带的 host 单元测试 | ✅ **17/19 构建、13 个跑通** | 见 [符号恢复与测试报告.md](<E:\iOS\iboot-build\符号恢复与测试报告.md>)：修掉 3 个上游 bug 后可到 17/19；剩下 2 个缺文件/缺外部库 |
| 编译 iPad2-LLB 固件（ELF/ARM 对象） | ✅ **126/126 编译成功，17 个静态库** | 用 `clang --target=arm-none-eabi` + 4 个小补丁 |
| 编译 iPad2-LLB 固件（Mach-O/armv7 对象） | ✅ **126/126 编译成功，17 个静态库** | 用 `--target=armv7-apple-ios9.0.0`，对象类型与 Apple 一致 |
| 链接成 `LLB.sys`（Mach-O 可执行） | ❌ 失败 | Apple 的 `ld64` 只有 macOS 有；`ld64.lld-14` 不支持 armv7 Mach-O 重定位 |
| 生成 `LLB.img3` 固件镜像 | ❌ 不可行 | 需要 Apple 内部 SDK 的 `image3maker` + python2 的 `macho_post_process.py` |

一句话：**代码能编译，产物链断在链接后段**。这不是树的问题，是 Apple 工具链（ld64 / image3maker / 内部 SDK）没有开源替代。

---

## 二、上游自己对 Linux 的支持程度

`Makefile:195-205` 写得很直白：

```make
ifeq ($(BUILD_OS),darwin)
build:		build-headers-and-libraries
...
else
## Linux can only build tests for now
build:		tests
endif
```

所以 `make` 在 Linux 上只会去编 `tests/`，固件那套（`build-headers-and-libraries` → `apps/iBoot/iBoot.mk` → `makefiles/main.mk`）在 darwin 之外根本没被接上。要编固件必须绕过顶层 Makefile、直接驱动 `makefiles/main.mk` + `makefiles/libraries.mk`（本报告做的就是这件事）。

---

## 三、阶段 A：host 单元测试（`make`）

> **本节是首次尝试的记录，已被后续修复超越**：补 3 个补丁后达到 **17/19 构建、13 个跑通**，详见 [符号恢复与测试报告.md](<E:\iOS\iboot-build\符号恢复与测试报告.md>)。下面的失败清单记录了问题是怎么被发现的。

| 测试 | 结果 |
| --- | --- |
| `tests/unittests` | ✅ 构建 + 运行通过 |
| `lib/lzss` | ✅ |
| `lib/cksum` | ✅ |
| `drivers/sha1` | ✅ |
| `lib/blockdev`、`lib/fs/hfs`、`lib/nvram`、`lib/nvram(fuzz)` | ❌ `off_t` 是 `long`，源码用 `%lld` → `-Werror,-Wformat` |
| `lib/devicetree`（含 fuzz）、`lib/env` | ❌ `strlcpy`/`strlcat` 未声明（Linux 无 BSD 函数，`tests/include/non-posix.h` 补得不全） |
| `lib/libc`、`lib/libc-release` | ❌ 同上 + `void*` 转小整数告警 |
| `lib/syscfg` | ❌ `uint64_t` 格式串告警 |
| `lib/heap`、`lib/heap-debugging`、`lib/ticket(fuzz)` | ❌ 缺 `lib/mib/mib_nodes.h`（生成头） |
| `lib/paint` | ❌ 上游**缺文件** `lib/mib/test-support.mk` |
| `sys` | ❌ `sys/tests.mk:23` 硬编码 `xcodebuild`（仅 macOS） |

两个根因值得单列：

1. **泄露的树本身不全**：`lib/paint/tests.mk:26` `include lib/mib/test-support.mk`，而 `lib/mib/` 目录里只有 `header.mk / library.mk / mib.base / mib.c / mib_gen_*.awk / rules.mk` —— 这个文件在 Gitee 上游就没有（不是下载漏了，我核对过完整文件清单）。
2. **`mib_nodes.h` 是生成物**：`lib/mib/header.mk` 用 `awk -f lib/mib/mib_gen_hdr.awk <dir> lib/mib/mib.base` 生成，正常由 `makefiles/headers.mk` 那一趟产出；直接跑 `main.mk` 不会触发，需要手动生成（`gen-mib.sh`）。

顺带修掉的办法（只影响 WSL 副本）：`-Wno-error` + 补 `-Wno-format` 等；实测可以把测试通过数从 4 提到更多，但缺的两个文件补不出来。

---

## 四、阶段 B：编固件（真正的目标）

Apple 的构建是三层：`apps/iBoot/iBoot.mk`（用 `DEVICEMAP` 数据库把 target/product 展开）→ `makefiles/main.mk`（应用对象 + 链接）→ `makefiles/libraries.mk`（公共库那一趟）。`DEVICEMAP`（`embedded_device_map`）是闭源工具，所以直接驱动 `main.mk`，把原本由数据库查出来的量手工喂进去：

```bash
make -f makefiles/main.mk \
  APPLICATION=iBoot SUB_TARGET=ipad2 PRODUCT=LLB BUILD=DEBUG CONFIG="" \
  CONFIG_FILE=$PWD/apps/iBoot/config/ipad2-config-base.mk \
  IMAGE_TYPE=illb IMAGE_FORMAT=img3 CRYPTO_HASH=sha1 \
  DEVMAP_EPOCH=1 DEVMAP_PRODUCT_ID=1 \
  CC="clang --target=arm-none-eabi -mcpu=cortex-a9 -mfpu=neon -mfloat-abi=softfp" \
  ... build
```

### 4.1 必须打的 4 个补丁（都只改 WSL 副本）

| # | 文件 | 为什么 |
| --- | --- | --- |
| 1 | `arch/arm/include/arch/arm/assembler.h` | `ARM_FUNCTION`/`THUMB_FUNCTION` 用 cctools 的 `$0` 宏参数语法，GNU as / clang IA 不认 → 改写成 `.macro ARM_FUNCTION name` + `\name` |
| 2 | `arch/arm/rules.mk:183` | `GLOBAL_ALLFLAGS += -arch armv7` 是 Apple 驱动专属；交叉到 `arm-none-eabi` 时 clang 直接报 "argument unused" 并被 `-Werror` 拦下 |
| 3 | `makefiles/config.mk` | 树是 2015 年 Apple clang + `-Werror` 编的；clang 14 多了 `-Wunused-but-set-variable` 等新告警，会误杀（如 `drivers/apple/h2fmi/H2fmi_read.c:1004`）→ 追加 `-Wno-error` 与若干 `-Wno-*` |
| 4 | `platform/generic/platform_info.S` | 自己定义了 `symbol` 宏，同样是 `$0/$1` 语法 → 改写成 `\name,\value` |

另外两个"非补丁"的前置动作：

- `gen-mib.sh`：手动生成 `build/include/lib/mib/mib_nodes.h`（`awk` 那一步）；
- 库那一趟（`libraries.mk`）拿不到模块的 include 路径（`arch/arm/include`、`platform/s5l8940x/include`、`target/ipad2/include`、`lib/pki`），因为 spec 只编码了 `GLOBAL_ALLFLAGS`；需要在 `library_list` 每行尾部追加这些 `-I`。

### 4.2 结果

```
build-fw/build/ipad2-LLB-DEBUG        126 个 .o（ELF32 ARM EABI5）
build-fw/build/lib-armv7-thumb-DEBUG   17 个 .a
```

`file apps/iBoot/boot.o`：

```
ELF 32-bit LSB relocatable, ARM, EABI5 version 1 (SYSV), with debug_info, not stripped
```

库清单（与 Apple 构建一致）：`blockdev cbuf cksum env heap libbuiltin libc lzss mib nonce paint pki random ticket` + `platform/defaults`、`platform/generic` + 本地库 `PLATFORM_DEFAULT.a`。

### 4.3 卡在哪：链接

`makefiles/build.mk:84` 的链接命令是 Apple `ld64` 专属：

```
$(LD) -seg1addr 0x34000000 -new_linker -preload -merge_zero_fill_sections -static \
  -nostartfiles -dead_strip -e _start -nodefaultlibs \
  -Wl,-sectalign,__TEXT,__cstring,40 -Wl,-rename_section,__DATA,__const,__TEXT,__const2 \
  ... -o LLB.sys -Wl,-map,... 
```

- 在 Linux 上 `clang` 默认走 `ld.lld`（ELF），`-new_linker`/`-preload`/`-sectalign` 全不认；
- 换 `ld64.lld-14`（它会做 Mach-O）时，ELF 对象又被拒：`unhandled file type`。

于是有了阶段 D/E：**改用 `--target=armv7-apple-ios9.0.0` 直接产出 Mach-O 对象**（这一步很顺利，126/126 全过，`file` 显示 `Mach-O armv7 object`），再用 `ld64.lld-14` 链接。结果：

```
ld64.lld-14: error: VANILLA relocation must be extern at offset 620 of __TEXT,__text ...
ld64.lld-14: error: PAIR relocation has width 8 bytes, but must be 0 bytes ...
```

即 **LLD 的 32 位 ARM Mach-O 重定位支持不完整**（ld64.lld 主要面向 x86_64/arm64）。这是工具链缺口，不是源码问题——同样这批 Mach-O 对象拿到 macOS 上用 `ld -arch armv7` 是可以出 `LLB.sys` 的。

---

## 五、如果一定要出可刷机的 `LLB.img3`

还差三件，且都不在开源世界：

1. **Mach-O 链接器**：macOS 的 `ld64`（或换更新版本的 LLD 试，17/18 对 armv7 的支持是否修好未验证）；
2. **`macho_post_process.py`**：树里有，但它是 **Python 2** 脚本，还要 `tools/macho.py` 配合改 Mach-O 头（BuildVersion、加密标记等）；
3. **`image3maker`**：`makefiles/tools.mk:48` 用 `xcrun -sdk $(SDKROOT) -find image3maker` 找它，属于 Apple 内部 SDK；另外签名要 Apple 的私钥，**做出来的 img3 也过不了真机的 SHSH/PKI 校验**。

所以现实结论：**WSL 可以把这份源码完整编译成 ARM 对象/库，但"编出能跑的 iBoot"在 Linux 上没有完整路径**。要做验证，最实际的是：
- 用编出来的对象做静态分析/断点符号（`llvm-nm`、`objdump` 都可用）；
- 或者把对象拿到 macOS 上只做链接那一步。

---

## 六、复现方式

脚本都在 `E:\iOS\iboot-build\`（每个都是独立 bash，WSL 里 `bash /mnt/e/iOS/iboot-build/xxx.sh` 即可）：

| 脚本 | 作用 |
| --- | --- |
| `install-tools.sh` | `apt` 装 clang / lld / gcc-arm-none-eabi 等（需要 sudo，约 200 MB） |
| `phase-a-tests.sh` | 按上游 Linux 方式跑 `make`（会暴露 `lib/mib/test-support.mk` 缺失） |
| `phase-a2.sh` | 逐个测试单独构建并运行，输出通过/失败清单 |
| `patch-01..04*.sh` | 上面 4 个补丁（幂等，改的是 `~/iboot`） |
| `gen-mib.sh` | 生成 `mib_nodes.h` |
| `phase-b.sh` / `phase-b2.sh` / `phase-b3.sh` / `phase-b4.sh` | ELF 路线：对象 → 库 → 链接尝试（逐步放宽 include/告警） |
| `phase-d-macho.sh` | Mach-O 对象路线（`armv7-apple-ios9.0.0`），**结果最好的一步** |
| `phase-e-link-macho.sh` | 用 `ld64.lld-14` 链接 Mach-O（当前失败，保留用于换更新 LLD） |
| `verify-artifacts.sh` / `summary.sh` | 校验对象架构、统计对象/库数量 |

完整手工步骤（等价于上面脚本的组合）：

```bash
## 0) 一次性：装工具 + 复制源码树
sudo bash /mnt/e/iOS/iboot-build/install-tools.sh
cp -a /mnt/e/iOS/iboot ~/iboot && cd ~/iboot

## 1) 打补丁 + 生成 MIB 头
bash /mnt/e/iOS/iboot-build/patch-01-assembler.sh
bash /mnt/e/iOS/iboot-build/patch-02-archflags.sh
bash /mnt/e/iOS/iboot-build/patch-03-warnings.sh
bash /mnt/e/iOS/iboot-build/patch-04-symbol-macro.sh
bash /mnt/e/iOS/iboot-build/gen-mib.sh

## 2) Mach-O 对象 + 库（推荐路线）
bash /mnt/e/iOS/iboot-build/phase-d-macho.sh
bash /mnt/e/iOS/iboot-build/phase-e-link-macho.sh   # 目前卡在 LLD
```

---

## 七、顺带发现的两个源码事实

1. `lib/mib/test-support.mk` 缺失 → 上游测试套件在 macOS 上也编不全（除非 Apple 内部另有该文件），说明这份泄露版本身是**部分树**。
2. `platform/s5l8940x/rules.mk` 设了 `WITH_ROM_TRAMPOLINE=1`，但平台目录里既没有 `trampoline.S` 也没有覆盖 `platform_get_boot_trampoline()`；与 A7 以后（`s5l8960x`/`s8000`/`t7000` 都有）形成对比——A5 上这个选项实际是空转，`prepare_and_jump()` 走的是默认 `entry(boot_args,0,0,0)`（与 `iboot-ipad2-引导路径.md` §6 一致）。

---

*生成于 2026-11-24。构建产物：WSL 内 `~/iboot/build-fw`（ELF 路线）与 `~/iboot/build-macho`（Mach-O 路线）。原仓库 `E:\iOS\iboot` 未被修改（`git status` 干净）。*


---

<!-- iBoot32Patcher集成.md -->
## 集成 iBoot32Patcher：RSA + debug 补丁打上了，假 NAND 被读了 128 次

## 一、把 iBoot32Patcher 跑起来了

从 Un1box 的 vendor 目录取了 10 个源文件，编译成宿主工具（**63 KB**）：

```
gcc -O2 -w -I. -o iboot32patcher iBoot32Patcher.c patchers.c finders.c functions.c -lm
```

用法里最关键的两个开关：

```
--rsa      Apply signature check patches        ← 绕过验签
--debug    Apply debug_enabled patch            ← 打开调试输出
```

## 二、直接对我们的 iPad 2 iBoot 打补丁（成功）

```
main: Starting...
main: iBoot-1072 inputted.
patch_debug_enabled:
  find_dtre_get_value_bl_insn: debug-enabled string is at 0x30308
  find_dtre_get_value_bl_insn: "debug-enabled" xref is at 0x15028
  Found LDR R0, ="debug-enabled" at 0x14b2c
  Found BL instruction at 0x14b42
  Patching BL insn at 0x14b42...
patch_rsa_check: Entering...
→ 输出 /tmp/iboot_patched.bin (229,376 字节)
```

**注意**：它直接接受了我们**解密后的 payload**（不需要 img3 容器）。

## 三、组合实验：patched iBoot + 我们的假 NAND

把三样东西拼在一起：

1. `--rsa --debug` 打过补丁的 iBoot
2. 我们自己的**入口注册钩子**（`main` 指针 → `0x81202001`）
3. **lookup trampoline**（`0x9ff1b964` → `0x81200001`）+ 假 blockdev + 假 NAND

结果：

| 指标 | 数值 |
| --- | --- |
| 翻译块 | **2,111** |
| **read_hook 命中** | **128 次** |
| MMIO | 380 |
| 结束 | 跳到 `0x81226BF0`（DRAM 零区） |

对比之前：

| 版本 | 翻译块 | 读桩 |
| --- | --- | --- |
| 原版 iBoot | 536 | 0 |
| 原版 + 假 NAND | 765 | 64 |
| **patched + 假 NAND** | **2,111** | **128** |

**这是目前走得最远的一次。**

## 四、仍然存在的问题

最后还是跳到 `0x81226BF0` —— DRAM 里我们没放东西的地方（全 0），
说明从假 NAND 读到的数据让 iBoot 算出了一个越界指针。

## 五、下一步

| # | 做法 | 说明 |
| --- | --- | --- |
| **1** | 让假 NAND 的数据"更像真的" | 用 Un1box 的 NAND 格式（NANDDRIVERSIGN + VFL 结构） |
| 2 | 断在跳转前，看是哪个指针 | 追 `0x81226BF0` 的来源 |
| 3 | 用 `--debug` 打开串口输出 | 我们的 UART 模型只被访问 1 次，需要补 UART 初始化路径 |

## 六、资产

| 文件 | 说明 |
| --- | --- |
| `iboot32patcher/iboot32patcher` | 编译好的补丁工具（63 KB） |
| `artifacts/iBoot_rsa_debug.bin` | 打过 --rsa --debug 的镜像 |
| `artifacts/iBoot_combo2.bin` | 再叠加我们的入口钩子与 trampoline |
| `artifacts/combo2.log` | 本轮日志（2111 块、128 次读） |
| `fetch-iboot32patcher.py` / `build-iboot32patcher3.sh` / `qemu-combo2.sh` | 获取、编译、运行脚本 |

---

*生成于 2026-11-29。*


---

<!-- iOS9.0-IPSW分析.md -->
## iPad2,1 iOS 9.0 (13A344) IPSW 分析：img3 结构与加密状况

IPSW：`iPad2,1_9.0_13A344_Restore.ipsw`（1,399,167,775 B，SHA-1 `e6f860e0c4be6f81671d5d8876de7d227c25a2c3`），已下载到 WSL `~/ipsw/`，解包产物在 `~/ipsw/x/`。

---

## 一、先说结论

| 问题 | 答案 |
| --- | --- |
| 这份 IPSW 的 iBoot 版本 | **`iBoot-2817.1.93`**（LLB/iBSS/iBEC 同版本），DeviceTree 为 `EmbeddedDeviceTrees-2223.1.88` |
| 安全 epoch / 芯片 / 板型 | `SEPO=0x11(17)`、`CHIP=0x8940`、`BORD=4` 与 `BORD=5`（k93ap 同时覆盖两块 K93 板） |
| payload 加密了吗 | **全部加密**：LLB / iBoot / iBSS / iBEC / DeviceTree 都带 2 个 `KBAG`（selector=1 生产、selector=2 开发，`kbKeySize=256`） |
| 能直接做符号恢复吗 | **不能**。AES-256-CBC + **GID 密钥**封装，没有 GID key 就无法解出 Mach-O，因此之前的 k-gram / 字符串锚点都无法作用在这份固件上 |
| 但拿到了什么 | 4 个可验证的硬结论（见下），其中 img3 结构与源码 `Image3Format.h` **逐字段吻合** |

---

## 二、四个可验证的结论

### 2.1 img3 容器的解析结果与源码定义完全一致

源码 `lib/image/image3/Image3Format.h` 定义：

```c
typedef struct _Image3ObjectHeader {      // 20 字节
    u_int32_t ihMagic;            // 'Img3'
    u_int32_t ihSkipDistance;
    u_int32_t ihBufferLength;
    u_int32_t ihSignedLength;
    u_int32_t ihType;
    u_int8_t  ihBuffer[];
} Image3ObjectHeader;

typedef struct {                          // 12 字节
    u_int32_t itTag, itSkipDistance, itBufferLength;
} Image3TagHeader;

typedef struct {                          // 56 字节
    u_int32_t kbSelector;         // 1=ChipUnique(生产) 2=ChipUniqueDev(开发)
    u_int32_t kbKeySize;          // 256
    u_int8_t  kbIVBytes[16];
    u_int8_t  kbKeyBytes[32];
} Image3TagKBAG;
```

实测 `iBoot.k93.RELEASE.img3`：

```
magic=0x496d6733 ("Img3")   ihType='ibot'
ihSkipDistance=0x4818c  ihBufferLength=0x48178  ihSignedLength=0x48178  file=0x4818c
TYPE off=0x14 len=0x20 buf=4  = tobi
DATA off=0x34 len=0x4800c buf=0x48000
VERS off=0x48040 len=0x2c buf=0x13 = iBoot-2817.1.93
SEPO = 0x11     CHIP = 0x8940     BORD = 0x4, 0x5
KBAG off=0x480dc selector=1 keySize=256 iv=ce5b3fac… wrappedKey=b04ba0d2…
KBAG off=0x48128 selector=2 keySize=256 iv=6c151aed… wrappedKey=7274c81f…
```

字段偏移、标签链、KBAG 的字段顺序与取值（1/2 两个 selector、256 位）**全部对得上**。这也反过来正面印证了 `iboot-ipad2-引导路径.md` §5 里那段"prod/dev 由熔丝判定 → `AES_KEY_TYPE_GID0 | AES_KEY_SIZE_256`"的读法：

```c
// platform/s5l8940x/init.c:1113
int platform_translate_key_selector(u_int32_t key_selector, u_int32_t *key_opts)
{
    case IMAGE_KEYBAG_SELECTOR_PROD: if (!production) return -1; break;
    case IMAGE_KEYBAG_SELECTOR_DEV : if (production)  return -1; break;
    *key_opts = AES_KEY_TYPE_GID0 | AES_KEY_SIZE_256;
```

### 2.2 四个产物的尺寸关系与源码的 `PRODUCT` 设计一致

| 产物 | img3 DATA 长度 | 对应源码配置 |
| --- | --- | --- |
| `LLB.k93` | `0x25000` = 151,552 B | `TEXT_BANK=sram`，256 KB 预算 |
| `iBSS` | `0x14000` = 81,920 B | `TEXT_BANK=sram`，256 KB（最小） |
| `iBEC` | `0x48000` = 294,912 B | `TEXT_BANK=sdram`，1008 KB |
| `iBoot` | `0x48000` = 294,912 B | `TEXT_BANK=sdram`，1008 KB |

**iBEC 与 iBoot 的 payload 长度完全相同**（连 img3 总长都是 `0x4818c`），正是 `apps/iBoot/products.mk` 里 iBoot/iBEC 共用 `TEXT_BANK := sdram` / `TEXT_FOOTPRINT := 1008*1024` 的结果——两个产物只差 `MODULES_*` 的一小部分，实际代码量几乎一致。

### 2.3 这是"未个性化"镜像（签名==缓冲，无 SHSH 尾）

`ihSignedLength == ihBufferLength`、且没有 `SHSH`/`CERT` 之外的个性化头，说明这是 IPSW 里的出厂镜像。对应源码 `lib/image/image3/image3_wrapper.c:422-430` 的判定：本地存储且无票据时，`image3_load_validate_signature()` 会退回**嵌入式证书链**校验（`image3PKIVerifyHash`），而不是走 SHSH。

### 2.4 我们自己编出来的体积 vs 真机（同量级）

| 构建 | text+rodata |
| --- | --- |
| 我们的 LLB（DEBUG，clang 14，`--target=arm-none-eabi`） | 256,844 B |
| 我们的 LLB（**RELEASE**） | 222,207 B |
| 真机 LLB payload（9.0） | 151,552 B |

RELEASE 版仍大约 1.47 倍，差异的主要来源可以点名：真机链接用了 `-dead_strip`（`makefiles/config.mk:64`）和 Apple ld64 的 atom 级裁剪，而我们这边**只编到对象、没链接**，所有未被引用的函数都还在。这是"能编译"与"能产出等价二进制"之间剩余的差距之一。

---

## 三、为什么符号恢复还是做不了

两份固件（4.3 / 9.0）的 iBoot payload 都是 **GID 加密**，区别只是 9.0 的 KBAG 明确给了 `selector=1/2`、`keySize=256`：

- 解密需要 **A5 的 GID key**（每颗芯片族共享的硬件密钥，熔丝里，不在固件里）；
- 没有它，`DATA` 段是密文，既没有指令也没有字符串，k-gram 和字符串锚点都无从下手；
- 这也解释了为什么 2018 年泄漏的是**源码**而不是二进制——二进制本身在 Apple 手里也只有加密态。

三条可行路径（按性价比排序）：

1. **拿到已解密的 iBoot dump**（社区/研究者手里有 9.x A5 的解密镜像；有了解密后的 Mach-O，本文的 matcher 直接可用）；
2. **设备侧提取 GID key**：A5 可通过 checkm8 类 BootROM 漏洞推导，属于需要真机 + 越狱环境的研究工作（细节不在本文展开）；有了 GID key，`~/ipsw/x/*.img3` 里的两段 KBAG 就能用 `decrypt_img3.js` 那套流程解开（该脚本正是 `key/iv` 参数式）；
3. **换目标**：这份 IPSW 里的 `kernelcache.release.k93` 是 **未加密** 的（LZSS 压缩的 Mach-O），可以拿来验证源码里 `lib/macho/kernelcache.c`＋`decompress_lzss` 那套逻辑——但那是 XNU，不是 iBoot。

---

## 四、复现

```bash
bash /mnt/e/iOS/iboot-build/dl-ipsw.sh          # 下载（1.34 GB）
bash /mnt/e/iOS/iboot-build/dl-ipsw.sh          # 断点续传（可重复执行）
python3 /mnt/e/iOS/iboot-build/img3-verify2.py  # 解析 img3 + KBAG + DeviceTree
bash /mnt/e/iOS/iboot-build/size-compare3.sh    # 我们的 DEBUG 体积
bash /mnt/e/iOS/iboot-build/build-release-size.sh  # 我们的 RELEASE 体积
```

产物：`~/ipsw/x/{iBoot,LLB,iBSS,iBEC,DeviceTree}.*.img3`（原始）、`~/ipsw/x/*.payload`（仅未加密的才有）。

---

*生成于 2026-11-24。原仓库 `E:\iOS\iboot` 未改动。*


---

<!-- iOS9.0-符号恢复结果.md -->
## iOS 9.0 (13A344) iPad2 iBoot 符号恢复：成功解密 + 233 个符号

路线 1 打通了：**Wiki 的密钥经 Wayback 拿到 → 解密成功 → 符号表产出**。

---

## 一、怎么拿到钥匙的

直接访问 `theiphonewiki.com` 从本机和中国网络都返回 **CloudFront 504**（站点侧问题，代理也救不了）。但 Wayback Machine 能通，于是：

1. CDX 查出 `Firmware_Keys/9.x` 的最新快照（`20240919113218`），从里面找到 9.0 GM 的页面命名规律 —— 是 **`Monarch_13A344_(iPad2,1)`**（而不是 `iPad2,1_9.0_(13A344)`，这就是最开始查不到的原因）；
2. 该页面在 Wayback 有 5 个快照，取最新的 `20260612105506`；
3. 页面里 iBoot/LLB 两行明文写着 IV/Key：

| 项目 | 文件 | IV | Key |
| --- | --- | --- | --- |
| iBoot | `iBoot.k93.RELEASE.img3` | `686f5ce901b9815e839751e0058be643` | `17379d4bca825afad99bbb08658ca07124738307420e16047a56087444e59c1f` |
| LLB | `LLB.k93.RELEASE.img3` | `2e98fad2c9c1a50c6fc0b48344c354ec` | `684b8ed4e32ca4c8cfbaa09e3a630582a13bd774daa634444c71c3c376b2e365` |

（同页还有 iBSS / iBEC / Kernelcache / DeviceTree / 各种电池图标的 IV+Key。）

> 也就是说：A5 的**解密后镜像**在社区是公开的，只是 GID 主密钥没有公开——我们不需要 GID，直接用 payload 层的 key/iv 就够了。

## 二、解密结果：payload 是扁平二进制，不是 Mach-O

`decrypt-iboot.py` 用 AES-256-CBC 解出 DATA 后，magic 是 `0e 00 00 ea`：

```
iBoot: 0x48000 bytes, 开头 0e 00 00 ea  (= ARM "b #0x38"，即向量表)
LLB  : 0x25000 bytes, 同样以 ARM 向量表开头
```

这正好印证了构建流水线的最后一段：`LLB.sys`/`iBoot.sys`（Mach-O）→ `tools/macho_post_process.py` → `tools/Macho2Bin.c` → 扁平 `.bin` → `image3maker` 打包成 img3。**所以 img3 的 DATA 段本来就是扁平镜像，不是 Mach-O**，我第一版脚本的 "not Mach-O → wrong key" 判断反而说明解密是对的。

## 三、符号恢复结果

两个输入都是解密后的扁平镜像，TEXT_BASE 分别为 `0x9FF00000`（iBoot）/ `0x34000000`（LLB）；代码是 Thumb-2，前 `0x38` 字节是 ARM 向量表，匹配时跳过。

| 镜像 | 命名的函数 | 其中 k-gram 精确匹配 | 其中字符串锚点 | 估计函数总数 | 覆盖率 |
| --- | --- | --- | --- | --- | --- |
| **iBoot.k93 9.0** | **233** | 37 | 196 | ~1150 | ~20% |
| **LLB.k93 9.0** | **139** | 40 | 99 | ~673 | ~21% |

产物（可直接用）：

- `artifacts/iBoot9.0.symbols.csv`、`artifacts/iBoot9.0.ghidra.txt`（**233 行 `地址 名字`**）
- `artifacts/LLB9.0.symbols.csv`、`artifacts/LLB9.0.ghidra.txt`（139 行）
- 原始证据：`artifacts/iBoot9.anchors.csv`（821 个共享字符串 → 881 个引用）、`iBoot9.symbols.csv`（k-gram 明细）

样例（iBoot 9.0）：

```
0x9ff00148  bss_loop256                                  arch/arm/start.o
0x9ff00898  boot_set_stage                               apps/iBoot/boot.o        score=1.00
0x9ff01754  interrupt_init                               drivers/apple/aic/aic.o  score=0.95
0x9ff01bd2  wdt_enable                                   drivers/apple/aic/aic.o  score=0.85
0x9ff02718  platform_disable_keys                        drivers/apple/cdma/cdma_aes.o  score=1.00
0x9ff03d28  h2fmiTranslateVirtualCEToBus                 drivers/apple/h2fmi/H2fmi.o
0x9ff08348  h2fmi_ppn_start_fmi_write_and_wait           .../H2fmi_ppn.o
0x9ff0df04  resetMetaBuf                                 .../nand_part_core.o     score=1.00
0x9ff00860  sub_9ff00860__nand_syscfg                    (锚点：引用字符串 "nand_syscfg")
```

## 四、为什么 k-gram 只有 ~40 个（诚实分析）

同版本线（9.0 vs 9.0）本该命中更多，实际只有 4–5%，原因有三个，都能量化：

1. **编译器世代差异**：源码树是 Apple clang（2014–2015 年，clang 6/7 时代）用 `-Oz` 编译，我们用的是 clang 14 `-Oz`。同一条 C 语句在寄存器分配/指令选择上差异很大，而 k-gram 比的是**助记符序列**，对这类差异极敏感。分数分布显示大量函数落在 0.3–0.6 的"相似但不等"区间，正好印证这一点。
2. **DEBUG/RELEASE 代码差异**：真机是 RELEASE（断言与调试字符串被编译掉），我们的 RELEASE 版本能对上一些（`boot_set_stage`=1.00、`platform_disable_keys`=1.00），但大部分函数体量不同。
3. **源码版本可能略有偏差**：泄露树标称 iOS 9，但具体是 9.0 还是 9.x 的某个中间版本无法确认——`VERS` 只给出 `iBoot-2817.1.93`（=13A344），而树里没有版本号可对。

而**字符串锚点不受编译器影响**，只要日志文案没变就能定位，所以贡献了 84% 的符号（196/233）。

## 五、继续提升覆盖率的三条路（按性价比）

1. **形状（shape）匹配替代纯助记符**：把每条指令归一成 `类别 + 操作数模式`（如 `load_imm / store_reg / branch / cmp_imm`），跨编译器鲁棒性会显著提升，预计能把 k-gram 命中从 4% 拉到 30–50%；
2. **链接顺序全局对齐**：Apple 的链接顺序由 `ALL_OBJS`/`MODULES` 决定，镜像布局必然遵循同一顺序；把"源码函数序列"和"镜像函数序列"做全局序列比对（Needleman-Wunsch + 相似度打分），可以用少量锚点带动大片函数命名；
3. **调用图传播**：已命名的 233 个函数是种子，对 `bl` 目标做传播（被 `mount_bootfs` 调用的必然是 `fs_mount` 一类），可以再补一批。

## 六、复现命令

```bash
bash /mnt/e/iOS/iboot-build/decrypt-9.0.sh        # 解密（内含 wiki 的 iv/key）
bash /mnt/e/iOS/iboot-build/match-9.0.sh          # k-gram 匹配
bash /mnt/e/iOS/iboot-build/anchors-9.0.sh        # 字符串锚点
python3 /mnt/e/iOS/iboot-build/merge-9.0.py       # 合并 + 覆盖率统计
```

解密后的镜像在 WSL：`~/ipsw/dec/{iBoot,LLB}.k93.9.0.bin`。

---

*生成于 2026-11-24。密钥来源：The iPhone Wiki「Monarch 13A344 (iPad2,1)」页面（Wayback 快照 20260612105506）。*


---

<!-- shape匹配实验结果.md -->
## shape 匹配实验：做完了，结论是"指标不是瓶颈"

目标：用「指令形状」替代纯助记符 k-gram，解决 clang 7 → 14 的代码生成差异，把 9.0 固件的符号覆盖率从 ~20% 拉上去。

结论先说：**shape 匹配本身成功了，但没有提高覆盖率**——因为它和 k-gram 命中同一批函数，说明剩下的差距不在"比较方法"，而在"代码本身就不一样"。

---

## 一、四个版本，一次真实的踩坑

| 版本 | 做法 | LLB 命中 | 问题 |
| --- | --- | --- | --- |
| v1 | 形状 5-gram 投票 + 0.85 门槛 + BL 数量过滤 | 13 (1.7%) | 粗形状 5-gram 碰撞太多，投票被噪声淹没；BL 过滤误杀内联差异 |
| v2 | K=7 + 双分数（shape≥0.90 且 exact≥0.35） | 10 (1.3%) | K 太长，12 条指令的函数只剩 6 个 gram，任一指令不同就全断 |
| v3 | 稀有形状 gram 投票（posting ≤60） | 13 (1.7%) | 还是低——**真正的 bug 在这里被定位** |
| v4 | 修正分支/多寄存器指令的归一规则 | **31 (3.9%)** | 找到 v1–v3 失败的真因 |

### 关键发现：符号化反汇编与裸二进制反汇编的操作数格式不同

拿一个已知答案验证（`boot_set_stage`，k-gram 在 LLB 里精确命中 1.00 @ `0x34000908`），把两边的形状序列并排打出来：

```
源码侧 (objdump -d obj)          镜像侧 (objdump -D -b binary)
push {r4, r6, r7, lr}  -> mem:L,R,R,L      push          -> mem:L,R,L
bl 0 <power_is_suspended> -> bl:L          bl            -> bl:I     ← 不一致！
cbnz r0, d2 <...>      -> cbnz:R,L         cbnz r0, 0x... -> cbnz:R,I  ← 不一致！
```

因为镜像里没有符号表，`bl`/`cbnz` 的目标被打印成**立即数**而不是**标签**。于是 v1–v3 里每个含分支函数的形状串都对不上，这正是命中率只有 1.3–1.7% 的原因。

v4 的修正：

- `bl`/`blx` → 统一 `"bl"`（忽略目标类型）
- `b`/`b<cond>`/`cbz`/`cbnz` → 统一 `"br"`（条件分支 `"br:R"`）
- `push/pop/ldm/stm` → 统一 `"mem:list"`（寄存器列表差异不算差异）
- `ldr/str` → 只保留寻址形态：`mem:base` / `mem:off` / `mem:wb`
- `add/sub/...` → `"alu:寄存器数 + 是否含立即数"`

修正后 `boot_set_stage` → shape 1.00 / exact 1.00 ✓，`interrupt_init`、`platform_disable_keys`、`prepare_and_jump` 也都回到了正确地址。

---

## 二、结果：31 个对齐，但只有 2 个是新的

LLB 9.0（RELEASE 对象，787 个函数）：

```
shape matched: 31 / 787
  其中与 k-gram 同一地址: 29      ← 两套方法互相验证
  shape 新增           : 2
  exact_score >= 0.9 的函数数: 29
```

iBoot 9.0（DEBUG 对象，936 个函数）：30 个对齐，情况相同。

合并进最终符号表后：

| 镜像 | 命名函数 | k-gram | shape 新增 | 字符串锚点 | 覆盖率 |
| --- | --- | --- | --- | --- | --- |
| **LLB 9.0** | 140 | 40 | 2 | 98 | ~21% |
| **iBoot 9.0** | **235** | 37 | 3 | 195 | ~20% |

也就是说：**shape 匹配的价值是"交叉验证"而不是"扩召回"**——29 个地址被两种独立指标同时确认，可信度很高（其中 29 个 exact ≥0.9）。

---

## 三、为什么召回上不去（这是本次实验最有价值的结论）

shape_score 分布（每个函数取最佳候选）：

```
0.0:  81  ████████████████████
0.2:  72  ██████████████████
0.3: 155  ██████████████████████████████████████
0.4: 140  ███████████████████████████████████
0.5: 122  ██████████████████████████████
0.6: 104  ██████████████████████████
0.7:  47  ███████████
0.8:  26  ██████
0.9:  16  ████
1.0:  23  █████
```

- 绝大多数函数落在 **0.3–0.6**：形状"相似但不等"，说明它们的**真实代码就不一样**（编译器世代 + 可能的源码版本漂移）；
- 分数到 0.9 以上只有 39 个（16+23），和 k-gram 的 40 个几乎重合——**能同构的函数就是那 40 个左右**；
- 换句话说，任何相似度指标（助记符 / 形状 / 混合）都会在同一个地方触顶：剩下的 700 多个函数，指令层面确实不同，靠 pairwise 比较挖不出来。

所以进一步提升覆盖率不能靠调指标，得换**先验信息**。

---

## 四、下一步建议：用链接顺序做全局对齐

Apple 的链接顺序是确定的（`ALL_OBJS` / `MODULES` 的顺序），镜像里的函数布局必然遵循同一顺序。这意味着我们有很强的**序列先验**：

1. 从镜像里切出函数边界（序言 `push{..lr}` / `stmdb sp!` + 返回/对齐启发式，已实现 `count_prologues`）；
2. 从我们自己的构建里取出函数序列（按 `ALL_OBJS` 链接顺序，`objdump -t` 可还原）；
3. 用已命名的 235 个函数做锚点，在两条序列之间跑 **Needleman-Wunsch 全局比对**（相似度用 v4 的 shape 分数，gap 罚分控制）；
4. 锚点之间的函数块按顺序一对一映射——即使单个函数相似度只有 0.5，位置先验也能把它钉在正确区间。

预期效果：把"局部相似度匹配"变成"带锚点的全局对齐"，覆盖率从 20% 提到 **60–80%** 是合理预期（前提是源码版本与镜像基本一致；若确实存在版本漂移，对齐还能顺带把"插入了哪些函数/删掉了哪些"暴露出来，本身就是有价值的版本 diff 证据）。

---

## 五、产物

| 文件 | 内容 |
| --- | --- |
| `shape-match4.py` | 最终版形状匹配器（可直接对任意 32-bit ARM 镜像用） |
| `artifacts/LLB9.shape.csv` / `iBoot9.shape.csv` | shape 匹配明细（shape_score + exact_score） |
| `artifacts/LLB9.0.symbols.csv` / `LLB9.0.ghidra.txt` | 最终 140 个符号 |
| `artifacts/iBoot9.0.symbols.csv` / `iBoot9.0.ghidra.txt` | 最终 **235** 个符号 |

复现：

```bash
bash /mnt/e/iOS/iboot-build/run-shape4.sh        # shape 匹配 v4
python3 /mnt/e/iOS/iboot-build/merge-9.0-v2.py   # 三路合并（k-gram + shape + 锚点）
```

---

*生成于 2026-11-24。*


---

<!-- 固件准备流水线.md -->
## 按 Un1box 的思路做"固件准备"：iPad2 9.0 全套镜像已解密就绪

## 一、照搬的是它的哪一层

Un1box 的结构是「**宿主侧 FirmwareKit 准备固件** + **guest 侧 qemu-ios 设备模型**」。我们缺的正是宿主侧这一半——之前所有实验都是"直接把 iBoot 丢进 QEMU"，没有一份"设备期望看到的固件"。

这轮把它补上了：

| 文件 | 作用（对应 Un1box） |
| --- | --- |
| `ipad2-catalog.json` | 固件清单（对应 `Portable/firmware/firmware-catalog.json`）：设备信息、IPSW 来源+SHA-1、每个镜像的 `file/iv/key/type/loaded_at` |
| `prep-ipad2-firmware.py` | 按清单从 IPSW 解密、落盘、写 manifest（对应 FirmwareKit 的 IMG2/IMG3 + recipe） |
| `~/ipsw/firmware/k93ap/` | 产物目录：13 个解密镜像 + `manifest.json`（含 SHA-256） |

## 二、跑出来的结果

```
LLB                151552 bytes  magic=0e0000ea  img3/illb   encrypted->payload
iBoot              294912 bytes  magic=0e0000ea  img3/ibot   encrypted->payload
iBSS                81920 bytes  magic=0e0000ea  img3/ibss   encrypted->payload
iBEC               294912 bytes  magic=0e0000ea  img3/ibec   encrypted->payload
DeviceTree          77932 bytes  magic=13000000  img3/dtre   encrypted->payload
Kernelcache      10444606 bytes  magic=636f6d70  img3/krnl   encrypted->payload
AppleLogo            5067 bytes  magic=69426f6f  img3/logo   encrypted->payload
BatteryCharging0/1、BatteryFull、BatteryLow0/1、GlyphPlugin  全部 OK
```

- `0e0000ea` = ARM 向量表（`b #0x38`）→ LLB/iBoot/iBSS/iBEC 都是可执行的扁平镜像；
- `636f6d70` = `'comp'` → kernelcache 是 LZSS 压缩的 Mach-O，符合预期；
- `DeviceTree.payload` 解出来是真正的设备树：里面有 `iPad2,1`、`AppleARM`、以及 `aic / uart / nand / pmgr / dwi / i2c` 等节点名（`aic` 1 次、`uart` 12 次、`i2c` 6 次、`dwi` 3 次）——**可以直接拿来喂 iBoot**。

## 三、过程中修的一个真问题

第一次解 DeviceTree 失败：`openssl ... wrong final block length`。

原因：**img3 的 DATA 长度不一定是 16 的倍数**（DeviceTree 是 77,932 字节），而 AES-CBC 要求整块。真机的解密路径也是只解整块、尾部原样保留。修法：

```python
aligned = len(data) & ~0xf        # 只解密 block-aligned 前缀
tail    = data[aligned:]          # 尾部原样追加
```

## 四、这份产物能干什么

1. **喂给假 NAND**：把 `DeviceTree.payload`、`iBoot.payload` 按 iBoot 期望的分区/偏移摆进目录，实现 Un1box 那种"目录后端 NAND"，让 `find_boot_images()` 能找到 DT —— 这是解掉当前 NULL 轮询卡点的最短路径；
2. **交叉验证**：`Kernelcache.payload` 可以单独解压（LZSS）验证我们之前对 `lib/macho/kernelcache.c` 的读法；
3. **符号恢复复用**：manifest 里每个镜像的 SHA-256 让后续实验可复现，不会出现"这份 9.0 和上次那份是不是同一份"的疑问。

## 五、下一步

按 Un1box 的 `ipod_touch_fmss.c` 思路实现 **`apple_a5_nand.c`**：

```
base 目录（只读）  = ~/ipsw/firmware/k93ap/nand/   每页 4096 数据 + 64 spare
overlay 目录（可写）= 运行时的写入/擦除
```

先只把 `DeviceTree` 摆成 iBoot 期望的"固件分区镜像表"（img3 目录结构），接上机器里的块设备，看 NULL 轮询是否消失、串口是否出现。

---

*生成于 2026-11-24。产物：`~/ipsw/firmware/k93ap/`（WSL），脚本与清单在 `E:\iOS\iboot-build\`。*


---

<!-- 固件就绪与DT注入实验.md -->
## 用 Un1box 的"固件准备"思路做完了一半：镜像齐了，但 DT 注入点在轮询之后

## 一、这轮产出

### 1. 固件准备流水线（对应 Un1box 的 FirmwareKit）

- `ipad2-catalog.json`：iPad2,1 9.0 的完整清单（IPSW 来源/SHA-1 + 13 个镜像的 `file/iv/key/type/loaded_at`）
- `prep-ipad2-firmware.py`：按清单解密、落盘、生成 `manifest.json`（含每个镜像的 SHA-256）
- 产物 `~/ipsw/firmware/k93ap/`：**13 个镜像全部解密成功**

```
LLB/iBoot/iBSS/iBEC   magic=0e0000ea  ← ARM 向量表
DeviceTree   77932 B  magic=13000000  ← 含 iPad2,1 / AppleARM / aic / uart / i2c / dwi / nand 节点
Kernelcache 10444606 B magic=636f6d70 ← 'comp'，LZSS
AppleLogo + 5 个电池图 + GlyphPlugin
```

修了一个真问题：img3 的 DATA 长度不一定 16 对齐（DT 是 77,932 字节），AES-CBC 只能解整块 —— 改成"解密 block-aligned 前缀 + 尾部原样保留"。

### 2. 试了"把 DT 直接塞给 iBoot"（继承你仓库里 patch_iboot2 的思路）

写了个 Thumb 桩（`stub_dtre.s`，用 `arm-none-eabi-as` 汇编，72 字节）放在 cave `0x9FF38000`，把 `0x9FF1C6FC`（Memz 容器查找函数）改成跳到桩：

```asm
_stub:
    push {r4, lr}
    ldr  r4, =0x64747265      /* 'dtre' */
    cmp  r1, r4
    beq  dtre_case
    ldr  r4, =0x6B726E6C      /* 'krnl' */
    cmp  r1, r4
    beq  krnl_case
    ...
dtre_case:
    ldr  r4, =0x9FF40000      /* 预载的 DeviceTree.payload */
    str  r4, [r2]
    ldr  r4, =0x0000E980      /* 59776 字节 */
    str  r4, [r3]
    movs r0, #0
    pop  {r4, pc}
```

运行：把 `DeviceTree.dec` 预载到 `0x9FF40000`，跑 `iBoot_dtre.bin`。

**结果：桩没被命中** —— iBoot 仍然停在 `0x9ff0929c` 的 NULL 轮询，MMIO 808 行，串口 0 输出。

## 二、这说明什么

那个 NULL 轮询 **发生在 DT 加载之前**。所以它不是"找不到设备树"导致的，而是更早的一步：某个函数的入参指针是 0。

从反汇编看：

```asm
0x9ff0929a:  ldr r0, [sp]        ; r0 = 栈上的指针
0x9ff0929c:  ldr r3, [r0]        ; 读 *r0
0x9ff0929e:  tst.w r3, #0x200000 ; 测 bit21
0x9ff092a2:  beq 0x9ff092ba
```

`[sp]` 里的值来自更早的 `bl 0x9ff091dc`（0x9ff09aca 处调用）—— 也就是说这个函数是**被带着一个 NULL 参数调用**的。最可能是"某个设备/时钟结构体指针还没初始化"，而它本应由 DT 提供 —— 于是形成循环：**要先有 DT 才能拿到指针，而 DT 的加载流程本身又用到了这个指针**。

## 三、下一步（二选一）

| 方案 | 做法 | 成本 |
| --- | --- | --- |
| **A. 追 NULL 的来源** | gdb 断在 `0x9ff0929a`，看 `[sp]` 是哪个变量、谁写进去的（一路回溯到调用者），确认它是"DT 里的设备"还是"堆里的对象" | 小，半小时级 |
| **B. 把轮询改成"永远满足"** | 直接把 `0x9ff092a2` 的 `beq` 改 `nop`（上一轮已验证可行，会走到 `wfi`），再把 AIC 节拍 + DT 一起给上，看能不能越过 | 小，但属于"绕过"而不是"修好" |

我建议 **A**：现在已经有 gdb 的完整链路（`qemu-gdb-*.sh` 都能直接复用），定位这个 NULL 指针来源比继续猜要快得多；而且如果它就是"设备树里的某个时钟/电源节点"，那正好可以和 DT 注入一起解决。

## 四、当前资产

| 文件 | 说明 |
| --- | --- |
| `ipad2-catalog.json` | 9.0 固件清单（可复用、可校验） |
| `prep-ipad2-firmware.py` | 固件准备（解密 + manifest） |
| `stub_dtre.s` / `qemu-dtre-stub.sh` | dtre 注入实验（已跑，未命中，留作后续） |
| `artifacts/iBoot_dtre.bin` | 打过桩的镜像 |
| `~/ipsw/firmware/k93ap/` | 13 个解密镜像 + manifest |

---

*生成于 2026-11-24。*


---

<!-- 符号恢复与测试报告.md -->
## ① 修通 host 测试 + ② 符号恢复：实测记录

配套：[WSL构建报告.md](<E:\iOS\iboot-build\WSL构建报告.md>)（编译/链接那部分）、[iboot-ipad2-引导路径.md](<E:\iOS\iboot-ipad2-引导路径.md>)（代码语义）

---

## TL;DR

| 任务 | 结果 |
| --- | --- |
| ① 上游 host 测试在 WSL 上 | **19 个测试里有 17 个能构建、13 个能跑通并通过**（修前是 4 个） |
| ② 用 iOS 9 源码给真机固件恢复符号 | k-gram 法：**仅 14/814 命中（1.7%）**，全是手写汇编；改用**字符串锚点法**：19 个共享字符串 → **27 个代码锚点**，可用于 panic 日志符号化 |
| 关键结论 | 手头的真机固件是 **iOS 4.3**，与这份 **iOS 9** 源码隔了 5 个大版本，C 代码无法逐指令对齐；要完整符号恢复需要一份 **iOS 9.x 的 iPad2 固件** |

---

## ① 修通 host 测试（19 → 17 构建 / 13 通过）

### 1.1 上游为什么在 Linux 上跑不动（3 个真 bug）

| # | 问题 | 证据 | 修法 |
| --- | --- | --- | --- |
| 1 | **`lib/mib/test-support.mk` 根本不存在** | `lib/paint/tests.mk:26` 直接 `include` 它；`lib/mib/` 目录只有 `header.mk/library.mk/mib.base/mib.c/mib_gen_*.awk/rules.mk`；Gitee 上游文件清单里也没有 | 重建了一个最小等价物（生成 `mib_nodes.h` + 加 `lib/mib/mib.o`），标记为 `[wsl-recon]` |
| 2 | **`sys/tests.mk:23` 硬编码 `xcodebuild`** | `HOST_SDKROOT_PATH := $(shell xcodebuild -version -sdk macosx.internal Path)` | 改成 `/usr`，并把 `-I.../usr/local/include` 改为 `-I.../local/include` |
| 3 | **`tests/non-posix.o` 被覆盖丢失**（Linux 专属 bug） | `makefiles/test.mk` 先 `TEST_SUPPORT_OBJS += tests/non-posix.o`，随后 `include $(TEST_MAKEFILE)`，而各 `*/tests.mk` 用 `TEST_SUPPORT_OBJS := …` **把前者冲掉** → 链接时 `strlcpy/strlcat` 未定义 | 把这段 `+=` 挪到 `include` 之后（`patch-06`） |

另外两个"环境差异"，不是 bug 但必须处理：

- **`BUILD_OS` 没被设置**：正常走顶层 `Makefile` 时它被 `export`，但直接 `make -f makefiles/test.mk` 时为空 → `ifeq ($(BUILD_OS),linux)` 整段（含 `-include non-posix.h` 和 BSD shim）都不生效。**必须显式传 `BUILD_OS=linux`**，这一条让失败数从 15 直接掉到 2。
- **clang 14 默认 DWARF5**，GNU ld 2.38 读不了（`DWARF error: invalid or unhandled FORM value: 0x22`）→ `HOST_CC="clang -gdwarf-4"`。

### 1.2 最终结果（`artifacts/tests-linux.log`）

构建 17/19，运行 13 通过：

```
BUILD OK  tests/unittest-tests.mk     BUILD OK  lib/heap/tests.mk
BUILD OK  drivers/sha1/tests.mk       BUILD OK  lib/heap/tests-debugging.mk
BUILD OK  lib/blockdev/tests.mk       BUILD OK  lib/libc/tests.mk
BUILD OK  lib/cksum/tests.mk          BUILD OK  lib/libc/tests-release.mk
BUILD OK  lib/devicetree/tests.mk     BUILD OK  lib/lzss/tests.mk
BUILD OK  lib/env/tests.mk            BUILD OK  lib/nvram/tests.mk
BUILD OK  lib/fs/hfs/tests.mk         BUILD OK  lib/syscfg/tests.mk
BUILD OK  lib/devicetree/tests-fuzz.mk  lib/nvram/tests-fuzz.mk  lib/ticket/tests-fuzz.mk
BUILD FAIL lib/paint/tests.mk         BUILD FAIL sys/tests.mk
```

跑通并通过（13）：`unittests / blockdev / lzss / libc / libc-release / syscfg / env / heap / heap-debugging / cksum / devicetree / nvram / sha1`

剩下的 6 个失败，都是**这份源码本身缺东西**，不是环境问题：

| 失败项 | 原因 |
| --- | --- |
| `lib/paint`（构建） | 需要 `image_find / image_load / image_load_file / decompress_lzss / security_consolidate_environment / hexdump / mib_desc` —— 这些正是缺失的 `test-support.mk` 里该加进来的对象（`lib/image`、`lib/lzss`、`tests/mocks`） |
| `sys`（构建） | `include/sys/hash.h` → `corecrypto/ccsha2.h`，corecrypto 头文件不在泄露树里（外部库） |
| `devicetree-fuzz / nvram-fuzz / ticket-fuzz`（运行） | 这三个是 fuzz 入口，需要外部语料/stdin，不是普通单元测试 |
| `fs`（运行） | `lib/fs/hfs/test-hfs-helper.sh` 用 `hdiutil create … -fs HFSX` 造测试镜像，纯 macOS 工具；`mktemp -d -t hfstest` 也是 BSD 语法 |

> 想要 100% 绿，需要：补 `test-support.mk` 的真实内容（可从 Apple 内部拿不到）、corecrypto 头、以及在 Linux 上用 `hfsprogs` 的 `mkfs.hfsplus` 重写那个 helper。值不值另说——13 个测试已经覆盖了 `lzss`、`cksum`、`sha1`、`devicetree`、`env`、`nvram`、`heap`、`libc`、`blockdev`，也就是 image3 解压与哈希校验依赖的那批代码。

---

## ② 符号恢复：给真机固件补符号

对象：`E:\iOS\ipad2-4.3\out\iBoot.bin`（229,376 字节，iPad2 iOS 4.3 的 iBoot，`TEXT_BASE = 0x9FF00000`，入口是 ARM 向量表 `b #0x38`）。
符号源：我们编出来的 126 个 iOS 9 LLB 对象（`build-fw` = Thumb 版，`build-arm` = ARM 版）。

### 2.1 方法一：助记符 k-gram 投票（`sym-match.py`）

把每个源码函数的助记符序列（`push/mov/ldr/bl/…`）做成 5-gram 索引，在固件反汇编流里投票定位，再逐条比对，≥80% 且长度 ≥10 才算命中。

| 组合 | 目标指令数 | 源码函数数 | 命中 |
| --- | --- | --- | --- |
| iOS 9 对象(Thumb) × 固件按 **ARM** 解码 | 55,950 | 820 | **14**（1.7%） |
| iOS 9 对象(Thumb) × 固件按 **Thumb** 解码 | 92,836 | 820 | 5（0.6%） |
| iOS 9 对象(**ARM** 构建) × 固件按 ARM | 55,950 | 814 | **14**（1.7%） |

命中的全是**手写汇编**，而且分数是满分 1.00：

```
__stacksetup                  0x9ff00074   24/24  insns   arch/arm/start.o
_arm_read_extended_feature_regs   0x9ff00344   22/22   arch/arm/asm.o
___arm_irq                    0x9ff19740   18/18   arch/arm/exceptions.o
___arm_fiq                    0x9ff19788   18/18
___arm_data_abort             0x9ff197d0   14/14
_arm_clean_dcache             0x9ff193f0   10/12  (0.83)
_arch_get_entropy             0x9ff19710   12/12
```

**为什么 C 代码一个都没中**：4.3 与 9 之间 iBoot 被重写过（Thumb-2 迁移、`platform_init` 拆分、image3→image4 预留、NAND 栈换成 PPN/Whimory 等），助记符序列早就不同了；而汇编里那几段（异常向量、cache 操作、栈建立）十几年代码没动，所以能 1.00 命中。

> 换句话说：这个结果**本身就是"版本差异有多大"的量化证据** —— 只有 ABI/体系结构相关的汇编层保持原样。

### 2.2 方法二：字符串锚点（`str-anchor.py`）—— 跨版本仍然有效

k-gram 对跨版本无效，但**字符串引用**是稳定的。做法：

1. 取源码对象 `.rodata` 里的字符串，与固件内字符串求交集（完全相同才算）；
2. 共享字符串在固件里的地址 = `TEXT_BASE + 文件偏移`；
3. 在固件里搜 4 字节小端等于该地址的**字面量池**条目 → 引用它的代码位置；
4. 从引用点往前找最近的函数序言（`stmdb sp!` / Thumb `push`）→ 估出函数起点。

结果（`artifacts/str-anchors.csv`，19 个共享字符串 → 27 个锚点）：

| 字符串 | 字符串地址 | 引用指令地址 | 推断函数起点 |
| --- | --- | --- | --- |
| `boot-command` | `0x9ff2bef0` | `0x9ff00f38` | `0x9ff00b90` |
| `boot-device` | `0x9ff2bbac` | `0x9ff0082c` | `0x9ff007c0` |
| `boot-partition` | `0x9ff2bbb8` | `0x9ff01200` | `0x9ff011a0` |
| `boot-ramdisk` | `0x9ff2bc04` | `0x9ff008e8` | `0x9ff0083c` |
| `debug-uarts` | `0x9ff2bcc0` | `0x9ff00eb0` | `0x9ff00b90` |
| `diags-path` | `0x9ff2bc48` | `0x9ff00a34` | `0x9ff00934` |
| `display-color-space` | `0x9ff2c48c` | `0x9ff02910` | `0x9ff024e4` |
| `reset vector overwritten while executing task '%s' (0x%08x)` | … | … | 见 CSV |
| `task '%s' has overflowed its stack` / `task_exit: should not be here` | … | … | 见 CSV |

这些锚点直接能用：

- 4.3 机器的 **panic 日志里出现 `task 'xxx' has overflowed its stack`** 时，能定位到 `0x9ff00b90` 一带的 `task_*` 代码；
- `boot-command`/`boot-device` 的锚点与源码 `do_common_autoboot` / `mount_bootfs` 对应，可用于核对 4.3 的启动参数处理逻辑；
- 在 Ghidra 里把这些地址改名为 `do_common_autoboot`、`mount_bootfs`、`main_task` 等，就是最朴素的符号恢复。

> 注意：共享字符串只有 19 个，是因为源码这侧只扫了 126 个 `.o`（`lib/*.a` 里的字符串没扫），而且 4.3 → 9 大量日志文案被改写。把库里 `.a` 也纳入扫描，锚点数量还能明显增加。

### 2.3 想做到"接近全函数名恢复"，该换目标

这份源码是 **iOS 9** 的，所以它的天然对照物是 **iOS 9.x 的 iPad2 固件**。已实测：拿到 `iPad2,1_9.0_13A344_Restore.ipsw` 后解析发现 **LLB/iBoot/iBSS/iBEC/DeviceTree 的 payload 全部是 GID AES-256 加密**（KBAG selector 1/2、keySize 256），没有 A5 的 GID key 就解不出 Mach-O，所以两种匹配方法都用不上。

详情见 [iOS9.0-IPSW分析.md](<E:\iOS\iboot-build\iOS9.0-IPSW分析.md>)。要做完整符号恢复，必须先解决"解密"这一关：

- 拿到已解密的 9.x A5 iBoot dump，或
- 设备侧提取 GID key（真机 + BootROM 漏洞方向的研究，本文不展开）。

一旦有了明文 Mach-O，`sym-match.py` 可以直接跑（编译模式一致时命中率预期 60–90%），再叠字符串锚点 + 调用图对齐，就能给整份固件补符号，做"9.0 → 9.3.6"的补丁级 diff。

---

## ③ 复现

```bash
## ① 测试
bash /mnt/e/iOS/iboot-build/patch-05-tests.sh      # 重建 test-support.mk + sys/tests.mk
bash /mnt/e/iOS/iboot-build/patch-06-nonposix.sh   # non-posix.o 顺序 bug
bash /mnt/e/iOS/iboot-build/phase-a4.sh            # 全量构建+运行（内部已传 BUILD_OS=linux、-gdwarf-4）

## ② 符号恢复
bash /mnt/e/iOS/iboot-build/sym-02-run.sh          # k-gram（Thumb 版对象 × arm/thumb 两种解码）
bash /mnt/e/iOS/iboot-build/sym-03-armbuild.sh     # 再编一份 ARM 版对象重跑
bash /mnt/e/iOS/iboot-build/str-anchor.py          # 字符串锚点（默认读 4.3 固件 + build-fw 对象）
```

产物：`artifacts/tests-linux.log`、`artifacts/match-kgram-arm.csv`、`artifacts/match-kgram-thumb.csv`、`artifacts/str-anchors.csv`。

---

*生成于 2026-11-24。原仓库 `E:\iOS\iboot` 未改动（`git status` 干净），所有补丁只作用于 WSL 内的 `~/iboot` 副本。*


---

<!-- 解密与符号化流水线.md -->
## 9.x iBoot 解密 → 符号化：流水线已就绪

目标：把 `iPad2,1_9.0_13A344` 那份加密 iBoot 解成 Mach-O，再和 iOS 9 源码编出来的 126 个对象做匹配，产出符号表。
卡点只有一个：**GID 包裹的 AES-256 密钥**。这一步之后的所有环节都已经写好并自测通过。

---

## 一、已经能跑的部分

| 环节 | 状态 |
| --- | --- |
| img3 解析（20B 头 / 12B 标签 / 56B KBAG） | ✅ `img3-verify2.py`，与源码 `Image3Format.h` 逐字段对齐 |
| AES-256-CBC 解密 img3 的 DATA 段 | ✅ `decrypt-iboot.py` |
| 解密正确性自测（随机 key 加密→解回比对） | ✅ `roundtrip: OK (229376 bytes)` |
| k-gram 符号匹配（ARM/Thumb 双模式取优） | ✅ `sym-match.py` + `symbolize.sh` |
| 输出 Ghidra 可导入的 `地址 名字` 列表 | ✅ `artifacts/iBoot9.ghidra.txt` |
| 用 4.3 解密镜像端到端验证整条链路 | ✅ 810 个函数中匹配到 19 个（跨 5 个大版本，仅汇编层与少量小函数命中，符合预期） |

一键入口：

```bash
## A) 从 IPSW 的加密 img3 开始（需要 payload 的 iv/key）
bash /mnt/e/iOS/iboot-build/symbolize.sh ~/ipsw/x/iBoot.k93.RELEASE.img3 <IV_HEX> <KEY_HEX>

## B) 已经有解密后的 Mach-O
bash /mnt/e/iOS/iboot-build/symbolize.sh --decrypted /path/to/iBoot.bin
```

产物：

- `artifacts/iBoot9.symbols.csv` —— 每个函数的 `符号, 对象, 指令数, 文件偏移, VA, 匹配率`
- `artifacts/iBoot9.ghidra.txt` —— `0x9ff0xxxx function_name`，Ghidra 里可批量 Rename

---

## 二、还缺的那一步：payload 的 iv/key

img3 里的 KBAG 存的是 **被 GID 密钥包裹过的** payload key：

```
KBAG selector=1 (ChipUnique)    keySize=256  iv=<明文 IV>  wrappedKey=<GID 包裹的 key>
KBAG selector=2 (ChipUniqueDev) keySize=256  ...
```

`decrypt-iboot.py` 要的是**解包后**的 32 字节 payload key + 16 字节 IV（也就是 iPhone Wiki 表格里 iBoot 那一行的 Key / IV 两列）。

拿到它的两条路：

### 路线 1：Wiki 查表（最快，前提是该设备/版本的 iBoot key 被公布过）

- 索引页：<https://www.theiphonewiki.com/wiki/Firmware_Keys/9.0>
- 找到 `iPad2,1 9.0 (13A344)` 条目 → 页面里的 `iBoot` 行 → 记下 `IV` 与 `Key`

本机实测：我这边访问 wiki 返回 CloudFront 504（网络侧限制），所以需要你在能打开它的网络里取。
`E:\iOS\iboot-build\fetch-ipad2-keys.ps1` 是我写好的抓取脚本（走你的 Windows 网络），它会把两个页面上所有 32/64 位十六进制串连同行名打印出来，你在结果里找 `iBoot` 那一行即可：

```powershell
pwsh -File E:\iOS\iboot-build\fetch-ipad2-keys.ps1
```

注意：A5 的 **GID 主密钥本身从未公开**，所以 wiki 上 iBoot 行很可能是空的——那就只能走路线 2。

### 路线 2：从设备上取明文（有自己的 9.x iPad2 就能做）

A5 的 iBoot 运行时被加载到 `0x9FF00000`，而 `0x9FF00000..0x9FFFF000` 在 iOS 里是 **iBoot 保留区**（`memmap.h:42-45` 的 `IBOOT_BASE/IBOOT_SIZE`），内核不会把它分给任何人——这意味着**开机后这段内存里很可能还留着解密好的 iBoot 镜像**。

在已越狱的 9.x iPad2 上，用任意内核读写原语读 `0x9FF00000` 起 1008 KB，落盘后直接：

```bash
bash /mnt/e/iOS/iboot-build/symbolize.sh --decrypted /path/to/iboot_from_ram.bin
```

判断是否取对了：文件头应该是 `ce fa ed fe`（MH_MAGIC，小端 0xfeedface），偏移 0 附近是 ARM 向量表 `b`/`ldr pc`。

> 同理可以 dump LLB（`0x34000000`）和 iBSS（恢复模式时）。

### 路线 3：找现成的解密 dump

社区有零散的 32-bit iBoot 解密集合，但按仓库名/描述搜不到稳定的托管点（我查过 GitHub 仓库搜索，只有 Ghidra loader，没有镜像集合）。如果从论坛/研究者拿到，同样直接走 `--decrypted` 入口。

---

## 三、拿到之后会发生什么

1. `decrypt-iboot.py` 解出 Mach-O，并打印 `cputype/filetype/ncmds` 做校验；
2. `sym-match.py` 用我们 126 个对象（iOS 9 源码编译，Thumb-2）在 ARM/Thumb 两种解码模式下投票，逐函数取更高分；
3. 输出符号表。**预期命中率**：同一版本线上（9.0 vs 9.0）编译模式一致，主要差异是 clang 7 vs clang 14 的指令选择 + `-dead_strip`，k-gram 命中 60–90% 是合理预期；字符串锚点再补一批，剩下的靠调用图对齐。

---

## 四、当前产物

| 文件 | 说明 |
| --- | --- |
| `decrypt-iboot.py` | img3 → Mach-O，含 `--selftest` 自测 |
| `symbolize.sh` | 一键：解密 → 双模式匹配 → CSV + Ghidra 列表 |
| `sym-match.py` | k-gram 匹配器（可单独用） |
| `img3-verify2.py` | img3/KBAG 结构核对（不需要 key） |
| `fetch-ipad2-keys.ps1` | 从 wiki 抓 iv/key 候选行（在你的网络里跑） |
| `artifacts/iBoot9.symbols.csv`、`iBoot9.ghidra.txt` | 用 4.3 镜像跑出来的样例 |

---

*生成于 2026-11-24。*


---

<!-- 逆向工具链与分析总览.md -->
## iPad 2 / iPad 4 逆向工具链与分析总览

## 一、本轮：搭了一套"Ghidra-lite"

环境里没有 Ghidra / radare2 / IDA，但有网络代理，于是：

```bash
pip3 install --proxy http://<网关>:7890 capstone   # 成功，capstone 5.0.7
```

据此写了 `ghidra-lite2.py`：用 capstone 逐 2 字节解码 Thumb，统计 `bl` 目标（函数候选）、
再对关键字符串做"字面量池"级别的交叉引用。

### 已经拿到的分析结果

| 字符串 | 地址 | xref |
| --- | --- | --- |
| `boot-device` | 0x9FF2BBAC | **0x9FF0082C**、0x9FF192F4 |
| `boot-partition` | 0x9FF2BBB8 | **0x9FF00830**、0x9FF01200、0x9FF192FC |
| `nand0` | 0x9FF310E8 | 0x9FF192F0、0x9FF1DC9C、0x9FF24390（**环境变量名**） |
| `nand` | 0x9FF2BC8C | 0x9FF0C658、0x9FF0C7BC、0x9FF0C950、0x9FF347DC |

其中 `0x9FF0082C` / `0x9FF00830` 位于**启动早期**（0x9FF00040 入口之后不远），
说明 `boot-device` / `boot-partition` 的默认环境变量在那里就被写入了 —— 这是理解启动流程的好切入点。

另外 `0x9FF0C7BC` 附近的函数里有：

```asm
ldr  r3, [r3, #12]
...
blx  r3          ; 通过结构体 +12 的函数指针调用
```

像是"块设备/驱动结构体的读回调"，值得进一步反编译确认。

## 二、工具短板

`ghidra-lite2.py` 的 `bl` 统计返回 0 —— capstone 的操作数类型判断写错了（应改用 `op_str` 解析）。
这是脚本 bug，不是数据问题；修起来 5 分钟。

但更根本的是：**手写脚本无法替代反编译器**。要做 `lookup_blockdev` 这种"结构体 + 链表 + 名字比较"的识别，Ghidra/IDA 的反编译视图能省掉 80% 的时间。

## 三、整个项目的资产盘点

### 源码与文档

| 资产 | 内容 |
| --- | --- |
| `E:\iOS\iboot` | 2613 个文件的 iOS 9 iBoot 源码，干净 git 仓库（tag `import-642c76d`） |
| `iboot-源码导读.md` | 仓库结构、构建方式、关键模块 |
| `iboot-ipad2-引导路径.md` | BootROM → LLB → iBoot → kernelcache 的完整路径 |
| `WSL构建报告.md` | 在 WSL 里把固件编译出来（17/19 测试通过） |
| `符号恢复与测试报告.md` | k-gram / shape / anchor / 链接顺序四种符号恢复方法 |
| QEMU 系列 10 篇 + iPad 4 系列 14 篇 | 从"能跑 iBoot"到"NAND 卡点"的全过程 |

### 工具与脚本（`E:\iOS\iboot-build\`）

IPSW 下载与扫描、img3 校验、**密钥抓取（含绕过 Cloudflare 的 REST API 方案）**、解密流水线、
符号匹配、QEMU 机器与设备模型、几十个 gdb 调试脚本、`ghidra-lite`。

### QEMU 侧

| 件 | 状态 |
| --- | --- |
| `ipad2` / `ipad4` 两台机器 | ✅ |
| AIC（TIME / 定时器 / IACK / EIR） | ✅ |
| UART ×7 | ✅ |
| I2C ×3 + 迷你 PMU | ✅ |
| FMI（h2fmi 骨架，v3/v5） | 🟡 寄存器级 |
| PMGR / chipid / SCRATCH | ✅ |
| A6X SRAM / 0x3A100000 | ✅ |

### 固件

iPad 2（4.3 与 9.0）、iPad 4（6.1.3）的 IPSW、解密镜像、完整密钥表。

## 四、还缺什么（按目标排序）

### 目标 1：让 iPad 2 的 iBoot 跑过"找启动设备"

| 缺口 | 说明 |
| --- | --- |
| `lookup_blockdev` 定位 | 需要反编译确认 |
| 假 blockdev 注入 | 结构体 + hook 桩已备好 |
| img3 签名校验绕过 | 假镜像没有 SHSH/CERT |

### 目标 2：让 iPad 4 的 iBoot 跑过 FTL

| 缺口 | 说明 |
| --- | --- |
| NAND 几何表 | 泄漏源码里**是空的**，必须自造 |
| FTL 元数据 | 需要假 NAND 页数据 |
| 设备树 | 需要从假 NAND 读或注入 |

### 目标 3：跑到内核

| 缺口 | 说明 |
| --- | --- |
| kernelcache 解密与加载 | 密钥已有 |
| 内核启动参数 / 设备树 | 需要完整的 boot_args |
| 显示 / USB / PMU 等驱动 | 取决于要跑到什么程度 |

## 五、建议的下一步（三档）

| 档位 | 内容 | 工作量 |
| --- | --- | --- |
| **小** | 修好 `ghidra-lite2.py` 的 bl 统计，导出"函数 + 调用图"清单 | 半轮 |
| **中** | 用清单定位 `lookup_blockdev` / `strcmp` / `image3_load`，插桩假 blockdev | 3–5 轮 |
| **大** | 装 Ghidra（需要下载 ~400 MB + JDK），做完整反编译工程 | 1–2 轮搭建 + 之后每轮质量大幅提升 |

---

*生成于 2026-11-28。*


---

<!-- 链接顺序对齐报告.md -->
## 链接顺序全局对齐：原型跑通了，卡在"锚点不够"而不是"思路不对"

## 一、做了什么

`align-order.py`：

1. 用 `make -p` 导出 iBoot(RELEASE) 的 **`ALL_OBJS` 顺序**（128 个对象），按该顺序 + 对象内地址顺序，得到源码侧的全局函数序列 —— **984 个函数**；
2. 镜像侧反汇编（跳过 `0x38` 的 ARM 向量表），得到 **119,156 条指令**；
3. 用现有符号表（k-gram + shape + 字符串锚点合并后的 235 个符号）作为 `(seq_idx, VA)` 锚点；
4. 检查**单调性**：锚点按链接顺序排列后，VA 是否单调递增；
5. 两个锚点之间的源码函数，只在其对应的 VA 区间内搜索（形状 k-gram 投票 + shape/exact 双分数确认），段内强制 VA 递增。

## 二、跑出来的结果（关键发现）

```
source functions (link order): 984
target insns: 119156
anchors: 39   inversions: 1        ← 单调性几乎完美
aligned new funcs: 0
```

两个结论：

**① 链接顺序假设被证实了。** 39 个能用的锚点里只有 **1 个逆序**（大概率是那个锚点本身估错），说明镜像的布局确实遵循我们的 `ALL_OBJS` 链接顺序。这是这个方法能成立的关键前提，现在有了数据支持。

**② 但可用锚点只有 39 个，不是 235 个。** 原因很具体：235 个符号里，**196 个是字符串锚点产生的"合成名"**（形如 `sub_9ff00860__nand_syscfg`），它们根本没有对应的源码函数名，无法映射回 `seq_idx`。真正能当锚点的只有 k-gram 命中的 37 个 + shape 新增的 2 个。

锚点太少 → 每段平均跨 25 个函数、几千条指令 → 在这么大的窗口里，靠 0.3–0.6 的形状相似度仍然选不准，所以严格门槛下新增为 0。

## 三、补齐锚点的正确做法（已动手，但没走完）

锚点应该**从源码侧反向生成**，而不是复用符号表的名字：

1. 对每个 `.o`，用 `readelf -r` 取 `.rel.text` 里的重定位 → 得到"函数 F 引用了字符串 S"（已实现：`source-str-relocs.py`）；
2. 对每个 S 在镜像里定位字符串地址 → 找到引用它的字面量池 → 定位到镜像函数；
3. 于是得到 `(源码函数, 镜像 VA)` 锚点 —— 名字是我们自己的，天然可映射 `seq_idx`。

实测：`source-str-relocs.py` 只挖出 **60 个函数**带 `.rel.text` 字符串重定位。偏少，原因是 Thumb-2 下大量字符串是通过**函数内字面量池**（`ldr r0, [pc, #x]`）引用的，重定位落在 `.text` 的池子里而不是 `.rel.text` 的目标符号上；要完整覆盖得解析字面量池（或者直接用 `objdump -d` 的 `ldr r0, [pc, #imm]` + 池内容反查）。

这条路可行，但需要再做一轮"字面量池解析"，工作量约等于本轮。

## 四、如果继续，预期收益

一旦锚点从 39 提到 150–250（字面量池解析后是合理预期），每段缩到 3–8 个函数、几百条指令，此时即便形状相似度只有 0.5 也能可靠定位（位置先验足够强）。覆盖率从当前 **20%** 提到 **50–70%** 是可期的。

## 五、当前状态与产物

| 文件 | 说明 |
| --- | --- |
| `align-order.py` | 链接顺序对齐原型（可用，但需要更多锚点） |
| `source-str-relocs.py` | 从 .o 反查"函数→字符串"（60 个函数，待补字面量池解析） |
| `dump-linkorder.sh` | 导出 `ALL_OBJS` 链接顺序 |
| `artifacts/iBoot9.0.ghidra.txt` | 当前 235 个符号（仍然可用） |
| `artifacts/iBoot9.aligned.csv` | 对齐结果（本轮为空，留作下一轮的输出位置） |

复现：

```bash
bash /mnt/e/iOS/iboot-build/dump-linkorder.sh
bash /mnt/e/iOS/iboot-build/run-align.sh
```

---

*生成于 2026-11-24。*


---

<!-- 链接顺序对齐报告2.md -->
## 全局对齐第二轮：锚点补到 76 个，但拿到了决定性证据

承接 [链接顺序对齐报告.md](<E:\iOS\iboot-build\链接顺序对齐报告.md>)，这轮把锚点从 39 补到 76，并跑通了完整对齐。结论比上一轮更明确：**对齐机制没问题，是"代码确实不一样"。**

## 一、这轮做了什么

1. **补齐源码侧的"函数→字符串"映射**（`anchors2.py` / `anchors3.py`）：
   - 直接重定位（`movw/movt` 物化地址）→ 重定位偏移落在哪条指令上，就是哪个函数引用；
   - 字面量池（`ldr rX, [pc, #imm]`）→ 反查池地址 → 找到引用它的 `ldr` → 归到所属函数；
   - 从 60 个函数提升到 **93 个函数**带字符串集合。
2. **用字符串集合的 Jaccard 相似度做二次锚点**：镜像侧把"字符串引用点 → 最近函数序言"聚成窗口（269 个窗口），源码函数与窗口按字符串集合算 Jaccard，取 0.6 以上且领先第二名 0.15 的 → **45 个新锚点**。
3. 合并符号表里的名字锚点 → **76 个可用锚点**，跑 `align-order.py`（链接顺序分段 + 段内单调搜索）。

```
source functions (link order): 984
target insns: 119156
anchors: 76   inversions: 5      ← 单调性依然很强
aligned new funcs: 0
```

段内我要求 shape ≥ 0.90 才接受（对齐的价值是用位置先验降低对相似度的要求，但我不想用 0.4 的相似度硬凑名字——那是制造噪音）。结果是 0。

## 二、决定性证据：**没有任何 >35 条指令的函数能精确匹配**

把 30 个 shape 命中按指令数排序：

```
cleanBuffers              insns= 35  shape=0.94 exact=0.94
h2fmi_ppn_fil_init        insns= 32  shape=1.00 exact=1.00
updateDynamicProperties   insns= 27  shape=0.93 exact=0.85
platform_quiesce_display  insns= 26  shape=1.00 exact=1.00
prepare_and_jump          insns= 26  shape=0.92 exact=0.92
...
insns>=40 的匹配数: 0
exact>=0.9 的匹配数: 27  (最大 insns=35)
```

**规律非常干净：≤35 条指令的小函数能 100% 对上，>35 条的一个都没有。**

这就是编译器世代差异的指纹：

- 小函数（简单存取/几个判断）clang 7 和 clang 14 生成几乎相同的代码；
- 一旦函数变大，寄存器分配、指令调度、`-Oz` 下的收缩策略就开始分叉，几十条指令之后基本没有同构可能。

所以之前所有实验（助记符 k-gram、shape、链接顺序对齐）都撞在同一堵墙上——不是方法不行，是**可匹配的函数总量就那么 27–40 个**。位置先验也救不了：段内放低门槛只会把"看着像"的函数硬塞进正确区间，制造假符号。

## 三、于是覆盖率的现实上限

| 来源 | 数量 | 可靠性 |
| --- | --- | --- |
| k-gram 精确匹配（≤35 条指令） | 37 | 高（exact ≥0.9 的 27 个） |
| shape 交叉验证（与上面大量重合） | +2 | 高 |
| 字符串锚点（与编译无关） | +196 | 中高（依赖"日志文案未变"） |
| **合计** | **235 / ~1150 ≈ 20%** | — |

20% 不是工具做得不够好，而是"用**一份可能略有版本差、且必须用不同编译器重编**的源码，去复原一个已发布二进制"的物理上限。

## 四、如果一定要更高的覆盖率，两条正路

1. **建 FID/BSim 式签名库**：不要拿单个二进制做 pairwise 匹配，而是用大量 Apple 二进制（9.0/9.1/9.2/9.3.5 的 iBoot、iBSS、iBEC、SecureROM × 多个设备）训练/建库，让"编译器不变的部分"沉淀成签名，再用库去识别目标。Ghidra 自带 FID 和 BSim 的后端，可以把我们这 235 个符号当种子。
2. **人工点对点**：对真正关心的函数（比如 `image3_load`、`mount_and_boot_system`），用我们已经命名的 235 个锚点做"经纬度"，沿调用图逐个确认。慢，但结论可靠。

## 五、产物现状

| 文件 | 内容 |
| --- | --- |
| `artifacts/iBoot9.0.symbols.csv` / `.ghidra.txt` | **235 个符号**（最终可用版） |
| `artifacts/LLB9.0.symbols.csv` / `.ghidra.txt` | 140 个符号 |
| `artifacts/iBoot9.anchors.jaccard.csv` | 45 个 Jaccard 锚点（新增） |
| `artifacts/anchors.combined.csv` | 76 个合并锚点 |
| `align-order.py` / `anchors3.py` | 对齐与锚点工具（可复用于 LLB、后续版本） |

复现：`bash /mnt/e/iOS/iboot-build/run-align2.sh`

---

*生成于 2026-11-24。*

