if (Test-Path (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexProxyDiagnostics.psm1')) {
    Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexProxyDiagnostics.psm1') -Force
}

Describe "Get-CodexPaths" {
    It "returns the expected auth and config file paths" {
        $paths = Get-CodexPaths -CodexHome "C:\Users\me\.codex"

        $paths.AuthJson | Should Be "C:\Users\me\.codex\auth.json"
        $paths.ConfigToml | Should Be "C:\Users\me\.codex\config.toml"
    }
}

Describe "Get-CodexAuthSummary" {
    It "reads auth_mode and token fields from auth.json" {
        $summary = Get-CodexAuthSummary -AuthJsonPath (Join-Path $PSScriptRoot '..\fixtures\auth.json')

        $summary.AuthMode | Should Be "chatgpt"
        $summary.HasAccessToken | Should Be $true
        $summary.HasIdToken | Should Be $true
    }
}
