Import-Module (Join-Path $PSScriptRoot '..\..\scripts\common\CodexBridgePaths.psm1') -Force
Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexBridgeSync.psm1') -Force

Describe "New-CodexBridgeStagingPlan" {
    It "returns a stable project key and derived staging paths" {
        $first = New-CodexBridgeStagingPlan -ProjectPath "D:\bridge-root\project" -TempRoot "C:\codex-bridge\tmp"
        $second = New-CodexBridgeStagingPlan -ProjectPath "D:\bridge-root\project\." -TempRoot "C:\codex-bridge\tmp"

        $first.ProjectKey | Should Match '^[a-f0-9]{16}$'
        $second.ProjectKey | Should Be $first.ProjectKey
        $first.StagingRoot | Should Be (Join-Path "C:\codex-bridge\tmp" $first.ProjectKey)
        $first.MirrorPath | Should Be (Join-Path $first.StagingRoot "mirror")
        $first.LocalArchivePath | Should Be (Join-Path $first.StagingRoot ($first.ProjectKey + ".zip"))
    }
}

Describe "New-CodexBridgeScpUploadCommand" {
    It "builds an scp command with a quoted remote target" {
        $command = New-CodexBridgeScpUploadCommand `
            -ScpExe "scp.exe" `
            -LocalArchivePath "C:\temp\project.zip" `
            -RemoteUser "alice" `
            -RemoteHost "example.com" `
            -RemoteArchivePath "D:\codex-bridge\tmp\project.zip"

        $command.FilePath | Should Be "scp.exe"
        $command.ArgumentList.Count | Should Be 2
        $command.ArgumentList[0] | Should Be "C:\temp\project.zip"
        $command.ArgumentList[1] | Should Be 'alice@example.com:"D:\codex-bridge\tmp\project.zip"'
    }
}

Describe "Compress-CodexBridgeMirror" {
    It "creates a zip archive from mirror contents" {
        $tempRoot = Join-Path ([IO.Path]::GetTempPath()) "codex-bridge-sync-test"
        $mirrorPath = Join-Path $tempRoot "mirror"
        $archivePath = Join-Path $tempRoot "mirror.zip"

        New-Item -ItemType Directory -Force -Path $mirrorPath | Out-Null
        Set-Content -Path (Join-Path $mirrorPath "payload.txt") -Value "payload"
        Remove-Item -Force -ErrorAction SilentlyContinue $archivePath

        try {
            Compress-CodexBridgeMirror -MirrorPath $mirrorPath -LocalArchivePath $archivePath

            Test-Path $archivePath | Should Be $true
        }
        finally {
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $tempRoot
        }
    }
}
