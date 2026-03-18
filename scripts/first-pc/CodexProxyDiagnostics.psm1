function Get-CodexPaths {
    param(
        [string]$CodexHome = "$env:USERPROFILE\.codex"
    )

    [pscustomobject]@{
        CodexHome  = $CodexHome
        AuthJson   = Join-Path $CodexHome "auth.json"
        ConfigToml = Join-Path $CodexHome "config.toml"
        TuiLog     = Join-Path $CodexHome "log\codex-tui.log"
    }
}

function Get-CodexAuthSummary {
    param(
        [string]$AuthJsonPath
    )

    $json = Get-Content -Path $AuthJsonPath -Raw | ConvertFrom-Json

    [pscustomobject]@{
        AuthMode       = $json.auth_mode
        HasAccessToken = [bool]$json.tokens.access_token
        HasIdToken     = [bool]$json.tokens.id_token
    }
}

function Test-ProxyTcpReachability {
    param(
        [string]$ProxyUri
    )

    $uri = [Uri]$ProxyUri
    Test-NetConnection -ComputerName $uri.Host -Port $uri.Port
}

Export-ModuleMember -Function Get-CodexPaths, Get-CodexAuthSummary, Test-ProxyTcpReachability
