Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexBridgeLauncher.psm1') -Force

Describe "Invoke-CodexBridgeSession" {
    It "runs the bridge stages in order" {
        $trace = [System.Collections.Generic.List[string]]::new()
        $exitCode = $null

        Invoke-CodexBridgeSession `
            -BeforeUpload { $trace.Add('before') } `
            -LaunchRemote {
                param([ref]$RemoteExitCode)

                $trace.Add('launch')
                $RemoteExitCode.Value = 0
            } `
            -AfterDownload { $trace.Add('after') } `
            -ExitCode ([ref]$exitCode)

        @($trace) | Should Be @('before', 'launch', 'after')
    }

    It "propagates the remote exit code through the ref parameter" {
        $exitCode = 0

        Invoke-CodexBridgeSession `
            -BeforeUpload { } `
            -LaunchRemote {
                param([ref]$RemoteExitCode)

                $RemoteExitCode.Value = 7
            } `
            -AfterDownload { } `
            -ExitCode ([ref]$exitCode)

        $exitCode | Should Be 7
    }

    It "does not append the remote exit code to the success output stream" {
        $exitCode = 0
        $result = @(Invoke-CodexBridgeSession `
            -BeforeUpload { } `
            -LaunchRemote {
                param([ref]$RemoteExitCode)

                Write-Output 'hello'
                $RemoteExitCode.Value = 23
            } `
            -AfterDownload { } `
            -ExitCode ([ref]$exitCode))

        $exitCode | Should Be 23
        $result | Should Be @('hello')
    }

    It "runs AfterDownload even when LaunchRemote throws a terminating error" {
        $trace = [System.Collections.Generic.List[string]]::new()

        { Invoke-CodexBridgeSession `
            -BeforeUpload { $trace.Add('before') } `
            -LaunchRemote {
                param([ref]$RemoteExitCode)

                $trace.Add('launch')
                throw 'launch failed'
            } `
            -AfterDownload { $trace.Add('after') } } | Should Throw

        @($trace) | Should Be @('before', 'launch', 'after')
    }
}

Describe "start-codex-bridge.ps1" {
    It "streams ssh stdout and propagates the ssh exit code" {
        $scriptPath = (Resolve-Path (Join-Path $PSScriptRoot '..\..\scripts\first-pc\start-codex-bridge.ps1')).Path
        $fakeBinRoot = Join-Path ([IO.Path]::GetTempPath()) 'codex-bridge-fake-ssh'
        $fakeSshPath = Join-Path $fakeBinRoot 'ssh.exe'
        $code = @"
using System;
using System.Threading;
public static class Program {
    public static int Main(string[] args) {
        Console.WriteLine("hello from fake ssh");
        Console.Out.Flush();
        Thread.Sleep(50);
        return 23;
    }
}
"@

        New-Item -ItemType Directory -Force -Path $fakeBinRoot | Out-Null
        Remove-Item -Force -ErrorAction SilentlyContinue $fakeSshPath
        Add-Type -TypeDefinition $code -OutputAssembly $fakeSshPath -OutputType ConsoleApplication | Out-Null

        $originalPath = $env:PATH
        $env:PATH = $fakeBinRoot + ';' + $env:PATH

        try {
            $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath `
                -ProjectPath 'C:\bridge-smoke\project' `
                -RemoteHost 'fake-host' `
                -RemoteUser 'fake-user' `
                -RemoteWorkspaceRoot 'D:\bridge-workspaces\first-pc' `
                -RemoteCodexExe 'codex' 2>&1

            $LASTEXITCODE | Should Be 23
            ($output | Out-String) | Should Match 'hello from fake ssh'
            ($output | Out-String) | Should Not Match "Cannot convert the `"System.Object\[\]`" value"
        }
        finally {
            $env:PATH = $originalPath
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $fakeBinRoot
        }
    }
}
