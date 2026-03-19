# Codex 跨公网受限 PTY 桥接实现计划

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** 在第一台 `Windows 11` 电脑上通过终端桥接方式使用第二台 `Windows 11` 电脑上的官方 `codex`，实现单项目、单会话的近似原生 TUI 体验。

**Architecture:** 第一阶段不再实现跨公网前向代理，而是实现“项目快照同步 + 受限 SSH PTY 附着”闭环。第一台电脑负责项目打包、上传、发起远端官方 `codex` PTY 会话，以及会话结束后的改动回收；第二台电脑负责镜像工作区、受限会话入口和官方 `codex` 运行环境。

**Tech Stack:** PowerShell 5.1、OpenSSH Client/Server、`robocopy`、`Compress-Archive` / `Expand-Archive`、Pester 3.4、Markdown、Git

---

## 文件结构

### 新建文件

- `scripts/common/CodexBridgePaths.psm1`
  第一台和第二台共享的路径与项目 key 规则，负责从本地项目路径导出稳定的镜像目录名和临时归档名。

- `scripts/second-pc/CodexBridgeRemote.psm1`
  第二台电脑远端模块，负责校验桥接参数、准备镜像目录、接收 zip 快照、导出结果快照，以及生成远端 `codex` 启动命令。

- `scripts/second-pc/start-codex-bridge-session.ps1`
  第二台电脑桥接入口脚本，支持 `receive`、`launch`、`pack` 三种动作，供本地 SSH/远端强制命令复用。

- `deploy/second-pc/openssh/sshd_config.codex-bridge.example`
  第二台电脑 OpenSSH 受限入口模板，展示 `Match User`、`ForceCommand`、`AllowTcpForwarding no` 等最小限制。

- `scripts/first-pc/CodexBridgeSync.psm1`
  第一台电脑同步模块，负责本地 staging、副本压缩、`scp.exe` 上传/下载命令组装，以及回写时的 `robocopy` 覆盖策略。

- `scripts/first-pc/CodexBridgeLauncher.psm1`
  第一台电脑桥接编排模块，负责参数校验、前置同步、SSH PTY 启动、退出码传播和会话结束后的回收同步。

- `scripts/first-pc/start-codex-bridge.ps1`
  第一台电脑统一入口脚本，用于启动单项目桥接会话。

- `scripts/first-pc/CodexBridgeDiagnostics.psm1`
  第一台电脑桥接诊断模块，负责检查 `ssh.exe` / `scp.exe`、本地项目路径、桥接参数以及可选的 TCP 连通性。

- `scripts/first-pc/test-codex-bridge.ps1`
  第一台电脑一键诊断脚本，输出结构化 JSON。

- `tests/powershell/CodexBridgePaths.Tests.ps1`
  校验共享路径模块的项目 key 稳定性和目录命名规则。

- `tests/powershell/CodexBridgeRemote.Tests.ps1`
  校验远端模块的路径推导、动作校验和启动命令生成。

- `tests/powershell/CodexBridgeSync.Tests.ps1`
  校验本地同步模块对 staging、zip、`ssh.exe` / `scp.exe` 参数的组装行为。

- `tests/powershell/CodexBridgeLauncher.Tests.ps1`
  校验桥接编排模块的调用顺序、退出码传播和失败清理。

- `tests/powershell/CodexBridgeDiagnostics.Tests.ps1`
  校验诊断模块的路径发现、工具检测和 JSON 输出。

- `tests/powershell/CodexBridgeDocs.Tests.ps1`
  约束中文桥接文档必须引用真实存在的脚本和配置模板。

- `tests/fixtures/CodexBridgeConfig.json`
  供诊断与启动器测试使用的最小配置样例。

- `docs/guides/第二台电脑部署Codex桥接入口.md`
  第二台电脑部署说明，包含桥接专用用户、OpenSSH 限制、镜像目录和官方 `codex` 运行前提。

- `docs/guides/第一台电脑桥接使用Codex.md`
  第一台电脑使用说明，包含桥接命令、最小联调和诊断命令。

### 修改文件

- `.gitignore`
  忽略桥接临时归档、用户本地 SSH 密钥、远端凭据示例复制件和工作区 staging 目录。

- `HANDOVER.md`
  更新项目主线，说明跨公网正式路线已切换为“受限 PTY 桥接”，私有前向代理仅保留为历史调试结论。

- `openai-proxy/DEPLOY_GUIDE.md`
  补充迁移说明，明确 Deno `/v1` 中转与 GOST 前向代理都不是当前正式主线。

## 任务拆分

### Task 1: 共享路径规则与项目 key

**Files:**
- Create: `scripts/common/CodexBridgePaths.psm1`
- Test: `tests/powershell/CodexBridgePaths.Tests.ps1`

- [ ] **Step 1: 先写失败测试，锁定项目 key 和远端路径规则**

```powershell
Import-Module (Join-Path $PSScriptRoot '..\..\scripts\common\CodexBridgePaths.psm1') -Force

Describe "Get-CodexBridgeProjectKey" {
    It "returns a stable lowercase key for the same project path" {
        $first = Get-CodexBridgeProjectKey -ProjectPath "D:\projects\刷视频"
        $second = Get-CodexBridgeProjectKey -ProjectPath "D:\projects\刷视频\."

        $first | Should Match '^[a-f0-9]{16}$'
        $second | Should Be $first
    }
}

Describe "Get-CodexBridgePaths" {
    It "builds workspace and archive paths from the workspace root and project key" {
        $paths = Get-CodexBridgePaths `
            -WorkspaceRoot "D:\bridge-workspaces\first-pc" `
            -ProjectKey "4f0ac12d88b3c1fe" `
            -TempRoot "C:\codex-bridge\tmp"

        $paths.WorkspacePath | Should Be "D:\bridge-workspaces\first-pc\4f0ac12d88b3c1fe"
        $paths.RemoteArchivePath | Should Be "C:\codex-bridge\tmp\4f0ac12d88b3c1fe.zip"
    }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/CodexBridgePaths.Tests.ps1 -Output Detailed`
Expected: FAIL，提示 `Get-CodexBridgeProjectKey` 或 `Get-CodexBridgePaths` 未定义。

- [ ] **Step 3: 实现最小共享模块**

```powershell
function Get-CodexBridgeProjectKey {
    param([string]$ProjectPath)

    $normalized = [IO.Path]::GetFullPath($ProjectPath).TrimEnd('\').ToLowerInvariant()
    $sha256 = [Security.Cryptography.SHA256]::Create()

    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($normalized)
        $hash = $sha256.ComputeHash($bytes)
    }
    finally {
        $sha256.Dispose()
    }

    (($hash | ForEach-Object { $_.ToString('x2') }) -join '').Substring(0, 16)
}

function Get-CodexBridgePaths {
    param(
        [string]$WorkspaceRoot,
        [string]$ProjectKey,
        [string]$TempRoot = "C:\codex-bridge\tmp"
    )

    [pscustomobject]@{
        WorkspacePath     = Join-Path $WorkspaceRoot $ProjectKey
        RemoteArchivePath = Join-Path $TempRoot ($ProjectKey + '.zip')
        LocalArchiveName  = $ProjectKey + '.zip'
    }
}

Export-ModuleMember -Function Get-CodexBridgeProjectKey, Get-CodexBridgePaths
```

- [ ] **Step 4: 重跑测试**

Run: `Invoke-Pester tests/powershell/CodexBridgePaths.Tests.ps1 -Output Detailed`
Expected: PASS

- [ ] **Step 5: 提交这一批改动**

```bash
git add scripts/common/CodexBridgePaths.psm1 tests/powershell/CodexBridgePaths.Tests.ps1
git commit -m "feat: add shared codex bridge path rules"
```

### Task 2: 第二台电脑远端桥接入口

**Files:**
- Create: `scripts/second-pc/CodexBridgeRemote.psm1`
- Create: `scripts/second-pc/start-codex-bridge-session.ps1`
- Create: `deploy/second-pc/openssh/sshd_config.codex-bridge.example`
- Test: `tests/powershell/CodexBridgeRemote.Tests.ps1`

- [ ] **Step 1: 先写失败测试，锁定远端动作和启动命令**

```powershell
Import-Module (Join-Path $PSScriptRoot '..\..\scripts\common\CodexBridgePaths.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '..\..\scripts\second-pc\CodexBridgeRemote.psm1') -Force

Describe "Assert-CodexBridgeRemoteAction" {
    It "rejects unsupported actions" {
        { Assert-CodexBridgeRemoteAction -Action "bad" } | Should Throw
    }
}

Describe "New-CodexBridgeLaunchCommand" {
    It "builds a codex launch command in the target workspace" {
        $command = New-CodexBridgeLaunchCommand `
            -WorkspacePath "D:\bridge-workspaces\first-pc\4f0ac12d88b3c1fe" `
            -CodexExe "codex"

        $command.WorkingDirectory | Should Be "D:\bridge-workspaces\first-pc\4f0ac12d88b3c1fe"
        $command.FilePath | Should Be "codex"
    }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/CodexBridgeRemote.Tests.ps1 -Output Detailed`
Expected: FAIL，提示远端模块函数未定义。

- [ ] **Step 3: 实现远端模块**

```powershell
Import-Module (Join-Path $PSScriptRoot '..\..\common\CodexBridgePaths.psm1') -Force

function Assert-CodexBridgeRemoteAction {
    param([string]$Action)

    if ($Action -notin @('receive', 'launch', 'pack')) {
        throw "Unsupported bridge action: $Action"
    }
}

function New-CodexBridgeLaunchCommand {
    param(
        [string]$WorkspacePath,
        [string]$CodexExe = "codex"
    )

    [pscustomobject]@{
        WorkingDirectory = $WorkspacePath
        FilePath         = $CodexExe
        ArgumentList     = @()
    }
}

function Initialize-CodexBridgeWorkspace {
    param([string]$WorkspacePath)
    New-Item -ItemType Directory -Force -Path $WorkspacePath | Out-Null
}

Export-ModuleMember -Function Assert-CodexBridgeRemoteAction, New-CodexBridgeLaunchCommand, Initialize-CodexBridgeWorkspace
```

- [ ] **Step 4: 写入口脚本骨架，支持 `receive`、`launch`、`pack` 三个动作**

```powershell
param(
    [string]$Action,
    [string]$WorkspaceRoot,
    [string]$ProjectKey,
    [string]$ArchivePath,
    [string]$CodexExe = "codex"
)

Import-Module (Join-Path $PSScriptRoot '..\common\CodexBridgePaths.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'CodexBridgeRemote.psm1') -Force

Assert-CodexBridgeRemoteAction -Action $Action
$paths = Get-CodexBridgePaths -WorkspaceRoot $WorkspaceRoot -ProjectKey $ProjectKey

switch ($Action) {
    'receive' {
        Initialize-CodexBridgeWorkspace -WorkspacePath $paths.WorkspacePath
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $paths.WorkspacePath\*
        Expand-Archive -Path $ArchivePath -DestinationPath $paths.WorkspacePath -Force
    }
    'launch' {
        $command = New-CodexBridgeLaunchCommand -WorkspacePath $paths.WorkspacePath -CodexExe $CodexExe
        Push-Location $command.WorkingDirectory
        try {
            & $command.FilePath @($command.ArgumentList)
        }
        finally {
            Pop-Location
        }
    }
    'pack' {
        if (Test-Path $ArchivePath) { Remove-Item -Force $ArchivePath }
        Compress-Archive -Path (Join-Path $paths.WorkspacePath '*') -DestinationPath $ArchivePath -Force
    }
}
```

- [ ] **Step 5: 补上 OpenSSH 受限入口模板**

```text
Match User codexbridge
    PasswordAuthentication no
    PubkeyAuthentication yes
    PermitTTY yes
    X11Forwarding no
    AllowTcpForwarding no
    PermitTunnel no
    ForceCommand powershell.exe -NoProfile -ExecutionPolicy Bypass -File D:\codex-bridge\scripts\second-pc\start-codex-bridge-session.ps1 -Action launch -WorkspaceRoot D:\bridge-workspaces\first-pc -ProjectKey default
```

- [ ] **Step 6: 重跑测试并做一次脚本级干跑**

Run: `Invoke-Pester tests/powershell/CodexBridgeRemote.Tests.ps1 -Output Detailed`
Expected: PASS

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/second-pc/start-codex-bridge-session.ps1 -Action launch -WorkspaceRoot D:\bridge-workspaces\first-pc -ProjectKey test -CodexExe powershell`
Expected: 报错或启动 `powershell`，但不出现参数解析错误。

- [ ] **Step 7: 提交这一批改动**

```bash
git add scripts/second-pc/CodexBridgeRemote.psm1 scripts/second-pc/start-codex-bridge-session.ps1 deploy/second-pc/openssh/sshd_config.codex-bridge.example tests/powershell/CodexBridgeRemote.Tests.ps1
git commit -m "feat: add second-pc codex bridge session entrypoint"
```

### Task 3: 第一台电脑快照同步模块

**Files:**
- Create: `scripts/first-pc/CodexBridgeSync.psm1`
- Test: `tests/powershell/CodexBridgeSync.Tests.ps1`

- [ ] **Step 1: 先写失败测试，锁定 staging、zip 和 SSH 命令组装**

```powershell
Import-Module (Join-Path $PSScriptRoot '..\..\scripts\common\CodexBridgePaths.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexBridgeSync.psm1') -Force

Describe "New-CodexBridgeStagingPlan" {
    It "creates a stable staging and archive layout" {
        $plan = New-CodexBridgeStagingPlan `
            -ProjectPath "D:\projects\刷视频" `
            -TempRoot "C:\Temp\codex-bridge"

        $plan.ProjectKey | Should Match '^[a-f0-9]{16}$'
        $plan.LocalArchivePath | Should Match '\\codex-bridge\\.+\.zip$'
    }
}

Describe "New-CodexBridgeScpUploadCommand" {
    It "builds the scp command that uploads the local archive" {
        $command = New-CodexBridgeScpUploadCommand `
            -ScpExe "scp.exe" `
            -LocalArchivePath "C:\Temp\bridge\1234.zip" `
            -RemoteUser "codexbridge" `
            -RemoteHost "example.tunnel.dev" `
            -RemoteArchivePath "C:\codex-bridge\tmp\1234.zip"

        $command.FilePath | Should Be "scp.exe"
        $command.ArgumentList[-1] | Should Match "codexbridge@example.tunnel.dev:"
    }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/CodexBridgeSync.Tests.ps1 -Output Detailed`
Expected: FAIL，提示同步模块函数未定义。

- [ ] **Step 3: 实现本地同步模块**

```powershell
Import-Module (Join-Path $PSScriptRoot '..\common\CodexBridgePaths.psm1') -Force

function New-CodexBridgeStagingPlan {
    param(
        [string]$ProjectPath,
        [string]$TempRoot = "$env:TEMP\codex-bridge"
    )

    $projectKey = Get-CodexBridgeProjectKey -ProjectPath $ProjectPath
    $stagingRoot = Join-Path $TempRoot $projectKey

    [pscustomobject]@{
        ProjectKey       = $projectKey
        StagingRoot      = $stagingRoot
        MirrorPath       = Join-Path $stagingRoot 'mirror'
        LocalArchivePath = Join-Path $stagingRoot ($projectKey + '.zip')
    }
}

function New-CodexBridgeScpUploadCommand {
    param(
        [string]$ScpExe = 'scp.exe',
        [string]$LocalArchivePath,
        [string]$RemoteUser,
        [string]$RemoteHost,
        [string]$RemoteArchivePath
    )

    [pscustomobject]@{
        FilePath     = $ScpExe
        ArgumentList = @($LocalArchivePath, "$RemoteUser@$RemoteHost:`"$RemoteArchivePath`"")
    }
}
```

- [ ] **Step 4: 补上 staging 复制与压缩规则**

```powershell
function Update-CodexBridgeStagingMirror {
    param(
        [string]$ProjectPath,
        [string]$MirrorPath
    )

    New-Item -ItemType Directory -Force -Path $MirrorPath | Out-Null

    & robocopy $ProjectPath $MirrorPath /MIR /XD .git .worktrees node_modules .venv dist build | Out-Null
}

function Compress-CodexBridgeMirror {
    param(
        [string]$MirrorPath,
        [string]$LocalArchivePath
    )

    if (Test-Path $LocalArchivePath) { Remove-Item -Force $LocalArchivePath }
    Compress-Archive -Path (Join-Path $MirrorPath '*') -DestinationPath $LocalArchivePath -Force
}
```

- [ ] **Step 5: 重跑测试并做一次本地 zip 验证**

Run: `Invoke-Pester tests/powershell/CodexBridgeSync.Tests.ps1 -Output Detailed`
Expected: PASS

Run: `powershell -NoProfile -ExecutionPolicy Bypass -Command "Import-Module .\scripts\first-pc\CodexBridgeSync.psm1 -Force; $plan = New-CodexBridgeStagingPlan -ProjectPath .; $plan | ConvertTo-Json -Compress"`
Expected: 输出 `ProjectKey`、`StagingRoot` 和 `LocalArchivePath`。

- [ ] **Step 6: 提交这一批改动**

```bash
git add scripts/first-pc/CodexBridgeSync.psm1 tests/powershell/CodexBridgeSync.Tests.ps1
git commit -m "feat: add first-pc codex bridge snapshot sync"
```

### Task 4: 第一台电脑桥接启动器与诊断

**Files:**
- Create: `scripts/first-pc/CodexBridgeLauncher.psm1`
- Create: `scripts/first-pc/start-codex-bridge.ps1`
- Create: `scripts/first-pc/CodexBridgeDiagnostics.psm1`
- Create: `scripts/first-pc/test-codex-bridge.ps1`
- Create: `tests/fixtures/CodexBridgeConfig.json`
- Test: `tests/powershell/CodexBridgeLauncher.Tests.ps1`
- Test: `tests/powershell/CodexBridgeDiagnostics.Tests.ps1`

- [ ] **Step 1: 先写失败测试，锁定启动顺序和退出码传播**

```powershell
Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexBridgeLauncher.psm1') -Force

Describe "Invoke-CodexBridgeSession" {
    It "uploads, launches, downloads and propagates the remote exit code" {
        $trace = [System.Collections.Generic.List[string]]::new()

        Invoke-CodexBridgeSession `
            -BeforeUpload { $trace.Add('upload') } `
            -LaunchRemote { return 7 } `
            -AfterDownload { $trace.Add('download') } `
            -ExitCode ([ref]$exitCode)

        @($trace) | Should Be @('upload', 'download')
        $exitCode | Should Be 7
    }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/CodexBridgeLauncher.Tests.ps1 -Output Detailed`
Expected: FAIL，提示启动器函数未定义。

- [ ] **Step 3: 实现桥接编排模块**

```powershell
Import-Module (Join-Path $PSScriptRoot 'CodexBridgeSync.psm1') -Force

function Invoke-CodexBridgeSession {
    param(
        [scriptblock]$BeforeUpload,
        [scriptblock]$LaunchRemote,
        [scriptblock]$AfterDownload,
        [ref]$ExitCode
    )

    & $BeforeUpload
    $remoteExitCode = & $LaunchRemote
    & $AfterDownload

    if ($ExitCode) {
        $ExitCode.Value = $remoteExitCode
    }
}

Export-ModuleMember -Function Invoke-CodexBridgeSession
```

- [ ] **Step 4: 写统一入口脚本，组装参数并调用 `ssh.exe` / `scp.exe`**

```powershell
param(
    [string]$ProjectPath = (Get-Location).Path,
    [string]$RemoteHost,
    [string]$RemoteUser,
    [string]$RemoteWorkspaceRoot,
    [string]$RemoteCodexExe = "codex"
)

Import-Module (Join-Path $PSScriptRoot 'CodexBridgeLauncher.psm1') -Force

$bridgeExitCode = 0
Invoke-CodexBridgeSession `
    -BeforeUpload { "TODO: upload snapshot" | Out-Null } `
    -LaunchRemote { & ssh.exe -tt "$RemoteUser@$RemoteHost" "powershell -NoProfile -ExecutionPolicy Bypass -File D:\codex-bridge\scripts\second-pc\start-codex-bridge-session.ps1 -Action launch -WorkspaceRoot `"$RemoteWorkspaceRoot`" -ProjectKey default -CodexExe `"$RemoteCodexExe`""; $LASTEXITCODE } `
    -AfterDownload { "TODO: download snapshot" | Out-Null } `
    -ExitCode ([ref]$bridgeExitCode)

exit $bridgeExitCode
```

- [ ] **Step 5: 补上诊断模块和 JSON 入口**

```powershell
function Get-CodexBridgeToolingSummary {
    [pscustomobject]@{
        HasSsh = [bool](Get-Command ssh.exe -ErrorAction SilentlyContinue)
        HasScp = [bool](Get-Command scp.exe -ErrorAction SilentlyContinue)
    }
}

function Test-CodexBridgeTcpReachability {
    param(
        [string]$RemoteHost,
        [int]$RemotePort = 22
    )

    $probe = Test-NetConnection -ComputerName $RemoteHost -Port $RemotePort
    [pscustomobject]@{
        Host             = $RemoteHost
        Port             = $RemotePort
        TcpTestSucceeded = [bool]$probe.TcpTestSucceeded
    }
}
```

```powershell
param(
    [string]$ProjectPath = (Get-Location).Path,
    [string]$RemoteHost,
    [int]$RemotePort = 22
)

Import-Module (Join-Path $PSScriptRoot 'CodexBridgeDiagnostics.psm1') -Force

[pscustomobject]@{
    ProjectPath = $ProjectPath
    Tooling     = Get-CodexBridgeToolingSummary
    Tcp         = if ($RemoteHost) { Test-CodexBridgeTcpReachability -RemoteHost $RemoteHost -RemotePort $RemotePort } else { $null }
} | ConvertTo-Json -Depth 5 -Compress
```

- [ ] **Step 6: 重跑测试并做一次离线验证**

Run: `Invoke-Pester tests/powershell/CodexBridgeLauncher.Tests.ps1 -Output Detailed`
Expected: PASS

Run: `Invoke-Pester tests/powershell/CodexBridgeDiagnostics.Tests.ps1 -Output Detailed`
Expected: PASS

Run: `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/test-codex-bridge.ps1`
Expected: 输出结构化 JSON，至少包含 `Tooling.HasSsh` 和 `Tooling.HasScp` 字段。

- [ ] **Step 7: 提交这一批改动**

```bash
git add scripts/first-pc/CodexBridgeLauncher.psm1 scripts/first-pc/start-codex-bridge.ps1 scripts/first-pc/CodexBridgeDiagnostics.psm1 scripts/first-pc/test-codex-bridge.ps1 tests/fixtures/CodexBridgeConfig.json tests/powershell/CodexBridgeLauncher.Tests.ps1 tests/powershell/CodexBridgeDiagnostics.Tests.ps1
git commit -m "feat: add first-pc codex bridge launcher"
```

### Task 5: 中文文档、迁移说明与验收清单

**Files:**
- Create: `docs/guides/第二台电脑部署Codex桥接入口.md`
- Create: `docs/guides/第一台电脑桥接使用Codex.md`
- Test: `tests/powershell/CodexBridgeDocs.Tests.ps1`
- Modify: `.gitignore`
- Modify: `HANDOVER.md`
- Modify: `openai-proxy/DEPLOY_GUIDE.md`

- [ ] **Step 1: 先写失败测试，约束文档必须引用真实脚本和模板**

```powershell
Describe "codex bridge docs" {
    It "references the first-pc bridge launcher" {
        $content = Get-Content "docs/guides/第一台电脑桥接使用Codex.md" -Raw
        $content | Should Match "scripts/first-pc/start-codex-bridge.ps1"
    }

    It "references the second-pc sshd template" {
        $content = Get-Content "docs/guides/第二台电脑部署Codex桥接入口.md" -Raw
        $content | Should Match "deploy/second-pc/openssh/sshd_config.codex-bridge.example"
    }
}
```

- [ ] **Step 2: 运行测试，确认当前失败**

Run: `Invoke-Pester tests/powershell/CodexBridgeDocs.Tests.ps1 -Output Detailed`
Expected: FAIL，提示文档或模板文件不存在。

- [ ] **Step 3: 编写中文部署文档和迁移说明**

```markdown
## 第二台电脑部署步骤
1. 创建桥接专用 Windows 用户和镜像工作区根目录。
2. 安装并验证官方 `codex`。
3. 应用 `deploy/second-pc/openssh/sshd_config.codex-bridge.example` 中的限制项。
4. 使用内网穿透或隧道服务暴露稳定的 SSH 入口。
5. 用第一台电脑桥接命令完成一次真实联调。
```

```markdown
## 第一台电脑使用步骤
1. 在项目目录下运行 `scripts/first-pc/start-codex-bridge.ps1`。
2. 传入远端主机、用户和镜像根目录。
3. 等待上传快照、附着远端官方 `codex`、退出后自动回收改动。
4. 如失败，运行 `scripts/first-pc/test-codex-bridge.ps1` 导出诊断 JSON。
```

`.gitignore` 至少加入：

```gitignore
bridge-secrets/
*.ppk
*.pem
tmp/codex-bridge/
```

`HANDOVER.md` 增加一节，说明当前正式主线是“远程受限 PTY 桥接”。  
`openai-proxy/DEPLOY_GUIDE.md` 增加迁移提示，明确旧代理方案仅保留为历史材料。

- [ ] **Step 4: 重跑文档测试**

Run: `Invoke-Pester tests/powershell/CodexBridgeDocs.Tests.ps1 -Output Detailed`
Expected: PASS

- [ ] **Step 5: 运行完整本地回归检查**

Run: `Invoke-Pester tests/powershell -Output Detailed`
Expected: PASS，路径模块、远端模块、同步模块、桥接启动器、诊断和文档测试全部通过。

Run: `git diff --check`
Expected: 无尾随空格、无坏掉的 patch 标记。

- [ ] **Step 6: 提交这一批改动**

```bash
git add .gitignore docs/guides/第二台电脑部署Codex桥接入口.md docs/guides/第一台电脑桥接使用Codex.md HANDOVER.md openai-proxy/DEPLOY_GUIDE.md tests/powershell/CodexBridgeDocs.Tests.ps1
git commit -m "docs: add codex remote bridge deployment guides"
```

## 手工验收

- [ ] 在第二台电脑上验证桥接入口脚本：
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/second-pc/start-codex-bridge-session.ps1 -Action launch -WorkspaceRoot D:\bridge-workspaces\first-pc -ProjectKey test -CodexExe codex`
  预期：能进入目标镜像目录并启动官方 `codex`。

- [ ] 在第一台电脑上运行诊断：
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/test-codex-bridge.ps1 -RemoteHost your-tunnel-host -RemotePort 22`
  预期：返回包含 `HasSsh`、`HasScp` 和 TCP 连通性的 JSON。

- [ ] 在第一台电脑上启动一次真实桥接会话：
  `powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/start-codex-bridge.ps1 -ProjectPath D:\projects\刷视频 -RemoteHost your-tunnel-host -RemoteUser codexbridge -RemoteWorkspaceRoot D:\bridge-workspaces\first-pc`
  预期：能进入第二台电脑上的官方 `codex`，至少完成一次真实对话。

- [ ] 退出会话后检查第一台电脑项目目录：
  预期：第二台电脑上由官方 `codex` 产生的改动已被回传。

## 参考资料

- OpenAI Codex 认证说明：https://developers.openai.com/codex/auth
- OpenAI Codex 配置说明：https://developers.openai.com/codex/config-reference
- Windows OpenSSH Server 文档：https://learn.microsoft.com/windows-server/administration/openssh/openssh_install_firstuse
- PowerShell `Compress-Archive` 文档：https://learn.microsoft.com/powershell/module/microsoft.powershell.archive/compress-archive
- `robocopy` 参考：https://learn.microsoft.com/windows-server/administration/windows-commands/robocopy
