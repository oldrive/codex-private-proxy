Import-Module (Join-Path $PSScriptRoot '..\..\scripts\common\CodexBridgePaths.psm1') -Force

Describe "Get-CodexBridgeProjectKey" {
    It "returns a stable lowercase key for the same project path" {
        $first = Get-CodexBridgeProjectKey -ProjectPath "D:\projects\刷视频"
        $second = Get-CodexBridgeProjectKey -ProjectPath "D:\projects\刷视频\."
        $other = Get-CodexBridgeProjectKey -ProjectPath "D:\projects\other-project"

        $first | Should Match '^[a-f0-9]{16}$'
        $first | Should Be "979dffe820072ca8"
        $second | Should Be $first
        $other | Should Be "3e30a2abfee641af"
        $other | Should Not Be $first
    }

    It "preserves the trailing slash for a filesystem root when deriving the key" {
        $root = Get-CodexBridgeProjectKey -ProjectPath "C:\"

        $root | Should Be "3dc8472eaebe1a9d"
    }

    It "rejects an empty or null project path at the parameter boundary" {
        { Get-CodexBridgeProjectKey -ProjectPath "" } | Should Throw
        try {
            Get-CodexBridgeProjectKey -ProjectPath ""
            throw "Expected empty ProjectPath to throw"
        }
        catch {
            $_.Exception.Message | Should Match "ProjectPath"
        }

        { Get-CodexBridgeProjectKey -ProjectPath $null } | Should Throw
        try {
            Get-CodexBridgeProjectKey -ProjectPath $null
            throw "Expected null ProjectPath to throw"
        }
        catch {
            $_.Exception.Message | Should Match "ProjectPath"
        }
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
        $paths.LocalArchiveName | Should Be "4f0ac12d88b3c1fe.zip"
    }

    It "rejects an empty workspace root" {
        { Get-CodexBridgePaths -WorkspaceRoot "" -ProjectKey "4f0ac12d88b3c1fe" } | Should Throw
    }

    It "rejects an empty project key" {
        { Get-CodexBridgePaths -WorkspaceRoot "D:\bridge-workspaces\first-pc" -ProjectKey "" } | Should Throw
    }

    It "rejects an empty or null temp root at the parameter boundary" {
        { Get-CodexBridgePaths -WorkspaceRoot "D:\bridge-workspaces\first-pc" -ProjectKey "4f0ac12d88b3c1fe" -TempRoot "" } | Should Throw
        try {
            Get-CodexBridgePaths -WorkspaceRoot "D:\bridge-workspaces\first-pc" -ProjectKey "4f0ac12d88b3c1fe" -TempRoot ""
            throw "Expected empty TempRoot to throw"
        }
        catch {
            $_.Exception.Message | Should Match "TempRoot"
        }

        { Get-CodexBridgePaths -WorkspaceRoot "D:\bridge-workspaces\first-pc" -ProjectKey "4f0ac12d88b3c1fe" -TempRoot $null } | Should Throw
        try {
            Get-CodexBridgePaths -WorkspaceRoot "D:\bridge-workspaces\first-pc" -ProjectKey "4f0ac12d88b3c1fe" -TempRoot $null
            throw "Expected null TempRoot to throw"
        }
        catch {
            $_.Exception.Message | Should Match "TempRoot"
        }
    }
}
