[CmdletBinding(PositionalBinding = $false)]
param(
    [Parameter(Mandatory = $true)]
    [string]$ProxyUri,
    [string]$CodexExe = "codex",
    [switch]$DryRun,
    [Parameter(ValueFromRemainingArguments = $true)]
    [string[]]$CodexArgs
)

Import-Module (Join-Path $PSScriptRoot 'CodexProxyLauncher.psm1') -Force

$envMap = New-CodexProxyEnvironment -ProxyUri $ProxyUri

if ($DryRun) {
    $envMap
    return
}

$backup = @{}
foreach ($key in $envMap.Keys) {
    $backup[$key] = [Environment]::GetEnvironmentVariable($key, "Process")
    [Environment]::SetEnvironmentVariable($key, $envMap[$key], "Process")
}

try {
    & $CodexExe @CodexArgs
}
finally {
    foreach ($key in $envMap.Keys) {
        [Environment]::SetEnvironmentVariable($key, $backup[$key], "Process")
    }
}
