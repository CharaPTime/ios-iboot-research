# GitHub Studio 登录步骤（图文流程）

> 这个插件**不自带 OAuth App**，需要你自己注册一个（1 分钟），拿到 `Client ID` 填进去才能登录。

---

## 第 1 步：注册一个 GitHub OAuth App

打开 👉 <https://github.com/settings/applications/new>

按下面填：

| 字段 | 填什么 |
| --- | --- |
| **Application name** | `DeepSeek GitHub Studio` |
| **Homepage URL** | `https://github.com/zhaohaix/DeepSeek-GitHub` |
| **Application description** | 留空 |
| **Authorization callback URL** | `https://github.com/zhaohaix/DeepSeek-GitHub` |

然后**勾选最下面那个**：

```
☑ Enable Device Flow
```

点 **Register application**。

---

## 第 2 步：复制 Client ID

注册成功后页面会显示：

```
Client ID:  Ov23liXXXXXXXXXXXXXX
```

**复制这串**（不是 Client Secret，Secret 不用）。

---

## 第 3 步：在 DSH 里填 Client ID

打开 DSH 的 **设置（⚙️）→ GitHub** 标签页：

1. 把 Client ID 粘进输入框
2. 点 **保存**

> 如果设置里没有 GitHub 标签：先点左侧 **全部功能 → 插件 → GitHub**，面板在那边；
> 或者把页面刷新一次（插件已启用，只是界面可能要重载）。

---

## 第 4 步：登录

1. 在同一个面板点 **登录 GitHub**
2. 面板会显示一个 **设备代码**，形如 `A1B2-C3D4`
3. 点它给的链接：<https://github.com/login/device>
4. 粘贴代码 → **Continue** → **Authorize**
5. 回到 DSH，面板会显示已登录（`github_account` 就能读到你的账号了）

---

## 第 5 步：告诉我一声

登录完成后你说一声，我就用这些工具干活：

| 工具 | 作用 |
| --- | --- |
| `github_create_repository` | 建 `ios-iboot-research` 仓库 |
| `github_commit_files` | 提交 README/文档/脚本 |
| `github_create_release` | 发版本 |
| `github_upload_release_asset` | 传安装包 |

每个写操作都会**先给你一个确认页**，你点了才真正执行。

---

## 常见问题

| 问题 | 解决 |
| --- | --- |
| 设置里找不到 GitHub | 刷新页面；或去「全部功能 → 插件 → GitHub」 |
| 点登录没反应 | 检查 Client ID 是否保存成功、OAuth App 是否勾了 Enable Device Flow |
| 授权页提示 code 过期 | 重新点「登录 GitHub」拿新的设备码（有效期 15 分钟） |
| 想退出 | 面板里点断开；或去 GitHub 设置撤销授权 |

---

## 如果实在不想弄 OAuth

还有一条老路：**直接用 git 推送**（不需要插件），见 [PUSH.md](PUSH.md)：
建个 Personal Access Token，三行命令就推上去了。

---

*生成于 2026-11-29。*
