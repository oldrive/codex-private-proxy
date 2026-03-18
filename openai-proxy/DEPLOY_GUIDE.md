# 迁移说明：旧 Deno 中转方案

> 这是一份历史文档。当前项目不再推荐把 `openai-proxy/DEPLOY_GUIDE.md` 里的 Deno Deploy `/v1` 中转站作为正式方案。

旧方案的价值主要有两个：

1. 作为早期探索记录，帮助理解“为什么需要私有代理接入”。
2. 作为排查历史遗留问题的参考，不作为现在的新部署路径。

## 现在的正式路径

- 第二台电脑部署 GOST 私有代理，模板文件位于 [`deploy/second-pc/gost/gost.yaml`](../deploy/second-pc/gost/gost.yaml)。
- 第一台电脑通过 [`scripts/first-pc/start-codex-with-proxy.ps1`](../scripts/first-pc/start-codex-with-proxy.ps1) 注入进程级代理。
- 出问题时，用 [`scripts/first-pc/test-codex-proxy.ps1`](../scripts/first-pc/test-codex-proxy.ps1) 收集诊断结果。

## 迁移提示

如果你还在沿用 Deno Deploy 中转站，请把它视为“可保留的历史实现”，不要把它当作默认推荐方案。新的部署、验收和排障都应该围绕第二台电脑的私有代理流程展开。
