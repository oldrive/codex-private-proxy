Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexBridgeLauncher.psm1') -Force

Describe "Invoke-CodexBridgeSession" {
    It "runs the bridge stages in order" {
        $trace = [System.Collections.Generic.List[string]]::new()
        $exitCode = $null

        Invoke-CodexBridgeSession `
            -BeforeUpload { $trace.Add('before') } `
            -LaunchRemote {
                $trace.Add('launch')
                0
            } `
            -AfterDownload { $trace.Add('after') } `
            -ExitCode ([ref]$exitCode)

        @($trace) | Should Be @('before', 'launch', 'after')
    }

    It "propagates the remote exit code through the ref parameter" {
        $exitCode = 0

        Invoke-CodexBridgeSession `
            -BeforeUpload { } `
            -LaunchRemote { 7 } `
            -AfterDownload { } `
            -ExitCode ([ref]$exitCode)

        $exitCode | Should Be 7
    }
}
