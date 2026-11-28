# 怎么开赞助（GitHub Sponsors 与替代方案）

> 先给结论：**GitHub Sponsors 在中国大陆目前无法直接开通**（收款需要「受支持地区」的银行账户）。
> 但可以用 **FUNDING.yml** 把 Sponsor 按钮指向国内平台（爱发电等），效果一样。

---

## 一、GitHub Sponsors 的硬性要求

| 要求 | 说明 |
| --- | --- |
| 年满 18 岁 | — |
| GitHub 账号开启 2FA | 必须 |
| **收款银行账户在受支持地区** | ⚠️ 关键门槛 |
| Stripe Connect 可用 | GitHub 通过 Stripe 打款 |

**受支持地区**（部分）：美国、加拿大、英国、欧盟各国、日本、韩国、新加坡、澳大利亚、新西兰、香港、台湾等。
**中国大陆不在列表内** → 无法直接开通 Sponsors 收款。

> 如果你有**香港/新加坡/美国**等地的银行账户（本人名下），可以按下面的步骤开通。

---

## 二、如果你有受支持地区的账户：开通 GitHub Sponsors

1. 打开 <https://github.com/sponsors>
2. 点 **Join the waitlist / Get started**
3. 选择 **Individual（个人）** 或 **Organization**
4. 填写：
   - 简介（一句话说明你做什么）
   - 赞助档位（例如 $5 / $10 / $25 每月的权益，可留空）
   - **Stripe 收款账户**（受支持地区的银行）
5. 提交审核（通常 1–2 周）
6. 通过后，你的仓库页会出现 **Sponsor** 按钮

---

## 三、在受支持地区之外：用 FUNDING.yml 指向国内平台（推荐）

GitHub 支持在仓库里放一个 `FUNDING.yml`，它会在仓库页显示 **Sponsor** 按钮，
可以指向**任何平台的链接**（包括爱发电、Ko-fi、支付宝赞赏码）。

### 步骤

1. 在仓库根目录建 `.github/FUNDING.yml`
2. 填入下面内容（已生成模板，见 `E:\iOS\iboot-build\.github\FUNDING.yml`）：

```yaml
# 这些是 GitHub Sponsors 官方支持的平台
github: [你的GitHub用户名]

# 任意自定义链接（国内平台放这里）
custom: ["https://afdian.com/a/你的ID", "https://ko-fi.com/你的ID"]
```

3. 提交后，仓库页右上角会出现 **Sponsor ♥** 按钮

---

## 四、国内可用的赞助平台对比

| 平台 | 收款方式 | 特点 | 适合 |
| --- | --- | --- | --- |
| **爱发电 Afdian** | 支付宝/微信 | 国内最流行，支持「赞助/订阅/商品」 | ⭐ 首选 |
| **Ko-fi** | PayPal / Stripe | 国际通用，界面简洁 | 有海外支持者 |
| **Patreon** | PayPal / 银行 | 订阅制，国际主流 | 有稳定订阅 |
| **Open Collective** | 银行/PayPal | 透明账目，适合团队项目 | 团队/基金会 |
| **微信/支付宝赞赏码** | 直接到账 | 零门槛，贴张图即可 | 随手赞助 |
| **Buy Me a Coffee** | Stripe | 需要 Stripe 账户 | 海外用户多 |

### 爱发电开通（最省事）

1. <https://afdian.com> 注册
2. 创建「创作者主页」，设置赞助档位（如 ¥9.9 / ¥29 / ¥99 每月）
3. 把主页链接填进 `FUNDING.yml` 的 `custom:`
4. 在 README 里加一行：

```markdown
[![赞助我](https://img.shields.io/badge/赞助-爱发电-946ce6?style=flat)](https://afdian.com/a/你的ID)
```

### 微信/支付宝赞赏码（零门槛）

1. 微信/支付宝 App 里生成「赞赏码」图片
2. 放进仓库 `assets/sponsor-qr.png`
3. README 里加：

```markdown
![赞赏码](assets/sponsor-qr.png)
```

---

## 五、给这个项目写赞助页的建议

赞助文案可以这样写（中文）：

> 这个项目在没有任何参考资料的情况下，把 iOS 9 的 iBoot 源码整理成可构建的仓库，
> 用 Ghidra 逆向了 1000+ 个函数，在 QEMU 里复刻了 3 台设备（A5/A6X/A4），
> 并从越狱的 iPad 4 上读出了真实 NAND 几何。
> 所有文档与脚本都已开源。如果它对你有帮助，欢迎赞助我继续做下去。

**赞助档位建议**：
| 档位 | 权益（可选） |
| --- | --- |
| ¥9.9/月 | 赞助者名单（README 致谢区） |
| ¥29/月 | 优先回答问题 |
| ¥99/月 | 定制分析（例如你关心的某个固件流程） |

---

## 六、检查清单

- [ ] 仓库已上传并公开
- [ ] README 顶部有 Sponsor 徽章
- [ ] `.github/FUNDING.yml` 已提交
- [ ] 赞助平台主页已建好（爱发电/赞赏码）
- [ ] 仓库 Issues 打开（方便接受咨询）
- [ ] 加 LICENSE（研究用途建议 MIT，但**不要**打包 Apple 固件）

---

## 七、注意事项

1. **不要**把 Apple 的 IPSW、解密后的 iBoot/LLB/iBSS 上传到公开仓库 —— 有版权风险；
2. 赞助收入属于个人所得，国内平台会代扣或需自行申报；
3. GitHub Sponsors 如果以后支持中国大陆，可以再切回来。

---

*生成于 2026-11-29。*
