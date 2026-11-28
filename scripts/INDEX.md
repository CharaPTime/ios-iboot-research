# 脚本索引（scripts/）

> 共 561 个 `.sh`，按用途分 13 组。
> 这些是研究过程中的一次性历史脚本，命名即用途。

| 分组 | 用途 | 数量 |
| --- | --- | --- |
| [qemu-run/](qemu-run/) | 启动 QEMU 跑固件 | 210 |
| [gdb/](gdb/) | gdb 调试 | 6 |
| [ghidra/](ghidra/) | Ghidra 逆向分析 | 27 |
| [freeiboot/](freeiboot/) | FreeiBoot 编译与调试 | 23 |
| [ipad4/](ipad4/) | iPad 4 专项实验 | 12 |
| [patch/](patch/) | 打补丁 / 修镜像 | 13 |
| [analyze/](analyze/) | 静态分析 / 反汇编 / 定位 | 154 |
| [fetch/](fetch/) | 下载 / 抓密钥 / 查 wiki | 48 |
| [build/](build/) | 构建 / 生成 / 打包 | 16 |
| [device/](device/) | 真机（SSH / ioreg） | 15 |
| [github/](github/) | GitHub 上传 | 17 |
| [run/](run/) | 其它试跑脚本 | 7 |
| [misc/](misc/) | 其它 | 13 |

## qemu-run — 启动 QEMU 跑固件（210 个）

```
qemu-a4-cpu.sh
qemu-a4-devices.sh
qemu-a4-pc.sh
qemu-a4-pc2.sh
qemu-a4-preram.sh
qemu-a4-preram2.sh
qemu-a6x-blk3a.sh
qemu-a6x-sram.sh
qemu-a6x-sram2.sh
qemu-add-a4.sh
qemu-add-chipid.sh
qemu-add-clcd.sh
qemu-add-dsim.sh
qemu-add-fmi.sh
qemu-add-gpio.sh
qemu-add-gpio2.sh
qemu-add-i2c.sh
qemu-add-pmgr-scratch.sh
qemu-add-timer.sh
qemu-aic-eir-inert.sh
qemu-aic-eir.sh
qemu-aic-freerun.sh
qemu-aic-freerun2.sh
qemu-aic-list-masks.sh
qemu-aic-log-mask.sh
qemu-aic-logging.sh
qemu-aic-reset-state.sh
qemu-aic-revert.sh
qemu-aic-tick.sh
qemu-all-uarts.sh
qemu-arm-int.sh
qemu-bss-skip-test.sh
qemu-build2.sh
qemu-build3.sh
qemu-catch-reset.sh
qemu-cave-move.sh
qemu-cfg-mirror.sh
qemu-clcd-bits.sh
qemu-combo.sh
qemu-combo2.sh
qemu-cp15-imdef.sh
qemu-dsim-bits.sh
qemu-dsim-ff.sh
qemu-dsim-ff2.sh
qemu-dsim-fsm.sh
qemu-dsim-inasm.sh
qemu-dsim-zero.sh
qemu-dt-find.sh
qemu-dtre-stub.sh
qemu-entry-try.sh
... 还有 160 个
```

## gdb — gdb 调试（6 个）

```
gdb-5f0.sh
gdb-freeiboot-fnptr.sh
gdb-ipad4-halt-chain.sh
gdb-ipad4-panic.sh
gdb-sched.sh
gdb-yield-state.sh
```

## ghidra — Ghidra 逆向分析（27 个）

```
ghidra-analyze.sh
ghidra-analyze2.sh
ghidra-analyze3.sh
ghidra-callers.sh
ghidra-callers2.sh
ghidra-consumer.sh
ghidra-decomp-bdev.sh
ghidra-decomp-check.sh
ghidra-decomp-ctrl.sh
ghidra-decomp-fields.sh
ghidra-decomp-image.sh
ghidra-decomp-nand.sh
ghidra-decomp-panel.sh
ghidra-decomp-sig.sh
ghidra-decomp-syscfg.sh
ghidra-download.sh
ghidra-find-assets.sh
ghidra-find-release.sh
ghidra-full.sh
ghidra-ipad4.sh
ghidra-poweroff-caller.sh
ghidra-probe2.sh
ghidra-progress.sh
ghidra-resume.sh
ghidra-strrefs.sh
ghidra-syscfg-entry.sh
ghidra-unzip.sh
```

## freeiboot — FreeiBoot 编译与调试（23 个）

```
freeiboot-arm-only.sh
freeiboot-armv7.sh
freeiboot-build-files.sh
freeiboot-build-info.sh
freeiboot-build-try.sh
freeiboot-check-artifacts.sh
freeiboot-finish.sh
freeiboot-fix-aeskey.sh
freeiboot-fix-aeskey2.sh
freeiboot-fix-autostore.sh
freeiboot-fix-autostore2.sh
freeiboot-fix-autostore3.sh
freeiboot-fix-git.sh
freeiboot-fix-haskey.sh
freeiboot-fix-link.sh
freeiboot-install-scons.sh
freeiboot-nodocs.sh
freeiboot-nopie.sh
freeiboot-nowerror.sh
freeiboot-nowerror2.sh
freeiboot-py3-haskey2.sh
freeiboot-py3-print.sh
freeiboot-toolchain.sh
```

## ipad4 — iPad 4 专项实验（12 个）

```
ipad4-decrypt.sh
ipad4-dl.sh
ipad4-find-ipsw.sh
ipad4-inspect-devpage.sh
ipad4-inspect2.sh
ipad4-keys-fetch.sh
ipad4-keys-fetch2.sh
ipad4-list.sh
ipad4-wayback-cdx.sh
ipad4-wayback-proxy.sh
ipad4-wayback2.sh
ipad4-wayback3.sh
```

## patch — 打补丁 / 修镜像（13 个）

```
patch-01-assembler.sh
patch-02-archflags.sh
patch-03-warnings.sh
patch-04-symbol-macro.sh
patch-05-tests.sh
patch-06-nonposix.sh
patch-imdef-arm.sh
patch-imdef-both.sh
patch-imdef-scan.sh
patch-imdef2.sh
patch-imdef3.sh
patch-imdef4.sh
patch-ipad4-iboot.sh
```

## analyze — 静态分析 / 反汇编 / 定位（154 个）

```
analyze-dtskip.sh
analyze-epoch-log.sh
analyze-ipad4.sh
analyze-ipad4i.sh
analyze-ipad4j.sh
check-4f4.sh
check-a4-seq.sh
check-aic-state.sh
check-bigfiles.sh
check-clean-state.sh
check-consolidated.sh
check-cp15-registration.sh
check-cp15b.sh
check-delay.sh
check-dsim-log.sh
check-fb-err.sh
check-gh-poll.sh
check-git-env.sh
check-github-now.sh
check-hook-called.sh
check-ipad4-fmi.sh
check-ipad4-rsa.sh
check-jdk21-apt.sh
check-patch06.sh
check-pmgr-patch.sh
check-prepared.sh
check-re-tools.sh
check-realnand-run.sh
check-relocs.sh
check-rsa-tail.sh
check-sram-insert.sh
check-tracked.sh
check-uart-access.sh
check-udiv-cave.sh
check-udiv-ipad4.sh
check-udiv-ipad4b.sh
compare-aic.sh
dbg-vars.sh
decode-irq-panic.sh
decode-panic2.sh
disasm-1829c.sh
disasm-18960.sh
disasm-5sites.sh
disasm-amc.sh
disasm-blockdev-list.sh
disasm-clock-poll.sh
disasm-consumer.sh
disasm-div.sh
disasm-divcaller.sh
disasm-divzero.sh
... 还有 104 个
```

## fetch — 下载 / 抓密钥 / 查 wiki（48 个）

```
applewiki-direct.sh
applewiki-inspect.sh
applewiki-links.sh
applewiki-probe.sh
applewiki-wayback.sh
cdx-keys.sh
dl-ipsw.sh
install-capstone.sh
install-jdk21.sh
install-pmd3.sh
install-r2-jdk.sh
install-radare2.sh
install-tools.sh
keys-6x-extract.sh
keys-api-try.sh
keys-fetch-ipad34-page.sh
keys-hunt.sh
keys-jina.sh
keys-links-10b329.sh
keys-mirror-probe.sh
keys-page-pattern.sh
keys-probe.sh
keys-rest-fetch.sh
net-check.sh
net-probe.sh
phase-a-tests.sh
phase-a2.sh
phase-a3.sh
phase-a4.sh
phase-b.sh
phase-b2.sh
phase-b3.sh
phase-b4.sh
phase-c-link.sh
phase-d-macho.sh
phase-e-link-macho.sh
probe-ghidra-sources.sh
probe-ghproxy.sh
probe-jdk21.sh
proxy-probe.sh
proxy-probe2.sh
wayback-9x.sh
wayback-9x2.sh
wayback-broad.sh
wayback-cdx.sh
wayback-monarch.sh
wayback-prefix.sh
wiki-retry.sh
```

## build — 构建 / 生成 / 打包（16 个）

```
audit-repo.sh
build-fake-bdev.sh
build-fake-blockdev.sh
build-iboot-objects.sh
build-iboot-release.sh
build-iboot32patcher.sh
build-iboot32patcher2.sh
build-iboot32patcher3.sh
build-release-size.sh
collect-artifacts.sh
gen-mib.sh
save-freeiboot-bin.sh
verify-artifacts.sh
verify-ipsw.sh
verify-md-clean.sh
verify-repo.sh
```

## device — 真机（SSH / ioreg）（15 个）

```
ipad-apt-check.sh
ipad-apt-update.sh
ipad-cleanup.sh
ipad-install-ioreg.sh
ipad-ioreg-dump.sh
ipad-ssh-dump.sh
ipad-ssh-klog.sh
ipad-ssh-mbr.sh
ipad-ssh-more.sh
ipad-ssh-probe.sh
ipad-ssh-probe2.sh
ipad-ssh-sysctl.sh
pmd3-list.sh
pmd3-tcp.sh
pmd3-tcp2.sh
```

## github — GitHub 上传（17 个）

```
gh-commit-3docs.sh
gh-commit-simplify.sh
gh-commit-simplify2.sh
gh-create-and-push.sh
gh-forcepush-and-reauth.sh
gh-make-private.sh
gh-push-retry.sh
gh-rebuild-clean.sh
gh-remove-audit.sh
gh-remove-howto.sh
gh-verify-3docs.sh
gh-verify-repo.sh
gh-verify-simplified.sh
git-commit-docs.sh
git-init-commit.sh
git-license-commit.sh
github-device-flow.sh
```

## run — 其它试跑脚本（7 个）

```
run-align.sh
run-align2.sh
run-iboot32patcher.sh
run-sanitize.sh
run-shape3.sh
run-shape4.sh
try-rsa-patch.sh
```

## misc — 其它（13 个）

```
anchors-9.0.sh
decrypt-9.0.sh
dt-dump-run.sh
iphone-ssh-check.sh
mirror-probe.sh
mode-detect.sh
prep-fix-alignment.sh
probe.sh
score-dist.sh
shape-diagnose.sh
str-anchor-feasibility.sh
summary.sh
wsl-proxy-test.sh
```
