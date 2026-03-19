param(
    [string]$ProjectPath = (Get-Location).Path,
    [string]$RemoteHost,
    [int]$RemotePort = 22
)

Import-Module (Join-Path $PSScriptRoot 'CodexBridgeDiagnostics.psm1') -Force

[pscustomobject]@{
    ProjectPath = $ProjectPath
    Tooling     = Get-CodexBridgeToolingSummary
    Tcp         = if (-not [string]::IsNullOrWhiteSpace($RemoteHost)) {
        Test-CodexBridgeTcpReachability -RemoteHost $RemoteHost -RemotePort $RemotePort
    }
    else {
        $null
    }
} | ConvertTo-Json -Depth 5 -Compress
