# 项目交接

## 项目总览

本仓库当前的正式方案是“第一台电脑保留官方 Codex CLI，第二台电脑提供私有代理”。核心入口已经收敛为：

- [`scripts/second-pc/start-gost.ps1`](scripts/second-pc/start-gost.ps1) 负责启动第二台电脑上的 GOST 私有代理。
- [`scripts/first-pc/start-codex-with-proxy.ps1`](scripts/first-pc/start-codex-with-proxy.ps1) 负责在第一台电脑上注入进程级代理并启动官方 Codex。
- [`scripts/first-pc/test-codex-proxy.ps1`](scripts/first-pc/test-codex-proxy.ps1) 负责导出诊断信息，便于排障。

旧的 Deno 中转站文档仍保留在 `openai-proxy/DEPLOY_GUIDE.md`，但它已经是历史路径，不是当前推荐方案。

## 关键风险

- 私有代理依赖证书、认证文件和代理地址，任何一项配置错误都会导致第一台电脑无法接入。
- `auth.json` 属于敏感信息，不能提交到仓库，也不应在共享环境中长期留存。
- 目前的排障依赖本地脚本输出，部署前最好先做一次 `-WhatIf` 或干跑确认。

## 正式运行方式

1. 在第二台电脑上执行 `scripts/second-pc/start-gost.ps1`，确认代理模板和证书都已准备好。
2. 在第一台电脑上执行 `scripts/first-pc/start-codex-with-proxy.ps1`，输入代理地址并启动 Codex。
3. 如果失败，执行 `scripts/first-pc/test-codex-proxy.ps1` 收集 JSON 诊断结果，再回查代理、证书和本机 Codex 配置。

## 验收结论

本项目交付的目标是让第一台电脑继续使用官方 Codex 流程，同时把需要外网连接的部分稳定地转移到第二台电脑的私有代理上。文档、忽略规则和验收清单都已经围绕这一正式路径更新。
