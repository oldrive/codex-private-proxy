param(
    [string]$ProjectPath = (Get-Location).Path,
    [string]$RemoteHost,
    [string]$RemoteUser,
    [string]$RemoteWorkspaceRoot,
    [string]$RemoteCodexExe = 'codex'
)

Import-Module (Join-Path $PSScriptRoot 'CodexBridgeLauncher.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'CodexBridgeSync.psm1') -Force

if ([string]::IsNullOrWhiteSpace($RemoteHost)) {
    throw 'RemoteHost is required.'
}

if ([string]::IsNullOrWhiteSpace($RemoteWorkspaceRoot)) {
    throw 'RemoteWorkspaceRoot is required.'
}

$stagingPlan = New-CodexBridgeStagingPlan -ProjectPath $ProjectPath
$projectKey = $stagingPlan.ProjectKey
$bridgeExitCode = 0
$remoteScriptPath = 'D:\codex-bridge\scripts\second-pc\start-codex-bridge-session.ps1'
$sshTarget = if ([string]::IsNullOrWhiteSpace($RemoteUser)) { $RemoteHost } else { '{0}@{1}' -f $RemoteUser, $RemoteHost }
$remoteCommand = 'powershell -NoProfile -ExecutionPolicy Bypass -File "{0}" -Action launch -WorkspaceRoot "{1}" -ProjectKey {2} -CodexExe "{3}"' -f `
    $remoteScriptPath.Replace('"', '\"'), `
    $RemoteWorkspaceRoot.Replace('"', '\"'), `
    $projectKey, `
    $RemoteCodexExe.Replace('"', '\"')

Invoke-CodexBridgeSession `
    -BeforeUpload { } `
    -LaunchRemote {
        $sshOutput = & ssh.exe -tt $sshTarget $remoteCommand 2>&1
        if ($sshOutput) {
            $sshOutput | Out-Host
        }
        $LASTEXITCODE
    } `
    -AfterDownload { } `
    -ExitCode ([ref]$bridgeExitCode) | Out-Null

exit $bridgeExitCode
