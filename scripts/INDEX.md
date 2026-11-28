# 脚本索引（scripts/）

> 共 561 个 `.sh`，按用途分 9 组。
> 这些是研究过程中的**一次性历史脚本**，命名即用途；想复现某个结论时，看 `docs/` 里对应章节引用的脚本名。

| 分组 | 用途 | 数量 |
| --- | --- | --- |
| [qemu-run/](qemu-run/) | 启动 QEMU 跑固件 | 110 |
| [gdb/](gdb/) | gdb 调试脚本 | 48 |
| [patch/](patch/) | 打补丁 / 修复镜像 | 29 |
| [analyze/](analyze/) | 静态分析 / 反汇编 / 定位 | 138 |
| [fetch/](fetch/) | 下载 / 抓密钥 / 装工具 | 20 |
| [build/](build/) | 构建 / 生成 / 打包 | 14 |
| [device/](device/) | 真机（iPad 4 / SSH / ioreg） | 13 |
| [github/](github/) | GitHub 上传相关 | 17 |
| [misc/](misc/) | 其它一次性脚本 | 172 |

## qemu-run — 启动 QEMU 跑固件（110 个）

```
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
qemu-arm-int.sh
qemu-cave-move.sh
qemu-clcd-bits.sh
qemu-combo.sh
qemu-combo2.sh
qemu-dsim-bits.sh
qemu-dsim-ff.sh
qemu-dsim-ff2.sh
qemu-dsim-fsm.sh
qemu-dsim-inasm.sh
qemu-dsim-zero.sh
qemu-entry-try.sh
qemu-fake-bdev-wait.sh
qemu-fake-bdev-wait2.sh
qemu-fake-bdev2.sh
qemu-fake-bdev3.sh
qemu-fake-bdev4.sh
qemu-fault-log-run.sh
qemu-fault-log.sh
qemu-fault-log2.sh
... 还有 70 个
```

## gdb — gdb 调试脚本（48 个）

```
gdb-5f0.sh
gdb-freeiboot-fnptr.sh
gdb-ipad4-halt-chain.sh
gdb-ipad4-panic.sh
gdb-sched.sh
gdb-yield-state.sh
qemu-gdb-abort.sh
qemu-gdb-abort2.sh
qemu-gdb-bssclear.sh
qemu-gdb-clcd-halt.sh
qemu-gdb-ctx.sh
qemu-gdb-div.sh
qemu-gdb-div0-ipad4.sh
qemu-gdb-div0.sh
qemu-gdb-epoch.sh
qemu-gdb-faultpc.sh
qemu-gdb-four-sites.sh
qemu-gdb-halt-caller.sh
qemu-gdb-halt-entry.sh
qemu-gdb-halt-fk.sh
qemu-gdb-halt.sh
qemu-gdb-halt3.sh
qemu-gdb-halt4.sh
qemu-gdb-helper.sh
qemu-gdb-helper2.sh
qemu-gdb-ipad4-halt2.sh
qemu-gdb-ipad4-panic.sh
qemu-gdb-ipad4-vec4.sh
qemu-gdb-ipad4-zero.sh
qemu-gdb-key.sh
qemu-gdb-lock.sh
qemu-gdb-lookup.sh
qemu-gdb-null.sh
qemu-gdb-panic-stack.sh
qemu-gdb-patched-vec.sh
qemu-gdb-poweroff.sh
qemu-gdb-prepanic.sh
qemu-gdb-quiesce.sh
qemu-gdb-regs.sh
qemu-gdb-reloc.sh
... 还有 8 个
```

## patch — 打补丁 / 修复镜像（29 个）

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
qemu-bss-skip-test.sh
qemu-epoch-0x10.sh
qemu-epoch-code.sh
qemu-fix-aic-fwd.sh
qemu-fix-cpuh.sh
qemu-fix-crlf.sh
qemu-fix-fmi-props.sh
qemu-fix-includes.sh
qemu-fix-ipad4-single.sh
qemu-fix-mirror.sh
qemu-fix-mirror2.sh
qemu-fix-order.sh
qemu-fix-pc-log.sh
qemu-fix-ram.sh
qemu-fix-timerh.sh
qemu-fix-uarts-build.sh
```

## analyze — 静态分析 / 反汇编 / 定位（138 个）

```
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
decode-irq-panic.sh
decode-panic2.sh
disasm-1829c.sh
disasm-18960.sh
disasm-5sites.sh
disasm-amc.sh
disasm-blockdev-list.sh
disasm-clock-poll.sh
... 还有 98 个
```

## fetch — 下载 / 抓密钥 / 装工具（20 个）

```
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
probe-ghidra-sources.sh
probe-ghproxy.sh
probe-jdk21.sh
```

## build — 构建 / 生成 / 打包（14 个）

```
build-fake-bdev.sh
build-fake-blockdev.sh
build-iboot-objects.sh
build-iboot-release.sh
build-iboot32patcher.sh
build-iboot32patcher2.sh
build-iboot32patcher3.sh
build-release-size.sh
gen-mib.sh
save-freeiboot-bin.sh
verify-artifacts.sh
verify-ipsw.sh
verify-md-clean.sh
verify-repo.sh
```

## device — 真机（iPad 4 / SSH / ioreg）（13 个）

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
iphone-ssh-check.sh
```

## github — GitHub 上传相关（17 个）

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

## misc — 其它一次性脚本（172 个）

```
analyze-dtskip.sh
analyze-epoch-log.sh
analyze-ipad4.sh
analyze-ipad4i.sh
analyze-ipad4j.sh
anchors-9.0.sh
applewiki-direct.sh
applewiki-inspect.sh
applewiki-links.sh
applewiki-probe.sh
applewiki-wayback.sh
audit-repo.sh
cdx-keys.sh
collect-artifacts.sh
dbg-vars.sh
decrypt-9.0.sh
dt-dump-run.sh
dump-linkorder.sh
dump-monarch.sh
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
... 还有 132 个
```
