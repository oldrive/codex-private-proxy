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
