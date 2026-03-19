# CODEX 交接文档 - OpenAI API Proxy (Deno Deploy)

> 本文档供 Codex 或后续开发者快速理解项目全貌，基于 DEPLOY_GUIDE.md 及源码整理。

## 0. 当前正式主线

仓库当前正式路线已经切换为“跨公网受限 SSH PTY 桥接 + 项目镜像/快照同步”。

如果你在找新的部署和使用入口，请优先看：

- `docs/guides/第二台电脑部署Codex桥接入口.md`
- `docs/guides/第一台电脑桥接使用Codex.md`

`openai-proxy/` 下的 Deno `/v1` 代理，以及历史上围绕 `GOST` 或其他前向代理写下的材料，只保留为历史调试与迁移对照，不再是当前正式主线，也不建议继续往那个方向扩展。

---

> **重要提示：以下内容仅保留为历史调试 / 迁移对照，不是当前正式主线。**
> 如果你要继续当前方案，请优先查看 `docs/guides/第二台电脑部署Codex桥接入口.md` 和 `docs/guides/第一台电脑桥接使用Codex.md`。

## 1. 项目定位

本项目是一个 **OpenAI API 反向代理中转站**，部署于 Deno Deploy（海外节点），解决国内环境无法直接访问 OpenAI API 的问题。

**数据流**：

```
Codex CLI（国内电脑） ──HTTP──> Deno Deploy 中转站（海外） ──HTTP──> api.openai.com
                     <──响应──                          <──响应──
```

**使用场景**：借助 ChatGPT Plus 会员身份，通过中转站调用 GPT-5.4 模型。

---

## 2. 技术栈

| 技术 | 用途 |
|------|------|
| Deno / TypeScript | 中转站服务端运行时 & 语言 |
| Deno Deploy | 托管平台（海外节点，免费计划：100万次/月请求 + 100GB/月流量） |
| Deno.serve() | HTTP 服务入口 |
| OpenAI REST API | 被代理的目标 API |
| Codex CLI (`@openai/codex`) | 客户端工具，通过 npm 安装 |

---

## 3. 项目结构

```
刷视频/
├── openai-proxy/
│   ├── main.ts              # [核心] 中转站服务，部署到 Deno Deploy Playground
│   ├── deno.json            # 本地开发配置（deno task dev/start）
│   └── DEPLOY_GUIDE.md      # 面向终端用户的完整部署操作手册
├── search_binary.js         # 辅助调试脚本（搜索 codex.exe 二进制中的 token 相关字符串）
└── HANDOVER.md              # 本交接文档
```

| 文件 | 部署 | 说明 |
|------|:----:|------|
| `openai-proxy/main.ts` | 是 | 唯一需要部署的文件，粘贴到 Deno Deploy Playground 即可 |
| `openai-proxy/deno.json` | 否 | 本地调试用，定义 `dev`（热重载）和 `start` 两个 task |
| `openai-proxy/DEPLOY_GUIDE.md` | 否 | 用户操作手册，覆盖从部署到使用的完整流程 |
| `search_binary.js` | 否 | 开发调试工具，用于逆向分析 codex.exe 中 token 认证相关字符串 |

---

## 4. main.ts 代码架构

文件约 391 行，分为以下模块：

### 4.1 配置区（L10-L23）

```typescript
const TARGET_API_HOST = "https://api.openai.com";  // 代理目标
const getApiKey = () => Deno.env.get("API_KEY") || "";  // 可选环境变量
const API_KEYWORDS = ['models', 'chat', 'completions', ...];  // 路径自动补全关键字
```

- `TARGET_API_HOST`：硬编码目标为 OpenAI 官方 API
- `API_KEY`：环境变量，可选。客户端已带 Authorization 头时不使用
- `API_KEYWORDS`：13 个关键字，用于路径自动补全（无 `/v1` 前缀时自动加上）

### 4.2 Token Helper 页面（L27-L270）

内嵌的完整 HTML 页面（`TOKEN_HELPER_HTML` 常量），提供以下功能：

- 引导用户从 `https://chat.openai.com/api/auth/session` 获取 Session JSON
- 解析 Session JSON，提取 `accessToken`（JWT 格式）
- 从 JWT payload 中提取用户信息（email、userId、accountId）
- **构造 `id_token`**：自签 JWT（签名为 `base64url('proxy-generated-token')` 占位符），包含以下 claims：
  - `iss`: `https://auth0.openai.com/`
  - `aud`: `DRivsnm2Mu42T3KOpqdtwB3NYviHYzwD`
  - `chatgpt_plan_type`: `plus`
  - 有效期 30 天
- 生成 Codex CLI 所需格式的 `auth.json`：
  ```json
  {
    "tokens": {
      "id_token": "构造的JWT",
      "access_token": "原始accessToken",
      "refresh_token": "",
      "account_id": "..."
    },
    "last_refresh": "ISO时间戳"
  }
  ```

**关键假设**：Codex CLI 不验证 id_token 的签名，仅解析 payload 中的 claims。

### 4.3 日志工具（L274-L286）

`logRequest()` 和 `logResponse()` 函数，打印请求/响应的时间戳、方法、路径、body 前 500 字符到控制台。

### 4.4 请求处理主逻辑（L290-L386）

`handleRequest(req: Request): Promise<Response>` 路由分发：

| 路径 | 行为 |
|------|------|
| `/` 或 `/health` | 返回健康检查 JSON（status、service、timestamp、endpoints 列表） |
| `/token-helper` | 返回 Token Helper HTML 页面 |
| `/v1/*` | 原样转发到 `api.openai.com/v1/*` |
| `/{API_KEYWORD}/*` | 自动补全 `/v1` 前缀后转发（如 `/chat/completions` -> `/v1/chat/completions`） |
| 其他路径 | 直接转发到 `api.openai.com` + 该路径 |

**代理转发细节**：

1. 仅对 POST/PUT 读取请求体
2. 克隆请求头，排除 `host`、`content-length`、`transfer-encoding`
3. 设置 `host` 为目标主机
4. 若请求无 `Authorization` 头，从环境变量 `API_KEY` 补充
5. `fetch()` 转发到 OpenAI，克隆响应用于日志后返回
6. 异常返回 HTTP 500 + JSON 错误信息

### 4.5 服务启动（L390）

```typescript
Deno.serve(handleRequest);
```

使用 Deno 内置 HTTP 服务器，无需指定端口（Deno Deploy 自动分配）。

---

## 5. 部署方式

**平台**：Deno Deploy Playground（在线编辑器模式）

**步骤**：
1. 用 GitHub 账号登录 https://dash.deno.com
2. 点击 "New Playground"
3. 粘贴 `main.ts` 全部内容
4. 点击 "Save & Deploy"
5. 获得部署地址 `https://{project-name}.deno.dev`

**验证**：访问根路径返回 `{"status":"ok","service":"OpenAI API Proxy",...}`

**更新**：在 Playground 中直接编辑代码，保存即自动重新部署。

---

## 6. 客户端配置（Codex CLI）

安装：`npm install -g @openai/codex`

需要在 `%USERPROFILE%\.codex\` 下创建两个文件：

**auth.json**（认证信息）：
```json
{
  "access_token": "eyJ...（从 iPhone Safari 获取的 accessToken）",
  "token_type": "Bearer"
}
```
或使用 `/token-helper` 页面生成的完整 tokens 格式。

**config.toml**（指向中转站）：
```toml
model = "gpt-5.4"
model_provider = "openai"

[api_base_urls]
openai = "https://{你的中转站地址}/v1"
```

也可通过环境变量 `$env:OPENAI_BASE_URL` 临时覆盖。

---

## 7. 环境变量

| 变量 | 设置位置 | 用途 | 必需 |
|------|---------|------|:----:|
| `API_KEY` | Deno Deploy 项目设置 | 当客户端未带 Authorization 头时使用的 OpenAI API Key | 否 |

---

## 8. 安全相关说明

1. **Token 存储**：accessToken 仅存在用户本地 `auth.json`，中转站不存储任何数据
2. **中转站角色**：纯透传，不修改请求/响应内容，不持久化任何信息
3. **id_token 自签**：Token Helper 生成的 id_token 签名为占位符，安全性依赖于 Codex CLI 不校验签名
4. **日志输出**：请求/响应 body 前 500 字符会打印到 Deno Deploy 控制台日志，生产环境需注意敏感信息

---

## 9. 已知限制与注意事项

1. **Token 有效期**：ChatGPT accessToken 有效期约 14-30 天，需定期在 iPhone 上重新获取
2. **API 路径硬编码**：`API_KEYWORDS` 数组（13 个关键字）硬编码，OpenAI 新增 API 端点需手动补充
3. **非流式响应**：当前实现 `await responseClone.text()` 会将响应全部读入内存再返回，对大型流式响应（如 SSE）可能有兼容性问题
4. **无鉴权保护**：中转站本身无访问控制，任何知道地址的人都可以使用（依赖客户端自带 Token）
5. **Deno Deploy 免费额度**：每月 100 万次请求 + 100 GB 出站流量，个人使用充足

---

## 10. search_binary.js 说明

这是一个 Node.js 调试脚本，用于在本地 `codex.exe` 二进制中搜索 token/auth 相关的字符串模式：
- 搜索包含 "invalid" + "token" 的可打印字符串
- 搜索包含 "IdToken" 的字符串
- 搜索包含 "id_token" 的字符串

**用途**：逆向了解 Codex CLI 的认证机制（如 auth.json 的字段格式要求），帮助调试 Token 相关问题。硬编码了本机 codex.exe 路径，不可直接移植。

---

## 11. 快速验证清单

| 检查项 | 方法 |
|--------|------|
| 中转站部署状态 | 访问 `https://{地址}/` 或 `/health`，返回 `{"status":"ok",...}` |
| Token Helper 页面 | 访问 `https://{地址}/token-helper`，显示 auth.json 生成器 |
| API 代理转发 | 带有效 Token 请求 `https://{地址}/v1/models`，返回模型列表 |
| Codex CLI 安装 | `codex --version` |
| 端到端连通 | `codex "hello"` 能正常返回 |

---

## 12. 后续改进方向（供参考）

- 增加中转站访问鉴权（如共享密钥），防止地址泄露后被滥用
- 支持 SSE 流式响应透传，避免大响应全量缓存
- 将 `API_KEYWORDS` 改为前缀匹配或正则，减少硬编码维护
- 添加请求频率限制
- 支持多 API Key 轮换
