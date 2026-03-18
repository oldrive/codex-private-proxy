Describe "deployment docs" {
    It "references the first-pc launcher script" {
        $content = [System.IO.File]::ReadAllText((Resolve-Path 'docs/guides/第一台电脑接入官方Codex.md'))
        $content | Should Match 'scripts/first-pc/start-codex-with-proxy.ps1'
    }

    It "uses one shared users file path across the second-pc docs and template" {
        $sharedPath = 'C:/codex-proxy/auth/users.txt'
        $escapedPath = [regex]::Escape($sharedPath)
        $guide = [System.IO.File]::ReadAllText((Resolve-Path 'docs/guides/第二台电脑部署私有代理.md'))
        $template = [System.IO.File]::ReadAllText((Resolve-Path 'deploy/second-pc/gost/gost.yaml'))
        $example = [System.IO.File]::ReadAllText((Resolve-Path 'deploy/second-pc/gost/users.txt.example'))

        $guide | Should Match $escapedPath
        $template | Should Match $escapedPath
        $example | Should Match $escapedPath
    }

    It "uses one gost binary example path in the second-pc guide" {
        $content = [System.IO.File]::ReadAllText((Resolve-Path 'docs/guides/第二台电脑部署私有代理.md'))

        $content | Should Match 'C:\\tools\\gost.exe'
        $content | Should Not Match 'tools/gost/'
    }

    It "treats the Deno deploy guide as historical" {
        $content = [System.IO.File]::ReadAllText((Resolve-Path 'openai-proxy/DEPLOY_GUIDE.md'))

        $content | Should Match '历史'
        $content | Should Match '不再推荐'
        $content | Should Match '历史实现'
    }
}
