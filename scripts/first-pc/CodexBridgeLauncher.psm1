Import-Module (Join-Path $PSScriptRoot 'CodexBridgeSync.psm1') -Force

function Invoke-CodexBridgeSession {
    param(
        [scriptblock]$BeforeUpload,
        [Parameter(Mandatory = $true)]
        [scriptblock]$LaunchRemote,
        [scriptblock]$AfterDownload,
        [ref]$ExitCode
    )

    if ($BeforeUpload) {
        & $BeforeUpload
    }

    $remoteExitCode = & $LaunchRemote
    if ($null -eq $remoteExitCode) {
        $remoteExitCode = 0
    }

    if ($AfterDownload) {
        & $AfterDownload
    }

    if ($ExitCode) {
        $ExitCode.Value = [int]$remoteExitCode
    }

    [int]$remoteExitCode
}

Export-ModuleMember -Function Invoke-CodexBridgeSession
