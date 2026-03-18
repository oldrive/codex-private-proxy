Describe "Codex bridge guide docs" {
    It "first pc guide references the bridge launcher and diagnostics scripts" {
        $docsRoot = Join-Path $PSScriptRoot '..\..\docs\guides'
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
        $docsRoot = Join-Path $PSScriptRoot '..\..\docs\guides'
        $docs = Get-ChildItem -Path $docsRoot -Filter *.md

        $secondMatches = @($docs | Where-Object {
            (Get-Content -Raw -Encoding UTF8 $_.FullName) -match [regex]::Escape('deploy/second-pc/openssh/sshd_config.codex-bridge.example')
        })

        $secondMatches.Count | Should Be 1

        $secondDoc = Get-Content -Raw -Encoding UTF8 $secondMatches[0].FullName
        $secondDoc | Should Match ([regex]::Escape('deploy/second-pc/openssh/sshd_config.codex-bridge.example'))
        $secondDoc | Should Match ([regex]::Escape('D:\codex-bridge\scripts\second-pc\start-codex-bridge-session.ps1'))
    }
}
