# 上传到你的 GitHub（3 步）

> 本地仓库已经初始化并提交好了（806 个文件，约 7.2 MB）。
> 我不能替你登录 GitHub，所以**推送这一步需要你在自己电脑上执行**（下面给命令）。

---

## 第 1 步：在 GitHub 建一个空仓库

1. 打开 <https://github.com/new>
2. Repository name 填：`ios-iboot-research`（或你喜欢的名字）
3. **不要**勾选 "Add a README" / ".gitignore" / "license"（保持空仓库）
4. 点 Create repository

建好后你会看到一个地址，例如：

```
https://github.com/<你的用户名>/ios-iboot-research.git
```

---

## 第 2 步：创建访问令牌（Token）

1. 打开 <https://github.com/settings/tokens> → **Generate new token (classic)**
2. Note 随便填（如 `push-iboot`），Expiration 选 30 天
3. 勾选 **`repo`** 权限
4. 生成后复制令牌（`ghp_...`），**只显示一次**

> 也可以装 `gh` CLI 后 `gh auth login`，那样不用手动管 token。

---

## 第 3 步：推送（在 Windows 的 Git Bash 或 PowerShell 里）

```bash
cd E:\iOS\iboot-build

git remote add origin https://github.com/<你的用户名>/ios-iboot-research.git
git branch -M main
git push -u origin main
```

推送时会要求输入用户名和密码 —— **密码位置粘贴你的 token**（`ghp_...`）。

### 如果不想每次输 token

```bash
# 让 git 记住凭据（Windows 凭据管理器）
git config --global credential.helper manager
```

之后第一次输入后就会保存。

### 用 SSH（可选，更安全）

```bash
# 1) 生成密钥（如果没有）
ssh-keygen -t ed25519 -C "your@email"

# 2) 把 ~/.ssh/id_ed25519.pub 的内容贴到
#    https://github.com/settings/keys

# 3) 改用 SSH 地址
git remote set-url origin git@github.com:<你的用户名>/ios-iboot-research.git
git push -u origin main
```

---

## 如果推送失败

| 报错 | 原因 | 解决 |
| --- | --- | --- |
| `remote: Support for password authentication was removed` | 用了账号密码而不是 token | 密码处粘贴 token |
| `remote: Repository not found` | 仓库名/用户名写错，或 token 无 repo 权限 | 检查地址与 token 权限 |
| `failed to push some refs` | 远端非空（勾了 README） | `git pull --rebase origin main` 后再 push |
| `RPC failed; HTTP 413` | 网络问题 | 重试，或改用 SSH |

---

## 上传后会有什么

```
ios-iboot-research/
├── README.md          ← 中文索引
├── README.en.md       ← 英文索引
├── 117 篇 .md 文档
├── 600+ 个脚本
├── artifacts/         补丁镜像（约 4 MB）
├── ghidra_scripts/    Ghidra 无头脚本
├── freeiboot/ un1box/ 参考源码
├── iboot32patcher/    补丁工具
└── ipad34-dump/       真机设备树导出（不含 64MB 磁盘镜像）
```

`.gitignore` 已排除：`artifacts/*.log`（十几 MB 日志）、`ipad34-dump/first64m.img`（64 MB）、`__pycache__`。

---

## 建议再补的三样东西

| 文件 | 用途 |
| --- | --- |
| `LICENSE` | 选一个（研究用途可用 MIT；注意 iBoot 源码本身版权属 Apple，别把它打包进来） |
| `README` 里的截图/流程图 | 提高可读性 |
| GitHub Topics | 仓库页右上角 ⚙️ 加 `ios` `iboot` `reverse-engineering` `qemu` |

> ⚠️ **版权提醒**：这个仓库只放**分析文档、脚本和我们自己生成的补丁**，
> 不要上传 Apple 的原始固件（IPSW、解密后的 iBoot/LLB 等）。
> `E:\iOS\iboot` 那份源码也建议**单独私有**，不要和这里一起公开。
