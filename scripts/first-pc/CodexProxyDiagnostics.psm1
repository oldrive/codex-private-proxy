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

    if (-not (Test-Path $AuthJsonPath)) {
        return [pscustomobject]@{
            Status         = "MissingFile"
            AuthMode       = $null
            HasAccessToken = $false
            HasIdToken     = $false
            Error          = "Auth file not found: $AuthJsonPath"
        }
    }

    try {
        $json = Get-Content -Path $AuthJsonPath -Raw | ConvertFrom-Json
    }
    catch {
        return [pscustomobject]@{
            Status         = "InvalidJson"
            AuthMode       = $null
            HasAccessToken = $false
            HasIdToken     = $false
            Error          = $_.Exception.Message
        }
    }

    $hasAccessToken = [bool]$json.tokens.access_token
    $hasIdToken = [bool]$json.tokens.id_token
    $status = if ($hasAccessToken -or $hasIdToken) { "Ready" } else { "NoTokens" }

    [pscustomobject]@{
        Status         = $status
        AuthMode       = $json.auth_mode
        HasAccessToken = $hasAccessToken
        HasIdToken     = $hasIdToken
        Error          = $null
    }
}

function Test-ProxyTcpReachability {
    param(
        [string]$ProxyUri
    )

    $uri = $null
    $isValidUri = [Uri]::TryCreate($ProxyUri, [System.UriKind]::Absolute, [ref]$uri)

    if (-not $isValidUri -or $uri.Port -le 0) {
        return [pscustomobject]@{
            IsValidUri       = $false
            Host             = $null
            Port             = $null
            TcpTestSucceeded = $false
            RemoteAddress    = $null
            Error            = "Invalid proxy uri: $ProxyUri"
        }
    }

    try {
        $probe = & {
            Test-NetConnection -ComputerName $uri.Host -Port $uri.Port
        } 2>$null 3>$null

        [pscustomobject]@{
            IsValidUri       = $true
            Host             = $uri.Host
            Port             = $uri.Port
            TcpTestSucceeded = [bool]$probe.TcpTestSucceeded
            RemoteAddress    = $probe.RemoteAddress
            Error            = $null
        }
    }
    catch {
        [pscustomobject]@{
            IsValidUri       = $true
            Host             = $uri.Host
            Port             = $uri.Port
            TcpTestSucceeded = $false
            RemoteAddress    = $null
            Error            = $_.Exception.Message
        }
    }
}

Export-ModuleMember -Function Get-CodexPaths, Get-CodexAuthSummary, Test-ProxyTcpReachability
