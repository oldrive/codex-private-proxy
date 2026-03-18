# 第一台电脑桥接使用 Codex

本文面向第一台 `Windows 11` 电脑。第一台电脑负责发起桥接、同步项目、连接第二台电脑的受限 `SSH PTY`，并在自己的终端里获得接近原生的 `Codex` 交互体验。

## 你要先知道的边界

这是 `v1`，不是完整的远程开发平台。

当前边界是：

- 只面向单项目。
- 只支持单会话。
- 真实的上传 / 下载自动化还没有完全接入。
- 目标是先把“项目镜像 + 受限远端 `codex` 会话”跑通。

如果你期待的是多项目编排、并发会话、断线续会、全自动文件队列，这些都不在当前 `v1` 范围内。

## 第二台电脑的前提路径

第一台电脑默认会把第二台电脑上的桥接入口当成这个固定路径：

```text
D:\codex-bridge\scripts\second-pc\start-codex-bridge-session.ps1
```

所以你在第二台电脑上部署时，必须保证这个绝对路径真实存在并可执行。

## 如何启动桥接

桥接入口脚本是：

```powershell
scripts/first-pc/start-codex-bridge.ps1
```

推荐在项目根目录下运行，例如：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/start-codex-bridge.ps1 `
  -ProjectPath "D:\projects\刷视频" `
  -RemoteHost "bridge.example.com" `
  -RemoteUser "codexbridge" `
  -RemoteWorkspaceRoot "D:\bridge-workspaces\first-pc"
```

常用参数含义：

- `-ProjectPath`：第一台电脑上的本地项目目录。
- `-RemoteHost`：第二台电脑对外暴露的 `SSH` 主机名或地址。
- `-RemoteUser`：桥接专用用户。
- `-RemoteWorkspaceRoot`：第二台电脑上的镜像工作区根目录。
- `-RemoteCodexExe`：可选，默认是 `codex`。

脚本会先整理本地项目，再连接第二台电脑的受限入口，最后把你拉进远端 `codex` 会话。

## 如何做联调诊断

诊断脚本是：

```powershell
scripts/first-pc/test-codex-bridge.ps1
```

运行示例：

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/test-codex-bridge.ps1 `
  -ProjectPath "D:\projects\刷视频" `
  -RemoteHost "bridge.example.com" `
  -RemotePort 22
```

它会输出结构化的 JSON，方便你快速看清楚当前问题是在本地路径、工具可用性，还是 `SSH` 连通性。

## 已知限制

### 1. 单项目、单会话

`v1` 只保证单项目、单会话流程。不要把它理解成多项目工作台，也不要指望一次启动多个独立桥接会话。

### 2. 真实上传 / 下载还没有完全接入

当前桥接入口已经把流程串起来了，但真正成熟的后台上传 / 下载调度、队列化传输和复杂冲突处理还不是 `v1` 的重点。

如果你遇到“还需要手工补同步”的感觉，这属于当前阶段的预期边界，不是你操作错了。

### 3. `Compress-Archive` 的 PowerShell 5.1 限制

`Windows PowerShell 5.1` 下的 `Compress-Archive` 有两个必须记住的限制：

- 会忽略隐藏文件和隐藏文件夹。
- 单个归档存在 `2GB` 限制。

这意味着依赖隐藏文件，或者经常产生超大归档的项目，不适合直接按当前 `v1` 方式硬上。

## 建议的使用顺序

1. 先确认第二台电脑已经按固定路径部署了桥接入口。
2. 在第一台电脑上运行 `scripts/first-pc/test-codex-bridge.ps1` 做基本联调。
3. 再运行 `scripts/first-pc/start-codex-bridge.ps1` 发起正式桥接。
4. 进入远端 `Codex` 会话后，只把它当成第二台电脑上的官方 `codex` 终端来用。

## 这套入口的定位

第一台电脑拿到的是一个“Codex 专用会话入口”，不是第二台电脑的通用远控权限。

如果你后面要扩展功能，应该先确认这条边界没有被破坏，再考虑多项目、断线恢复或更复杂的同步能力。
