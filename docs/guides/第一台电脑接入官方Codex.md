# 第一台电脑接入官方 Codex

这份文档描述的是“第一台电脑保留官方 Codex CLI，第二台电脑提供私有代理”的正式接入方式。它配合 [`scripts/first-pc/start-codex-with-proxy.ps1`](../../scripts/first-pc/start-codex-with-proxy.ps1) 使用，目标是在进程级注入代理环境变量，不修改系统级代理。

## 接入步骤

1. 先确认第二台电脑上的私有代理已可用，并记下代理地址。
2. 在第一台电脑运行 [`scripts/first-pc/start-codex-with-proxy.ps1`](../../scripts/first-pc/start-codex-with-proxy.ps1) 注入进程级代理。
3. 先执行 `codex login`，再执行一次最小真实对话，确认账号、模型和代理都可用。
4. 如果失败，运行 [`scripts/first-pc/test-codex-proxy.ps1`](../../scripts/first-pc/test-codex-proxy.ps1) 导出诊断信息，再检查本机 `auth.json` 和 `config.toml`。

## 推荐命令

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/start-codex-with-proxy.ps1 -ProxyUri https://codex:secret@your-domain:443 -- login
```

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts/first-pc/start-codex-with-proxy.ps1 -ProxyUri https://codex:secret@your-domain:443 -- "hello"
```

## 验收标准

- `codex login` 能正常完成。
- `codex "hello"` 至少能完成一次真实对话并返回结果。
- 退出后系统级代理没有被永久修改。
- 排障时可以通过 [`scripts/first-pc/test-codex-proxy.ps1`](../../scripts/first-pc/test-codex-proxy.ps1) 看到结构化 JSON 诊断结果。
