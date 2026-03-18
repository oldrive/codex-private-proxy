Import-Module (Join-Path $PSScriptRoot '..\common\CodexBridgePaths.psm1') -Force

function New-CodexBridgeStagingPlan {
    param(
        [ValidateNotNullOrEmpty()]
        [string]$ProjectPath,

        [ValidateNotNullOrEmpty()]
        [string]$TempRoot = "$env:TEMP\codex-bridge"
    )

    $projectKey = Get-CodexBridgeProjectKey -ProjectPath $ProjectPath
    $stagingRoot = Join-Path $TempRoot $projectKey

    [pscustomobject]@{
        ProjectKey      = $projectKey
        StagingRoot     = $stagingRoot
        MirrorPath      = Join-Path $stagingRoot 'mirror'
        LocalArchivePath = Join-Path $stagingRoot ($projectKey + '.zip')
    }
}

function New-CodexBridgeScpUploadCommand {
    param(
        [ValidateNotNullOrEmpty()]
        [string]$ScpExe = 'scp.exe',

        [ValidateNotNullOrEmpty()]
        [string]$LocalArchivePath,

        [ValidateNotNullOrEmpty()]
        [string]$RemoteUser,

        [ValidateNotNullOrEmpty()]
        [string]$RemoteHost,

        [ValidateNotNullOrEmpty()]
        [string]$RemoteArchivePath
    )

    $remoteTarget = '{0}@{1}:"{2}"' -f $RemoteUser, $RemoteHost, $RemoteArchivePath

    [pscustomobject]@{
        FilePath     = $ScpExe
        ArgumentList = @($LocalArchivePath, $remoteTarget)
    }
}

function Update-CodexBridgeStagingMirror {
    param(
        [ValidateNotNullOrEmpty()]
        [string]$ProjectPath,

        [ValidateNotNullOrEmpty()]
        [string]$MirrorPath
    )

    New-Item -ItemType Directory -Force -Path $MirrorPath | Out-Null

    & robocopy.exe $ProjectPath $MirrorPath /MIR /XJ /XD '.git' '.worktrees' 'node_modules' '.venv' 'dist' 'build' | Out-Null
    $exitCode = $LASTEXITCODE

    if ($exitCode -ge 8) {
        throw "robocopy.exe failed with exit code $exitCode"
    }
}

function Compress-CodexBridgeMirror {
    param(
        [ValidateNotNullOrEmpty()]
        [string]$MirrorPath,

        [ValidateNotNullOrEmpty()]
        [string]$LocalArchivePath
    )

    if (Test-Path $LocalArchivePath) {
        Remove-Item -Force $LocalArchivePath
    }

    $archiveParent = Split-Path -Parent $LocalArchivePath
    if ($archiveParent) {
        New-Item -ItemType Directory -Force -Path $archiveParent | Out-Null
    }

    Compress-Archive -Path (Join-Path $MirrorPath '*') -DestinationPath $LocalArchivePath
}

Export-ModuleMember -Function New-CodexBridgeStagingPlan, New-CodexBridgeScpUploadCommand, Update-CodexBridgeStagingMirror, Compress-CodexBridgeMirror
