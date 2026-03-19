Import-Module (Join-Path $PSScriptRoot '..\common\CodexBridgePaths.psm1') -Force

function Assert-CodexBridgeRemoteAction {
    param([string]$Action)

    if ($Action -notin @('receive', 'launch', 'pack')) {
        throw "Unsupported bridge action: $Action"
    }
}

function New-CodexBridgeLaunchCommand {
    param(
        [string]$WorkspacePath,
        [string]$CodexExe = "codex"
    )

    [pscustomobject]@{
        WorkingDirectory = $WorkspacePath
        FilePath         = $CodexExe
        ArgumentList     = @()
    }
}

function Initialize-CodexBridgeWorkspace {
    param([string]$WorkspacePath)

    New-Item -ItemType Directory -Force -Path $WorkspacePath | Out-Null
}

Export-ModuleMember -Function Assert-CodexBridgeRemoteAction, New-CodexBridgeLaunchCommand, Initialize-CodexBridgeWorkspace
