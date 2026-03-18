# Codex 私有前向代理实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在第一台电脑上保留官方 `codex` CLI/TUI，不启用系统级梯子，通过第二台电脑的私有前向代理完成官方登录、刷新和对话。

**Architecture:** 以第二台电脑上的 GOST HTTPS 代理为主链路，第一台电脑通过 PowerShell 启动包装层仅为 `codex` 进程注入代理环境变量。仓库内交付脚本、模板和中文操作文档，明确将现有 Deno `/v1` 代理降级为历史方案而非生产主链路。

**Tech Stack:** PowerShell 5.1、Pester 3.4、GOST v3 配置文件、Markdown 文档、Git

---

## 文件结构

### 新建文件

- `deploy/second-pc/gost/gost.yaml`
  第二台电脑的 GOST HTTPS 代理模板，监听 `:443`，启用 `http` handler 和 `tls` listener，认证从外部文件加载。

- `deploy/second-pc/gost/users.txt.example`
  GOST 认证文件样例，不提交真实凭据。

- `scripts/second-pc/GostServer.psm1`
  第二台电脑启动逻辑的可测试函数，负责参数校验和 `gost` 启动命令拼装。

- `scripts/second-pc/start-gost.ps1`
  第二台电脑的入口脚本，调用 `GostServer.psm1`，支持 `-WhatIf` 干跑。

- `scripts/first-pc/CodexProxyLauncher.psm1`
  第一台电脑的可测试函数，负责校验代理地址、组装进程级环境变量和恢复现场。

- `scripts/first-pc/start-codex-with-proxy.ps1`
  第一台电脑启动官方 `codex` 的唯一入口脚本。

- `scripts/first-pc/CodexProxyDiagnostics.psm1`
  第一台电脑的诊断函数，负责本地文件检查、代理地址解析、TCP 可达性检测和日志摘要。

- `scripts/first-pc/test-codex-proxy.ps1`
  第一台电脑的一键排障脚本，输出结构化检查结果。

- `tests/powershell/GostServer.Tests.ps1`
  校验第二台电脑启动模块的参数检查和命令拼装行为。

- `tests/powershell/CodexProxyLauncher.Tests.ps1`
  校验第一台电脑启动包装层的环境变量生成和恢复逻辑。

- `tests/powershell/CodexProxyDiagnostics.Tests.ps1`
  校验诊断模块的路径发现、JSON 解析和 URI 解析逻辑。

- `tests/fixtures/auth.json`
  供诊断模块测试使用的最小 `auth.json` 样例。

- `tests/powershell/Docs.Tests.ps1`
  约束关键中文文档必须引用真实存在的脚本路径和命令。

- `docs/guides/第二台电脑部署私有代理.md`
  第二台电脑部署手册，包含证书、认证文件、端口和启动方式。

- `docs/guides/第一台电脑接入官方Codex.md`
  第一台电脑接入手册，包含启动脚本、`codex login`、最小对话验证。

### 修改文件

- `.gitignore`
  忽略真实认证文件、证书文件和本地下载的 `gost` 二进制。

- `openai-proxy/DEPLOY_GUIDE.md`
  明确 Deno `/v1` 代理只保留为历史实验路径，不再推荐作为正式方案。

- `HANDOVER.md`
  更新项目定位，说明主线已切换到“第二台电脑私有前向代理”。

## 任务拆分

### Task 1: 第二台电脑 GOST 代理骨架

**Files:**
- Create: `deploy/second-pc/gost/gost.yaml`
- Create: `deploy/second-pc/gost/users.txt.example`
- Create: `scripts/second-pc/GostServer.psm1`
- Create: `scripts/second-pc/start-gost.ps1`
- Test: `tests/powershell/GostServer.Tests.ps1`

- [ ] **Step 1: 先写失败测试，锁定启动参数和校验规则**

```powershell
Describe "New-GostStartCommand" {
    It "builds a gost config launch command" {
        $command = New-GostStartCommand `
            -GostExe "C:\tools\gost.exe" `
            -ConfigPath "D:\repo\deploy\second-pc\gost\gost.yaml"

        $command.FilePath | Should Be "C:\tools\gost.exe"
        $command.ArgumentList | Should Be @("-C", "D:\repo\deploy\second-pc\gost\gost.yaml")
    }
}

Describe "Assert-GostInputs" {
    It "throws when config file is missing" {
        { Assert-GostInputs -GostExe "C:\tools\gost.exe" -ConfigPath "D:\missing.yaml" } |
            Should Throw
    }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/GostServer.Tests.ps1 -Output Detailed`
Expected: FAIL，提示 `New-GostStartCommand` 或 `Assert-GostInputs` 未定义。

- [ ] **Step 3: 实现最小模块和入口脚本**

```powershell
function Assert-GostInputs {
    param(
        [string]$GostExe,
        [string]$ConfigPath
    )

    if (-not (Test-Path $GostExe)) { throw "gost 可执行文件不存在: $GostExe" }
    if (-not (Test-Path $ConfigPath)) { throw "gost 配置文件不存在: $ConfigPath" }
}

function New-GostStartCommand {
    param(
        [string]$GostExe,
        [string]$ConfigPath
    )

    Assert-GostInputs -GostExe $GostExe -ConfigPath $ConfigPath

    [pscustomobject]@{
        FilePath     = $GostExe
        ArgumentList = @("-C", $ConfigPath)
    }
}
```

```powershell
param(
    [string]$GostExe,
    [string]$ConfigPath = "$PSScriptRoot\..\..\deploy\second-pc\gost\gost.yaml",
    [switch]$WhatIf
)

Import-Module "$PSScriptRoot\GostServer.psm1" -Force
$command = New-GostStartCommand -GostExe $GostExe -ConfigPath $ConfigPath
if ($WhatIf) { $command; exit 0 }
& $command.FilePath @($command.ArgumentList)
```

- [ ] **Step 4: 写入 GOST 模板和认证样例**

```yaml
services:
  - name: codex-https-proxy
    addr: ":443"
    handler:
      type: http
      auther: codex-users
    listener:
      type: tls
      tls:
        certFile: C:/codex-proxy/certs/fullchain.pem
        keyFile: C:/codex-proxy/certs/privkey.pem

authers:
  - name: codex-users
    reload: 10s
    file:
      path: C:/codex-proxy/auth/users.txt
```

```text
# username password
codex REPLACE_WITH_A_LONG_RANDOM_PASSWORD
```

- [ ] **Step 5: 重跑测试并做一次干跑验证**

Run: `Invoke-Pester tests/powershell/GostServer.Tests.ps1 -Output Detailed`
Expected: PASS

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/second-pc/start-gost.ps1 -GostExe C:\tools\gost.exe -ConfigPath deploy/second-pc/gost/gost.yaml -WhatIf`
Expected: 输出 `FilePath` 和 `ArgumentList`，不真正启动进程。

- [ ] **Step 6: 提交这一批改动**

```bash
git add deploy/second-pc/gost/gost.yaml deploy/second-pc/gost/users.txt.example scripts/second-pc/GostServer.psm1 scripts/second-pc/start-gost.ps1 tests/powershell/GostServer.Tests.ps1
git commit -m "feat: add second-pc gost proxy bootstrap"
```

### Task 2: 第一台电脑 Codex 启动包装层

**Files:**
- Create: `scripts/first-pc/CodexProxyLauncher.psm1`
- Create: `scripts/first-pc/start-codex-with-proxy.ps1`
- Test: `tests/powershell/CodexProxyLauncher.Tests.ps1`

- [ ] **Step 1: 先写失败测试，锁定代理环境变量和恢复逻辑**

```powershell
Describe "New-CodexProxyEnvironment" {
    It "maps one HTTPS proxy to all process-scoped variables" {
        $envMap = New-CodexProxyEnvironment -ProxyUri "https://codex:secret@example.com:443"

        $envMap.HTTP_PROXY  | Should Be "https://codex:secret@example.com:443"
        $envMap.HTTPS_PROXY | Should Be "https://codex:secret@example.com:443"
        $envMap.ALL_PROXY   | Should Be "https://codex:secret@example.com:443"
        $envMap.NO_PROXY    | Should Be "127.0.0.1,localhost"
    }
}

Describe "Test-ProxyUriIsSupported" {
    It "rejects insecure proxy schemes" {
        { Test-ProxyUriIsSupported -ProxyUri "http://example.com:8080" } | Should Throw
    }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/CodexProxyLauncher.Tests.ps1 -Output Detailed`
Expected: FAIL，提示 `New-CodexProxyEnvironment` 未定义。

- [ ] **Step 3: 实现最小模块和启动脚本**

```powershell
function Test-ProxyUriIsSupported {
    param([string]$ProxyUri)
    $uri = [Uri]$ProxyUri
    if ($uri.Scheme -ne "https") {
        throw "只允许使用 https 代理地址，避免明文暴露认证信息。"
    }
    $true
}

function New-CodexProxyEnvironment {
    param([string]$ProxyUri)
    Test-ProxyUriIsSupported -ProxyUri $ProxyUri | Out-Null

    [ordered]@{
        HTTP_PROXY  = $ProxyUri
        HTTPS_PROXY = $ProxyUri
        ALL_PROXY   = $ProxyUri
        NO_PROXY    = "127.0.0.1,localhost"
    }
}
```

```powershell
param(
    [string]$ProxyUri,
    [string]$CodexExe = "codex",
    [switch]$DryRun,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$CodexArgs
)

Import-Module "$PSScriptRoot\CodexProxyLauncher.psm1" -Force
$envMap = New-CodexProxyEnvironment -ProxyUri $ProxyUri

if ($DryRun) { $envMap; exit 0 }

$backup = @{}
foreach ($key in $envMap.Keys) {
    $backup[$key] = [Environment]::GetEnvironmentVariable($key, "Process")
    [Environment]::SetEnvironmentVariable($key, $envMap[$key], "Process")
}

try {
    & $CodexExe @CodexArgs
}
finally {
    foreach ($key in $envMap.Keys) {
        [Environment]::SetEnvironmentVariable($key, $backup[$key], "Process")
    }
}
```

- [ ] **Step 4: 重跑测试并做干跑验证**

Run: `Invoke-Pester tests/powershell/CodexProxyLauncher.Tests.ps1 -Output Detailed`
Expected: PASS

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/start-codex-with-proxy.ps1 -ProxyUri https://codex:secret@example.com:443 -DryRun`
Expected: 输出四个进程级环境变量，不修改系统代理。

- [ ] **Step 5: 手动验证官方 Codex 启动命令**

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/start-codex-with-proxy.ps1 -ProxyUri https://codex:secret@example.com:443 -- --version`
Expected: 输出 `codex` 版本号，且命令退出后系统环境变量未被永久修改。

- [ ] **Step 6: 提交这一批改动**

```bash
git add scripts/first-pc/CodexProxyLauncher.psm1 scripts/first-pc/start-codex-with-proxy.ps1 tests/powershell/CodexProxyLauncher.Tests.ps1
git commit -m "feat: add first-pc codex proxy launcher"
```

### Task 3: 第一台电脑排障与自检脚本

**Files:**
- Create: `scripts/first-pc/CodexProxyDiagnostics.psm1`
- Create: `scripts/first-pc/test-codex-proxy.ps1`
- Create: `tests/fixtures/auth.json`
- Test: `tests/powershell/CodexProxyDiagnostics.Tests.ps1`

- [ ] **Step 1: 先写失败测试，锁定路径发现和认证摘要行为**

```powershell
Describe "Get-CodexPaths" {
    It "returns the expected auth and config file paths" {
        $paths = Get-CodexPaths -CodexHome "C:\Users\me\.codex"
        $paths.AuthJson   | Should Be "C:\Users\me\.codex\auth.json"
        $paths.ConfigToml | Should Be "C:\Users\me\.codex\config.toml"
    }
}

Describe "Get-CodexAuthSummary" {
    It "reads auth_mode and token fields from auth.json" {
        $summary = Get-CodexAuthSummary -AuthJsonPath ".\tests\fixtures\auth.json"
        $summary.AuthMode     | Should Be "chatgpt"
        $summary.HasAccessToken | Should Be $true
    }
}
```

```json
{
  "auth_mode": "chatgpt",
  "tokens": {
    "access_token": "test-access-token",
    "id_token": "test-id-token"
  }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/CodexProxyDiagnostics.Tests.ps1 -Output Detailed`
Expected: FAIL，提示诊断函数未定义。

- [ ] **Step 3: 实现最小诊断模块**

```powershell
function Get-CodexPaths {
    param([string]$CodexHome = "$env:USERPROFILE\.codex")
    [pscustomobject]@{
        CodexHome  = $CodexHome
        AuthJson   = Join-Path $CodexHome "auth.json"
        ConfigToml = Join-Path $CodexHome "config.toml"
        TuiLog     = Join-Path $CodexHome "log\codex-tui.log"
    }
}

function Get-CodexAuthSummary {
    param([string]$AuthJsonPath)
    $json = Get-Content $AuthJsonPath -Raw | ConvertFrom-Json
    [pscustomobject]@{
        AuthMode       = $json.auth_mode
        HasAccessToken = [bool]$json.tokens.access_token
        HasIdToken     = [bool]$json.tokens.id_token
    }
}
```

```powershell
function Test-ProxyTcpReachability {
    param([string]$ProxyUri)
    $uri = [Uri]$ProxyUri
    Test-NetConnection -ComputerName $uri.Host -Port $uri.Port
}
```

- [ ] **Step 4: 补上排障入口脚本**

```powershell
param(
    [string]$ProxyUri,
    [string]$CodexHome = "$env:USERPROFILE\.codex"
)

Import-Module "$PSScriptRoot\CodexProxyDiagnostics.psm1" -Force
$paths = Get-CodexPaths -CodexHome $CodexHome
$auth  = if (Test-Path $paths.AuthJson) { Get-CodexAuthSummary -AuthJsonPath $paths.AuthJson } else { $null }
$tcp   = if ($ProxyUri) { Test-ProxyTcpReachability -ProxyUri $ProxyUri } else { $null }

[pscustomobject]@{
    Paths = $paths
    Auth  = $auth
    Tcp   = $tcp
} | ConvertTo-Json -Depth 5
```

- [ ] **Step 5: 重跑测试并做一次离线验证**

Run: `Invoke-Pester tests/powershell/CodexProxyDiagnostics.Tests.ps1 -Output Detailed`
Expected: PASS

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/test-codex-proxy.ps1`
Expected: 输出 JSON，对不存在的本地文件给出明确字段，不直接崩溃。

- [ ] **Step 6: 提交这一批改动**

```bash
git add scripts/first-pc/CodexProxyDiagnostics.psm1 scripts/first-pc/test-codex-proxy.ps1 tests/fixtures/auth.json tests/powershell/CodexProxyDiagnostics.Tests.ps1
git commit -m "feat: add codex proxy diagnostics"
```

### Task 4: 中文文档、迁移说明与验收清单

**Files:**
- Create: `docs/guides/第二台电脑部署私有代理.md`
- Create: `docs/guides/第一台电脑接入官方Codex.md`
- Test: `tests/powershell/Docs.Tests.ps1`
- Modify: `.gitignore`
- Modify: `openai-proxy/DEPLOY_GUIDE.md`
- Modify: `HANDOVER.md`

- [ ] **Step 1: 先写失败测试，约束文档必须引用真实脚本路径**

```powershell
Describe "deployment docs" {
    It "references the first-pc launcher script" {
        $content = Get-Content "docs/guides/第一台电脑接入官方Codex.md" -Raw
        $content | Should Match "scripts/first-pc/start-codex-with-proxy.ps1"
    }

    It "references the second-pc gost template" {
        $content = Get-Content "docs/guides/第二台电脑部署私有代理.md" -Raw
        $content | Should Match "deploy/second-pc/gost/gost.yaml"
    }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/Docs.Tests.ps1 -Output Detailed`
Expected: FAIL，提示文档文件不存在。

- [ ] **Step 3: 编写中文部署文档和迁移说明**

```markdown
## 第二台电脑部署步骤
1. 下载 `gost` 并放到固定路径。
2. 复制 `deploy/second-pc/gost/users.txt.example` 为真实认证文件。
3. 准备受信任证书，填入 `deploy/second-pc/gost/gost.yaml`。
4. 使用 `scripts/second-pc/start-gost.ps1` 做干跑和正式启动。
```

```markdown
## 第一台电脑接入步骤
1. 运行 `scripts/first-pc/start-codex-with-proxy.ps1` 注入进程级代理。
2. 先执行 `codex login`，再执行一次最小真实对话。
3. 如失败，使用 `scripts/first-pc/test-codex-proxy.ps1` 导出诊断信息。
```

`.gitignore` 至少加入：

```gitignore
*.pem
*.key
deploy/second-pc/gost/users.txt
tools/gost/
```

`openai-proxy/DEPLOY_GUIDE.md` 增加一段迁移提示，明确它不是当前推荐路径。  
`HANDOVER.md` 更新项目总览、关键风险和正式运行方式。

- [ ] **Step 4: 重跑文档测试**

Run: `Invoke-Pester tests/powershell/Docs.Tests.ps1 -Output Detailed`
Expected: PASS

- [ ] **Step 5: 运行完整的本地回归检查**

Run: `Invoke-Pester tests/powershell -Output Detailed`
Expected: PASS，三个脚本模块测试和文档测试全部通过。

Run: `git diff --check`
Expected: 无尾随空格、无坏掉的 patch 标记。

- [ ] **Step 6: 提交这一批改动**

```bash
git add .gitignore docs/guides/第二台电脑部署私有代理.md docs/guides/第一台电脑接入官方Codex.md openai-proxy/DEPLOY_GUIDE.md HANDOVER.md tests/powershell/Docs.Tests.ps1
git commit -m "docs: add codex private proxy migration guides"
```

## 手工验收

- [ ] 在第二台电脑上执行：
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/second-pc/start-gost.ps1 -GostExe C:\tools\gost.exe -ConfigPath deploy/second-pc/gost/gost.yaml -WhatIf`
  预期：能正确打印启动命令。

- [ ] 在第一台电脑上执行：
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/start-codex-with-proxy.ps1 -ProxyUri https://codex:secret@your-domain:443 -- login`
  预期：官方登录流程能正常开始。

- [ ] 登录成功后执行：
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/start-codex-with-proxy.ps1 -ProxyUri https://codex:secret@your-domain:443 -- "hello"`
  预期：至少完成一次真实对话，不持续重连。

- [ ] 如果失败，执行：
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/test-codex-proxy.ps1 -ProxyUri https://codex:secret@your-domain:443`
  预期：得到包含本地路径、认证摘要和 TCP 连通性的 JSON 诊断结果。

## 参考资料

- OpenAI Codex 认证说明：https://developers.openai.com/codex/auth
- OpenAI Codex 配置说明：https://developers.openai.com/codex/config-reference
- GOST Authentication：https://latest.gost.run/en/concepts/auth/
- GOST TLS Listener：https://latest.gost.run/en/reference/listeners/tls/
