Describe "Codex bridge guide docs" {
    $repoRoot = Split-Path (Split-Path $PSScriptRoot -Parent) -Parent

    It "first pc guide references the bridge launcher and diagnostics scripts" {
        $docsRoot = [System.IO.Path]::Combine($repoRoot, 'docs', 'guides')
        $docs = Get-ChildItem -Path $docsRoot -Filter *.md

        $firstMatches = @($docs | Where-Object {
            (Get-Content -Raw -Encoding UTF8 $_.FullName) -match [regex]::Escape('scripts/first-pc/start-codex-bridge.ps1')
        })

        $firstMatches.Count | Should Be 1

        $firstDoc = Get-Content -Raw -Encoding UTF8 $firstMatches[0].FullName
        $firstDoc | Should Match ([regex]::Escape('scripts/first-pc/start-codex-bridge.ps1'))
        $firstDoc | Should Match ([regex]::Escape('scripts/first-pc/test-codex-bridge.ps1'))
    }

    It "second pc guide references the restricted openssh example and fixed session path" {
        $docsRoot = [System.IO.Path]::Combine($repoRoot, 'docs', 'guides')
        $docs = Get-ChildItem -Path $docsRoot -Filter *.md

        $secondMatches = @($docs | Where-Object {
            (Get-Content -Raw -Encoding UTF8 $_.FullName) -match [regex]::Escape('deploy/second-pc/openssh/sshd_config.codex-bridge.example')
        })

        $secondMatches.Count | Should Be 1

        $secondDoc = Get-Content -Raw -Encoding UTF8 $secondMatches[0].FullName
        $secondDoc | Should Match ([regex]::Escape('deploy/second-pc/openssh/sshd_config.codex-bridge.example'))
        $secondDoc | Should Match ([regex]::Escape('D:\codex-bridge\scripts\second-pc\start-codex-bridge-session.ps1'))
    }

    It "handover keeps the bridge mainline and historical proxy定位" {
        $handover = Get-Content -Raw -Encoding UTF8 ([System.IO.Path]::Combine($repoRoot, 'HANDOVER.md'))

        $handover | Should Match ([regex]::Escape('当前正式主线'))
        $handover | Should Match ([regex]::Escape('跨公网受限 SSH PTY 桥接 + 项目镜像/快照同步'))
        $handover | Should Match ([regex]::Escape('以下内容仅保留为历史调试 / 迁移对照，不是当前正式主线'))
        $handover | Should Match ([regex]::Escape('历史调试与迁移对照'))
    }

    It "openai proxy deploy guide stays marked as migration material" {
        $deployGuide = Get-Content -Raw -Encoding UTF8 ([System.IO.Path]::Combine($repoRoot, 'openai-proxy', 'DEPLOY_GUIDE.md'))

        $deployGuide | Should Match ([regex]::Escape('迁移说明'))
        $deployGuide | Should Match ([regex]::Escape('以下步骤仅供历史对照，不是当前正式主线'))
        $deployGuide | Should Match ([regex]::Escape('旧的 Deno `/v1` 代理路线'))
        $deployGuide | Should Match ([regex]::Escape('当前正式主线已经切换为“跨公网受限 SSH PTY 桥接 + 项目镜像/快照同步”'))
    }
}
