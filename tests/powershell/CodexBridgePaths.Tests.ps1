Import-Module (Join-Path $PSScriptRoot '..\..\scripts\common\CodexBridgePaths.psm1') -Force

Describe "Get-CodexBridgeProjectKey" {
    It "returns a stable lowercase key for the same project path" {
        $first = Get-CodexBridgeProjectKey -ProjectPath "D:\projects\刷视频"
        $second = Get-CodexBridgeProjectKey -ProjectPath "D:\projects\刷视频\."

        $first | Should Match '^[a-f0-9]{16}$'
        $second | Should Be $first
    }
}

Describe "Get-CodexBridgePaths" {
    It "builds workspace and archive paths from the workspace root and project key" {
        $paths = Get-CodexBridgePaths `
            -WorkspaceRoot "D:\bridge-workspaces\first-pc" `
            -ProjectKey "4f0ac12d88b3c1fe" `
            -TempRoot "C:\codex-bridge\tmp"

        $paths.WorkspacePath | Should Be "D:\bridge-workspaces\first-pc\4f0ac12d88b3c1fe"
        $paths.RemoteArchivePath | Should Be "C:\codex-bridge\tmp\4f0ac12d88b3c1fe.zip"
    }
}
