Import-Module (Join-Path $PSScriptRoot '..\..\scripts\common\CodexBridgePaths.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '..\..\scripts\second-pc\CodexBridgeRemote.psm1') -Force

Describe "Assert-CodexBridgeRemoteAction" {
    It "rejects unsupported actions" {
        { Assert-CodexBridgeRemoteAction -Action "bad" } | Should Throw
    }
}

Describe "New-CodexBridgeLaunchCommand" {
    It "builds a codex launch command in the target workspace" {
        $command = New-CodexBridgeLaunchCommand `
            -WorkspacePath "D:\bridge-workspaces\first-pc\4f0ac12d88b3c1fe" `
            -CodexExe "codex"

        $command.WorkingDirectory | Should Be "D:\bridge-workspaces\first-pc\4f0ac12d88b3c1fe"
        $command.FilePath | Should Be "codex"
    }
}

Describe "start-codex-bridge-session.ps1" {
    It "launches from a standalone PowerShell process without command resolution errors" {
        $scriptPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\scripts\second-pc\start-codex-bridge-session.ps1')).Path
        $workspaceRoot = Join-Path ([IO.Path]::GetTempPath()) 'codex-bridge-remote-test'
        $projectKey = 'standalone-launch'
        $workspacePath = Join-Path $workspaceRoot $projectKey

        New-Item -ItemType Directory -Force -Path $workspacePath | Out-Null

        try {
            $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath `
                -Action launch `
                -WorkspaceRoot $workspaceRoot `
                -ProjectKey $projectKey `
                -CodexExe powershell 2>&1

            $LASTEXITCODE | Should Be 0
            ($output | Out-String) | Should Not Match 'is not recognized as the name of a cmdlet'
        }
        finally {
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $workspaceRoot
        }
    }

    It "packs the workspace even when the archive parent directory does not exist" {
        $scriptPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\scripts\second-pc\start-codex-bridge-session.ps1')).Path
        $workspaceRoot = Join-Path ([IO.Path]::GetTempPath()) 'codex-bridge-pack-workspace'
        $archiveRoot = Join-Path ([IO.Path]::GetTempPath()) 'codex-bridge-pack-archive'
        $projectKey = 'standalone-pack'
        $workspacePath = Join-Path $workspaceRoot $projectKey
        $archivePath = Join-Path $archiveRoot 'nested\standalone-pack.zip'

        New-Item -ItemType Directory -Force -Path $workspacePath | Out-Null
        Set-Content -Path (Join-Path $workspacePath 'payload.txt') -Value 'payload'
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $archiveRoot

        try {
            $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath `
                -Action pack `
                -WorkspaceRoot $workspaceRoot `
                -ProjectKey $projectKey `
                -ArchivePath $archivePath 2>&1

            $LASTEXITCODE | Should Be 0
            Test-Path $archivePath | Should Be $true
            ($output | Out-String) | Should Not Match 'Could not find a part of the path'
        }
        finally {
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $workspaceRoot
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $archiveRoot
        }
    }
}
