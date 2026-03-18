if (Test-Path (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexProxyLauncher.psm1')) {
    Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexProxyLauncher.psm1') -Force
}

Describe "New-CodexProxyEnvironment" {
    It "maps one HTTPS proxy to all process-scoped variables" {
        $envMap = New-CodexProxyEnvironment -ProxyUri "https://codex:secret@example.com:443"

        $envMap.HTTP_PROXY | Should Be "https://codex:secret@example.com:443"
        $envMap.HTTPS_PROXY | Should Be "https://codex:secret@example.com:443"
        $envMap.ALL_PROXY | Should Be "https://codex:secret@example.com:443"
        $envMap.NO_PROXY | Should Be "127.0.0.1,localhost"
    }
}

Describe "Test-ProxyUriIsSupported" {
    It "rejects insecure proxy schemes" {
        { Test-ProxyUriIsSupported -ProxyUri "http://example.com:8080" } | Should Throw
    }
}

Describe "Invoke-CodexProxyCommand" {
    It "restores process proxy variables when the callback throws" {
        $proxyUri = "https://codex:secret@example.com:443"
        $capturePath = Join-Path $TestDrive 'observed.json'
        $afterInvoke = $null
        $before = @{
            HTTP_PROXY = [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process")
            HTTPS_PROXY = [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process")
            ALL_PROXY = [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process")
            NO_PROXY = [Environment]::GetEnvironmentVariable("NO_PROXY", "Process")
        }
        $thrown = $null

        try {
            Invoke-CodexProxyCommand -ProxyUri $proxyUri -ScriptBlock {
                [pscustomobject]@{
                    HTTP_PROXY = [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process")
                    HTTPS_PROXY = [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process")
                    ALL_PROXY = [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process")
                    NO_PROXY = [Environment]::GetEnvironmentVariable("NO_PROXY", "Process")
                } | ConvertTo-Json -Compress | Set-Content -Path $capturePath

                throw "boom"
            }
        }
        catch {
            $thrown = $_
            $afterInvoke = @{
                HTTP_PROXY = [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process")
                HTTPS_PROXY = [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process")
                ALL_PROXY = [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process")
                NO_PROXY = [Environment]::GetEnvironmentVariable("NO_PROXY", "Process")
            }
        }
        finally {
            [Environment]::SetEnvironmentVariable("HTTP_PROXY", $before.HTTP_PROXY, "Process")
            [Environment]::SetEnvironmentVariable("HTTPS_PROXY", $before.HTTPS_PROXY, "Process")
            [Environment]::SetEnvironmentVariable("ALL_PROXY", $before.ALL_PROXY, "Process")
            [Environment]::SetEnvironmentVariable("NO_PROXY", $before.NO_PROXY, "Process")
        }

        $observed = Get-Content -Path $capturePath -Raw | ConvertFrom-Json
        $thrown | Should Not Be $null
        $afterInvoke.HTTP_PROXY | Should Be $before.HTTP_PROXY
        $afterInvoke.HTTPS_PROXY | Should Be $before.HTTPS_PROXY
        $afterInvoke.ALL_PROXY | Should Be $before.ALL_PROXY
        $afterInvoke.NO_PROXY | Should Be $before.NO_PROXY
        $observed.HTTP_PROXY | Should Be $proxyUri
        $observed.HTTPS_PROXY | Should Be $proxyUri
        $observed.ALL_PROXY | Should Be $proxyUri
        $observed.NO_PROXY | Should Be "127.0.0.1,localhost"
    }
}

Describe "start-codex-with-proxy.ps1" {
    It "returns the process environment map in dry run mode" {
        $result = & (Join-Path $PSScriptRoot '..\..\scripts\first-pc\start-codex-with-proxy.ps1') `
            -ProxyUri "https://codex:secret@example.com:443" `
            -DryRun

        $result.HTTP_PROXY | Should Be "https://codex:secret@example.com:443"
        $result.HTTPS_PROXY | Should Be "https://codex:secret@example.com:443"
        $result.ALL_PROXY | Should Be "https://codex:secret@example.com:443"
        $result.NO_PROXY | Should Be "127.0.0.1,localhost"
    }

    It "propagates non-zero exit codes and restores process proxy variables" {
        $proxyUri = "https://codex:secret@example.com:443"
        $codexExe = New-Item -ItemType File -Path (Join-Path $TestDrive 'codex.ps1') -Force
        $recordPath = Join-Path $TestDrive 'codex-record.json'
        $before = @{
            HTTP_PROXY = [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process")
            HTTPS_PROXY = [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process")
            ALL_PROXY = [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process")
            NO_PROXY = [Environment]::GetEnvironmentVariable("NO_PROXY", "Process")
        }

        Set-Content -Path $codexExe.FullName -Value @'
@{
    Args = @($args)
    HTTP_PROXY  = [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process")
    HTTPS_PROXY = [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process")
    ALL_PROXY   = [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process")
    NO_PROXY    = [Environment]::GetEnvironmentVariable("NO_PROXY", "Process")
} | ConvertTo-Json -Compress | Set-Content -Path '__RECORD_PATH__'
exit 7
'@
        (Get-Content -Path $codexExe.FullName -Raw).Replace('__RECORD_PATH__', $recordPath) |
            Set-Content -Path $codexExe.FullName

        [Environment]::SetEnvironmentVariable("HTTP_PROXY", "original-http", "Process")
        [Environment]::SetEnvironmentVariable("HTTPS_PROXY", "original-https", "Process")
        [Environment]::SetEnvironmentVariable("ALL_PROXY", "original-all", "Process")
        [Environment]::SetEnvironmentVariable("NO_PROXY", "original-no", "Process")

        try {
            & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot '..\..\scripts\first-pc\start-codex-with-proxy.ps1') `
                -ProxyUri $proxyUri `
                -CodexExe $codexExe.FullName `
                -- `
                --version

            $exitCode = $LASTEXITCODE
            $record = Get-Content -Path $recordPath -Raw | ConvertFrom-Json

            $exitCode | Should Be 7
            @($record.Args) | Should Be @('--version')
            $record.HTTP_PROXY | Should Be $proxyUri
            $record.HTTPS_PROXY | Should Be $proxyUri
            $record.ALL_PROXY | Should Be $proxyUri
            $record.NO_PROXY | Should Be "127.0.0.1,localhost"
        }
        finally {
            [Environment]::SetEnvironmentVariable("HTTP_PROXY", $before.HTTP_PROXY, "Process")
            [Environment]::SetEnvironmentVariable("HTTPS_PROXY", $before.HTTPS_PROXY, "Process")
            [Environment]::SetEnvironmentVariable("ALL_PROXY", $before.ALL_PROXY, "Process")
            [Environment]::SetEnvironmentVariable("NO_PROXY", $before.NO_PROXY, "Process")
        }

        [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process") | Should Be $before.HTTP_PROXY
        [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process") | Should Be $before.HTTPS_PROXY
        [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process") | Should Be $before.ALL_PROXY
        [Environment]::GetEnvironmentVariable("NO_PROXY", "Process") | Should Be $before.NO_PROXY
    }

    It "preserves codex stdout and stderr while propagating the exit code" {
        $proxyUri = "https://codex:secret@example.com:443"
        $codexExe = New-Item -ItemType File -Path (Join-Path $TestDrive 'codex-output.ps1') -Force
        $stdoutPath = Join-Path $TestDrive 'codex-stdout.txt'
        $stderrPath = Join-Path $TestDrive 'codex-stderr.txt'

        Set-Content -Path $codexExe.FullName -Value @'
[Console]::Out.WriteLine("codex stdout line")
[Console]::Error.WriteLine("codex stderr line")
exit 7
'@

        $wrapperPath = Join-Path $PSScriptRoot '..\..\scripts\first-pc\start-codex-with-proxy.ps1'

        & powershell -NoProfile -ExecutionPolicy Bypass -File $wrapperPath `
            -ProxyUri $proxyUri `
            -CodexExe $codexExe.FullName `
            -- `
            --version `
            1> $stdoutPath `
            2> $stderrPath

        $exitCode = $LASTEXITCODE
        $stdout = Get-Content -Path $stdoutPath -Raw
        $stderr = Get-Content -Path $stderrPath -Raw

        $exitCode | Should Be 7
        $stdout | Should Match "codex stdout line"
        $stderr | Should Match "codex stderr line"
    }
}
