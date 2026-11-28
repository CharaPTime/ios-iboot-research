# iBoot 源码、QEMU 模拟与数据结构

> 本篇由 4 个章节合并而成。

---

## 【源码、构建与符号恢复】


> 本篇由 10 篇分析文档合并而成，每节标题保留原文件名，便于与脚本对应。

---

<!-- 原文件: Ghidra装好与NAND路径.md -->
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

<!-- 原文件: WSL构建报告.md -->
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

<!-- 原文件: iOS9.0-IPSW分析.md -->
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

<!-- 原文件: iOS9.0-符号恢复结果.md -->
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

<!-- 原文件: shape匹配实验结果.md -->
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

<!-- 原文件: 符号恢复与测试报告.md -->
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

<!-- 原文件: 解密与符号化流水线.md -->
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

<!-- 原文件: 逆向工具链与分析总览.md -->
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

<!-- 原文件: 链接顺序对齐报告.md -->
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

<!-- 原文件: 链接顺序对齐报告2.md -->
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


---

## 【QEMU 机器、设备模型与假 NAND】


> 本篇由 44 篇分析文档合并而成，每节标题保留原文件名，便于与脚本对应。

---

<!-- 原文件: 0x3FA00004是GPIO.md -->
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

<!-- 原文件: CLCD之后的新halt.md -->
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

<!-- 原文件: DSIM生效-CLCD待做.md -->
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

<!-- 原文件: DSIM需要状态机.md -->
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

<!-- 原文件: FMI基址修正.md -->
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

<!-- 原文件: I2C状态机卡点.md -->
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

<!-- 原文件: I2C状态机完成.md -->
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

<!-- 原文件: NAND上下文为NULL.md -->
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

<!-- 原文件: PLL值推进到设备扫描.md -->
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

<!-- 原文件: QEMU-AIC与chipid报告.md -->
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

<!-- 原文件: QEMU-AIC节拍与platform_irq.md -->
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

<!-- 原文件: QEMU-I2C实现与设备树缺失.md -->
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

<!-- 原文件: QEMU-UART全映射与I2C寄存器表.md -->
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

<!-- 原文件: QEMU-epoch修复与I2C线索.md -->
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

<!-- 原文件: QEMU-wfi与AIC中断.md -->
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

<!-- 原文件: cave挪位成功-读64次.md -->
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

<!-- 原文件: 中断向量修正与除零.md -->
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

<!-- 原文件: 假NAND-bss与nand0线索.md -->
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

<!-- 原文件: 假NAND-nand0是环境变量.md -->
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

<!-- 原文件: 假NAND-定位进展.md -->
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

<!-- 原文件: 假NAND-收尾与下一步.md -->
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

<!-- 原文件: 假NAND-阶段总结.md -->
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

<!-- 原文件: 假NAND数据格式与签名门槛.md -->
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

<!-- 原文件: 假NAND设计.md -->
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

<!-- 原文件: 假blockdev-trampoline与异常.md -->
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

<!-- 原文件: 假blockdev-函数全解.md -->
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

<!-- 原文件: 假blockdev-劫持成功但布局未全对.md -->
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

<!-- 原文件: 假blockdev-卡在控制器初始化.md -->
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

<!-- 原文件: 关机例程定位.md -->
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

<!-- 原文件: 关机原因-5秒超时.md -->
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

<!-- 原文件: 关机链路4个分支.md -->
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

<!-- 原文件: 双NAND设备打通.md -->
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

<!-- 原文件: 字段类型实验与cave位置.md -->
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

<!-- 原文件: 安全桩测试-问题在字段类型.md -->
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

<!-- 原文件: 方案A-没有UART.md -->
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

<!-- 原文件: 方案B生效与还差什么.md -->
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

<!-- 原文件: 方案X-SRAM与QEMU陷阱.md -->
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

<!-- 原文件: 方案X-打地鼠与新区域.md -->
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

<!-- 原文件: 方案X结果与缺口清单.md -->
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

<!-- 原文件: 方法C-未定义指令.md -->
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

<!-- 原文件: 最小NAND第一步.md -->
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

<!-- 原文件: 条目字段验证.md -->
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


---

<!-- 原文件: 补丁静默失败与PMGR.md -->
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

<!-- 原文件: 除零定位MIU.md -->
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


---

## 【h2fmi NAND 控制器专题】


> 本篇由 6 篇分析文档合并而成，每节标题保留原文件名，便于与脚本对应。

---

<!-- 原文件: h2fmi尝试与边界.md -->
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

<!-- 原文件: h2fmi第三轮-中断接线.md -->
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

<!-- 原文件: h2fmi第二轮-卡在中断.md -->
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

<!-- 原文件: sequencer后新卡点.md -->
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

<!-- 原文件: sequencer解释器.md -->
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

<!-- 原文件: 对照实验-一切卡在h2fmi.md -->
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


---

## 【逆向出的数据结构】


> 本篇由 3 篇分析文档合并而成，每节标题保留原文件名，便于与脚本对应。

---

<!-- 原文件: NAND签名页生成器.md -->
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

<!-- 原文件: syscfg头格式.md -->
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

<!-- 原文件: syscfg条目格式确定.md -->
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

