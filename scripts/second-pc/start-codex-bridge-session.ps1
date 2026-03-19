param(
    [string]$Action,
    [string]$WorkspaceRoot,
    [string]$ProjectKey,
    [string]$ArchivePath,
    [string]$CodexExe = "codex"
)

Import-Module (Join-Path $PSScriptRoot '..\common\CodexBridgePaths.psm1') -Force
Import-Module (Join-Path $PSScriptRoot 'CodexBridgeRemote.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '..\common\CodexBridgePaths.psm1') -Force

Assert-CodexBridgeRemoteAction -Action $Action
$paths = Get-CodexBridgePaths -WorkspaceRoot $WorkspaceRoot -ProjectKey $ProjectKey

switch ($Action) {
    'receive' {
        Initialize-CodexBridgeWorkspace -WorkspacePath $paths.WorkspacePath
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $paths.WorkspacePath\*
        Expand-Archive -Path $ArchivePath -DestinationPath $paths.WorkspacePath -Force
    }
    'launch' {
        $command = New-CodexBridgeLaunchCommand -WorkspacePath $paths.WorkspacePath -CodexExe $CodexExe
        Push-Location $command.WorkingDirectory
        try {
            & $command.FilePath @($command.ArgumentList)
        }
        finally {
            Pop-Location
        }
    }
    'pack' {
        if (Test-Path $ArchivePath) {
            Remove-Item -Force $ArchivePath
        }

        $archiveParent = Split-Path $ArchivePath -Parent
        if ($archiveParent) {
            New-Item -ItemType Directory -Force -Path $archiveParent | Out-Null
        }

        Compress-Archive -Path (Join-Path $paths.WorkspacePath '*') -DestinationPath $ArchivePath -Force
    }
}
