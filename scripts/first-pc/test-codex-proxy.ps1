param(
    [string]$ProxyUri,
    [string]$CodexHome = "$env:USERPROFILE\.codex"
)

Import-Module (Join-Path $PSScriptRoot 'CodexProxyDiagnostics.psm1') -Force

$paths = Get-CodexPaths -CodexHome $CodexHome
$auth = if (Test-Path $paths.AuthJson) { Get-CodexAuthSummary -AuthJsonPath $paths.AuthJson } else { $null }
$tcp = if ($ProxyUri) { Test-ProxyTcpReachability -ProxyUri $ProxyUri } else { $null }

[pscustomobject]@{
    Paths = $paths
    Auth  = $auth
    Tcp   = $tcp
} | ConvertTo-Json -Depth 5 -Compress
