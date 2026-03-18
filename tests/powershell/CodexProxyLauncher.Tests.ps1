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

        & powershell -NoProfile -ExecutionPolicy Bypass -File (Join-Path $PSScriptRoot '..\..\scripts\first-pc\start-codex-with-proxy.ps1') `
            -ProxyUri $proxyUri `
            -CodexExe $codexExe.FullName `
            -- `
            --version

        $exitCode = $LASTEXITCODE
        $record = Get-Content -Path $recordPath -Raw | ConvertFrom-Json

        $exitCode | Should Be 7
        @($record.Args)[0] | Should Be "--version"
        $record.HTTP_PROXY | Should Be $proxyUri
        $record.HTTPS_PROXY | Should Be $proxyUri
        $record.ALL_PROXY | Should Be $proxyUri
        $record.NO_PROXY | Should Be "127.0.0.1,localhost"

        [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process") | Should Be "original-http"
        [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process") | Should Be "original-https"
        [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process") | Should Be "original-all"
        [Environment]::GetEnvironmentVariable("NO_PROXY", "Process") | Should Be "original-no"
    }
}
