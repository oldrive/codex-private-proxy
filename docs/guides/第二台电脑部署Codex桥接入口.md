# 第二台电脑部署 Codex 桥接入口

本文面向第二台 `Windows 11` 电脑。这里不是通用远控入口，而是 `Codex` 专用的受限 SSH 入口，用来承载官方 `codex` 的真实运行环境。

## 部署目标

第二台电脑只负责三件事：

1. 接收第一台电脑同步过来的项目镜像。
2. 在固定的镜像工作区里启动官方 `codex`。
3. 通过受限 SSH PTY 把交互结果返回给第一台电脑。

任何 `内网穿透`、`隧道`、`公网映射` 服务，都只负责把这个稳定的 `SSH` 入口暴露出去，不负责业务逻辑，也不应该变成第二台电脑的通用管理入口。

## 必备前提

### 1. 桥接专用用户

建议在第二台电脑上单独创建一个桥接专用的 `Windows` 用户，例如 `codexbridge`。

这个用户只应拥有：

- 访问桥接安装目录的权限。
- 访问镜像工作区根目录的权限。
- 运行官方 `codex` 所需的最小权限。

不要把它当成日常管理员账号使用，更不要把它开放成任意登录的远程桌面入口。

### 2. 镜像工作区根目录

建议把第二台电脑的镜像工作区固定到一个稳定路径，例如：

```text
D:\bridge-workspaces\first-pc
```

第一台电脑会把项目同步到这个根目录下的子目录里。`v1` 阶段建议保持“一个项目对应一个固定镜像目录”的心智模型，不要在这里再叠加多项目编排。

### 3. 官方 Codex 前置

第二台电脑必须先安装官方 `Codex CLI`，并且能够在命令行直接运行 `codex`。

常见准备项包括：

```powershell
npm install -g @openai/codex
codex --version
```

如果 `codex` 不是默认命令名，也可以在桥接脚本里显式传入可执行文件路径，但 `v1` 默认仍以官方 `codex` 为准。

## 固定部署路径

第一台电脑的桥接脚本会直接调用第二台电脑上的这个固定路径：

```text
D:\codex-bridge\scripts\second-pc\start-codex-bridge-session.ps1
```

这意味着第二台电脑上的桥接脚本必须按这个绝对路径部署，不能随意改名，也不能换成临时目录。

如果你改变了这里的部署路径，第一台电脑的桥接入口就会失效。

## OpenSSH 受限入口

第二台电脑的 SSH 服务必须被限制成 `Codex` 专用入口，而不是普通 shell。

仓库里提供的模板文件是：

```text
deploy/second-pc/openssh/sshd_config.codex-bridge.example
```

这个示例的用途是给你一份可对照的限制模板，里面展示了核心约束，例如：

- `Match User`
- `ForceCommand`
- `PasswordAuthentication no`
- `AllowTcpForwarding no`
- `PermitTTY yes`

它的目标不是给你一个通用的 `sshd_config`，而是确保登录后只能进入桥接启动器，再由启动器进入镜像工作区并拉起官方 `codex`。

## 推荐部署顺序

1. 在第二台电脑上创建桥接专用用户。
2. 安装官方 `Codex CLI`，确认 `codex` 可以运行。
3. 准备镜像工作区根目录，例如 `D:\bridge-workspaces\first-pc`。
4. 把桥接脚本部署到固定路径 `D:\codex-bridge\scripts\second-pc\start-codex-bridge-session.ps1`。
5. 参考 `deploy/second-pc/openssh/sshd_config.codex-bridge.example` 配好受限 `SSH` 入口。
6. 通过内网穿透或隧道服务暴露这个稳定的 `SSH` 端口。

## 这台电脑不是做什么的

第二台电脑不是：

- 通用远程桌面入口。
- 通用 `shell` 服务器。
- 文件共享服务器。
- 任意用户都能登录的管理主机。

它只是 `Codex` 的受限执行端。只要记住这一点，后续的权限、路径和 `SSH` 配置就不会跑偏。
