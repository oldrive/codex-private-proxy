# 借助 Deno 中转站使用 Codex（GPT-5.4）完整操作手册

> 迁移说明：本文档属于旧的 Deno `/v1` 代理路线，仅保留作历史调试和对照示例。当前正式主线已经切换为“跨公网受限 SSH PTY 桥接 + 项目镜像/快照同步”，请优先改看 `docs/guides/第二台电脑部署Codex桥接入口.md` 和 `docs/guides/第一台电脑桥接使用Codex.md`。

> **重要提示：以下步骤仅供历史对照，不是当前正式主线。**
> 当前应优先参考新的桥接指南，不要把本文当作新的部署起点。

## 一、方案背景

**问题**：电脑无法直接访问 OpenAI，也不能通过代理访问。

**目标**：利用 ChatGPT Plus 会员身份，通过 Deno 中转站调用 Codex API，使用 GPT-5.4 模型。

**架构**：

```
电脑 Codex CLI  ──>  Deno Deploy 中转站  ──>  OpenAI API（GPT-5.4）
    （国内）            （海外服务器）           （海外）
```

**核心思路**：Deno Deploy 部署在海外，可以直接访问 OpenAI。我们把它当作"桥梁"，Codex CLI 发请求给 Deno Deploy，Deno Deploy 再转发给 OpenAI。

---

## 二、前提条件

- 一个 ChatGPT Plus 会员账号
- 一部能访问 chatgpt.com 的 iPhone（用于获取 Token）
- 一个 GitHub 账号（用于注册 Deno Deploy）
- 电脑已安装 Node.js（用于安装 Codex CLI）

---

## 三、涉及的文件说明

```
openai-proxy/
├── main.ts      # 中转站核心代码，部署到 Deno Deploy
└── deno.json    # 本地开发调试配置，部署时不需要
```

| 文件 | 用途 | 是否需要部署 |
|------|------|-------------|
| `main.ts` | 中转站服务代码，接收请求并转发到 OpenAI | 是 |
| `deno.json` | 本地运行调试的快捷命令配置 | 否 |

---

## 四、操作步骤

### 第 1 步：部署 Deno 中转站

#### 1.1 注册 Deno Deploy

1. 浏览器访问 https://dash.deno.com
2. 点击 "Sign in with GitHub"，用 GitHub 账号登录

#### 1.2 创建项目

1. 登录后点击 "New Playground"
2. 清空编辑器中的默认代码
3. 将 `main.ts` 的**全部内容**粘贴进去
4. 点击右上角 "Save & Deploy"

#### 1.3 记录部署地址

部署成功后，页面顶部会显示你的项目地址，格式如：

```
https://xxx-xxx-xxx.deno.dev
```

这就是你的**中转站地址**，后续要用到。

#### 1.4 验证部署是否成功

在浏览器中访问你的中转站地址，如果返回类似以下 JSON，说明部署成功：

```json
{"status":"ok","service":"OpenAI API Proxy","timestamp":"..."}
```

---

### 第 2 步：获取 ChatGPT Token（iPhone 操作）

> 这一步需要在能访问 chatgpt.com 的设备上操作（如 iPhone）。

#### 2.1 在 iPhone Safari 中登录 ChatGPT

1. 打开 Safari，访问 https://chatgpt.com
2. 使用你的 ChatGPT Plus 账号登录
3. 确认已成功登录（能看到聊天界面）

#### 2.2 获取 Access Token

1. 在 Safari 地址栏中输入并访问：
   ```
   https://chat.openai.com/api/auth/session
   ```
2. 页面会显示一段 JSON 文本，类似：
   ```json
   {
     "user": {"id": "...", "email": "xxx@xxx.com", ...},
     "accessToken": "eyJhbGciOiJSUzI1NiIs..."
   }
   ```
3. 找到 `accessToken` 字段后面的长字符串（以 `eyJ` 开头）
4. **全选并复制**这个字符串（不包含引号）

> 提示：字符串很长，注意要完整复制，不要遗漏。

#### 2.3 生成 auth.json（可选辅助工具）

你也可以在 iPhone 上访问中转站的辅助页面来生成 auth.json：

```
https://你的中转站地址/token-helper
```

在页面中粘贴 accessToken，点击"生成 auth.json"，即可获得格式化好的 JSON。

---

### 第 3 步：配置电脑端

#### 3.1 安装 Codex CLI

打开 PowerShell，运行：

```powershell
npm install -g @openai/codex
```

验证安装：

```powershell
codex --version
```

#### 3.2 创建认证文件 auth.json

```powershell
# 创建 .codex 目录
mkdir -Force $env:USERPROFILE\.codex

# 用记事本打开 auth.json
notepad $env:USERPROFILE\.codex\auth.json
```

在记事本中粘贴以下内容（将 `你复制的accessToken` 替换为实际值）：

```json
{
  "access_token": "你复制的accessToken",
  "token_type": "Bearer"
}
```

保存并关闭记事本。

#### 3.3 创建配置文件 config.toml

```powershell
notepad $env:USERPROFILE\.codex\config.toml
```

在记事本中粘贴以下内容（将 `你的中转站地址` 替换为实际地址）：

```toml
model = "gpt-5.4"
model_provider = "openai"

[api_base_urls]
openai = "https://你的中转站地址/v1"
```

保存并关闭记事本。

#### 3.4 最终文件结构确认

```
C:\Users\你的用户名\.codex\
├── auth.json        # 认证信息（Token）
└── config.toml      # 配置信息（中转站地址、模型）
```

---

### 第 4 步：开始使用

```powershell
# 交互模式
codex

# 单次提问
codex "用 Python 写一个快速排序"

# 指定模型
codex --model gpt-5.4 "解释一下什么是闭包"
```

---

## 五、工作原理

```
┌──────────────┐          ┌──────────────────┐         ┌──────────────┐
│  你的电脑     │  请求     │  Deno Deploy      │  转发    │  OpenAI API  │
│  Codex CLI   │ ───────> │  中转站            │ ──────> │  GPT-5.4     │
│  (国内)       │ <─────── │  (海外服务器)       │ <────── │              │
└──────────────┘  响应     └──────────────────┘  响应    └──────────────┘
```

1. Codex CLI 读取 `config.toml`，将请求发送到中转站地址
2. Codex CLI 读取 `auth.json`，在请求中携带认证 Token
3. 中转站收到请求，原样转发给 `api.openai.com`
4. OpenAI 验证 Token（你的 Plus 会员身份），返回结果
5. 中转站将结果返回给 Codex CLI

---

## 六、常见问题

### Q1：Token 过期了怎么办？

Token 有效期约 30 天。过期后重复「第 2 步」重新获取，替换 `auth.json` 中的内容即可。

### Q2：如何确认中转站是否正常工作？

浏览器访问 `https://你的中转站地址/health`，应返回：
```json
{"status":"ok","service":"OpenAI API Proxy"}
```

### Q3：Codex CLI 报错连接失败？

检查以下几项：
1. `config.toml` 中的地址是否正确（注意结尾有 `/v1`）
2. `auth.json` 中的 Token 是否有效
3. Deno Deploy 项目是否正常运行

### Q4：Deno Deploy 免费额度够用吗？

Deno Deploy 免费计划包含：
- 每月 100 万次请求
- 每月 100 GB 出站流量
- 个人使用绑绑有余

### Q5：安全吗？

- 你的 Token 只存在本地 `auth.json` 中，不会上传到中转站
- 中转站只做请求转发，不存储任何数据
- 建议不要将 `auth.json` 分享给他人

### Q6：config.toml 和环境变量有什么区别？

两者作用相同，都是告诉 Codex CLI 中转站地址。区别：

| 方式 | 优点 | 缺点 |
|------|------|------|
| `config.toml` 文件 | 一次配置永久生效 | 修改需编辑文件 |
| 环境变量 | 灵活切换，适合多环境 | 需每次设置或写入启动脚本 |

已配置 `config.toml` 就不需要环境变量。如果你想临时切换中转站地址，可以用环境变量覆盖：

```powershell
# 临时设置（仅当前终端窗口有效）
$env:OPENAI_BASE_URL = "https://另一个中转站地址/v1"
```

### Q7：deno.json 文件是干什么的？

这是 Deno 项目的本地开发配置文件，定义了调试用的快捷命令。类似于 Node.js 的 `package.json`。

**部署到 Deno Deploy 时不需要这个文件**，只有在本地调试中转站代码时才用到：

```bash
# 本地开发调试（需安装 Deno 运行时）
deno task dev    # 开发模式，修改代码自动重启
deno task start  # 生产模式运行
```

---

## 七、维护与更新

### Token 定期更新

建议每月初在 iPhone 上重新获取 Token 并更新 `auth.json`。

### 中转站代码更新

如需修改中转站逻辑：
1. 登录 https://dash.deno.com
2. 打开你的项目
3. 编辑代码并保存
4. 自动重新部署

---

## 八、快速参考卡片

```
中转站地址：https://你的项目名.deno.dev
Token 获取：https://chat.openai.com/api/auth/session（iPhone Safari）
辅助工具页：https://你的项目名.deno.dev/token-helper
健康检查：  https://你的项目名.deno.dev/health

配置文件路径（Windows）：
  认证：C:\Users\用户名\.codex\auth.json
  配置：C:\Users\用户名\.codex\config.toml

常用命令：
  codex                           # 交互模式
  codex "你的问题"                 # 单次提问
  codex --model gpt-5.4 "问题"    # 指定模型
```
