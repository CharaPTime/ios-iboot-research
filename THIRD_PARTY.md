# 第三方材料说明（THIRD PARTY）

本项目**只对原创部分**（分析文档、脚本、自己生成的补丁与产物）采用 **MIT** 许可。

## 一、不在本仓库内、但会引用/下载的第三方项目

| 项目 | 许可证 | 用途 | 获取方式 |
| --- | --- | --- | --- |
| [FreeiBoot](https://github.com/FreeiBoot/FreeiBoot) | **GPL-3.0** | 开源引导器参考（h2fmi/NAND/VFL/bdev） | `python3 fetch-references.py` |
| [Un1box](https://github.com/KlugKlugTG/Un1box) | **GPL-2.0** | NAND 格式、iBoot 补丁工具（iBoot32Patcher） | 同上 |
| iBoot32Patcher | **GPL-2.0**（Un1box vendor） | 给 iBoot 打补丁（`--rsa` / `--debug`） | 同上 |

**这些源码不随本仓库分发**，以免许可证冲突；需要时用脚本拉取，并遵守其各自许可证。

## 二、Apple 材料（本仓库不含）

| 材料 | 说明 |
| --- | --- |
| iOS 9 iBoot 源码 | 泄漏源码，版权属 Apple；仓库里只放**分析文档**，不放源码 |
| IPSW 固件 / 解密后的 iBoot、LLB、iBSS | **不上传** |
| `artifacts/*.bin`（打补丁的 iBoot 镜像） | ⚠️ 属于 Apple 固件的衍生作品，**仅供研究**；若上游要求可随时移除 |

## 三、你自己生成的数据

| 材料 | 说明 |
| --- | --- |
| `ipad34-dump/ioreg_dt.txt` | 从**你自己的设备**导出的设备树，属于你的数据 |
| `ipad34-dump/first64m.img` | 64 MiB 逻辑磁盘转储，**已在 .gitignore 中排除** |
| `artifacts/*.log` | 运行日志，**已排除** |

## 四、合规建议

1. 公开仓库里**不要**放 IPSW、解密后的固件、泄漏源码；
2. `artifacts/` 里的补丁镜像如果担心版权，可以从公开仓库移除（保留生成脚本即可）；
3. 如果将来要把 FreeiBoot/Un1box 的代码**合并**进本仓库，整个仓库需改成对应 GPL 版本。

---

*生成于 2026-11-29。*
