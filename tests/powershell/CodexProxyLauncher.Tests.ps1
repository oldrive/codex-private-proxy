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

    It "restores process proxy variables after launching codex" {
        $proxyUri = "https://codex:secret@example.com:443"
        $codexExe = New-Item -ItemType File -Path (Join-Path $TestDrive 'codex.ps1') -Force

        Set-Content -Path $codexExe.FullName -Value @'
[pscustomobject]@{
    HTTP_PROXY  = [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process")
    HTTPS_PROXY = [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process")
    ALL_PROXY   = [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process")
    NO_PROXY    = [Environment]::GetEnvironmentVariable("NO_PROXY", "Process")
}
'@

        [Environment]::SetEnvironmentVariable("HTTP_PROXY", "original-http", "Process")
        [Environment]::SetEnvironmentVariable("HTTPS_PROXY", "original-https", "Process")
        [Environment]::SetEnvironmentVariable("ALL_PROXY", "original-all", "Process")
        [Environment]::SetEnvironmentVariable("NO_PROXY", "original-no", "Process")

        $output = & (Join-Path $PSScriptRoot '..\..\scripts\first-pc\start-codex-with-proxy.ps1') `
            -ProxyUri $proxyUri `
            -CodexExe $codexExe.FullName

        $output.HTTP_PROXY | Should Be $proxyUri
        $output.HTTPS_PROXY | Should Be $proxyUri
        $output.ALL_PROXY | Should Be $proxyUri
        $output.NO_PROXY | Should Be "127.0.0.1,localhost"

        [Environment]::GetEnvironmentVariable("HTTP_PROXY", "Process") | Should Be "original-http"
        [Environment]::GetEnvironmentVariable("HTTPS_PROXY", "Process") | Should Be "original-https"
        [Environment]::GetEnvironmentVariable("ALL_PROXY", "Process") | Should Be "original-all"
        [Environment]::GetEnvironmentVariable("NO_PROXY", "Process") | Should Be "original-no"
    }

    It "supports the spec exact invocation form with double dash passthrough" {
        $scriptPath = Join-Path $PSScriptRoot '..\..\scripts\first-pc\start-codex-with-proxy.ps1'

        $output = & powershell -NoProfile -ExecutionPolicy Bypass -File $scriptPath `
            -ProxyUri "https://codex:secret@example.com:443" `
            -- `
            --version

        $output | Should Match 'codex-cli'
    }
}
