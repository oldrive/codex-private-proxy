if (Test-Path (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexProxyDiagnostics.psm1')) {
    Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexProxyDiagnostics.psm1') -Force
}

Describe "Get-CodexPaths" {
    It "returns the expected auth and config file paths" {
        $paths = Get-CodexPaths -CodexHome "C:\Users\me\.codex"

        $paths.AuthJson | Should Be "C:\Users\me\.codex\auth.json"
        $paths.ConfigToml | Should Be "C:\Users\me\.codex\config.toml"
    }
}

Describe "Test-ProxyTcpReachability" {
    It "returns a fixed failure shape for an invalid proxy uri" {
        $result = Test-ProxyTcpReachability -ProxyUri "not a uri"

        $result.IsValidUri | Should Be $false
        $result.Host | Should Be $null
        $result.Port | Should Be $null
        $result.TcpTestSucceeded | Should Be $false
        $result.RemoteAddress | Should Be $null
        $result.Error | Should Not Be $null
        ($result.PSObject.Properties.Name -join ",") | Should Be "IsValidUri,Host,Port,TcpTestSucceeded,RemoteAddress,Error"
    }

    It "returns a fixed shape when Test-NetConnection fails" {
        function global:Test-NetConnection {
            param(
                [string]$ComputerName,
                [int]$Port
            )

            Write-Warning "simulated network warning"
            [pscustomobject]@{
                TcpTestSucceeded = $false
                RemoteAddress = "198.51.100.10"
                Noise = "unexpected"
            }
        }

        try {
            $captured = & {
                Test-ProxyTcpReachability -ProxyUri "https://example.com:443"
            } 2>&1 3>&1
            $result = $captured | Select-Object -Last 1

            ($captured | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }).Count | Should Be 0
            ($captured | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count | Should Be 0
            $result.IsValidUri | Should Be $true
            $result.Host | Should Be "example.com"
            $result.Port | Should Be 443
            $result.TcpTestSucceeded | Should Be $false
            $result.RemoteAddress | Should Be "198.51.100.10"
            $result.Error | Should Be $null
            ($result.PSObject.Properties.Name -join ",") | Should Be "IsValidUri,Host,Port,TcpTestSucceeded,RemoteAddress,Error"
        }
        finally {
            Remove-Item function:global:Test-NetConnection -ErrorAction SilentlyContinue
        }
    }
}

Describe "Get-CodexAuthSummary" {
    It "reads auth_mode and token fields from auth.json" {
        $summary = Get-CodexAuthSummary -AuthJsonPath (Join-Path $PSScriptRoot '..\fixtures\auth.json')

        $summary.AuthMode | Should Be "chatgpt"
        $summary.HasAccessToken | Should Be $true
        $summary.HasIdToken | Should Be $true
    }

    It "reports a missing auth file explicitly" {
        $summary = Get-CodexAuthSummary -AuthJsonPath (Join-Path $TestDrive 'missing-auth.json')

        $summary.Status | Should Be "MissingFile"
        $summary.HasAccessToken | Should Be $false
        $summary.HasIdToken | Should Be $false
        $summary.Error | Should Not Be $null
    }

    It "reports a broken auth file explicitly" {
        $brokenAuthPath = Join-Path $TestDrive 'broken-auth.json'
        Set-Content -Path $brokenAuthPath -Value '{ "auth_mode": "chatgpt", '

        $summary = Get-CodexAuthSummary -AuthJsonPath $brokenAuthPath

        $summary.Status | Should Be "InvalidJson"
        $summary.HasAccessToken | Should Be $false
        $summary.HasIdToken | Should Be $false
        $summary.Error | Should Not Be $null
    }

    It "reports missing tokens explicitly" {
        $noTokenAuthPath = Join-Path $TestDrive 'no-token-auth.json'
        Set-Content -Path $noTokenAuthPath -Value '{ "auth_mode": "chatgpt", "tokens": {} }'

        $summary = Get-CodexAuthSummary -AuthJsonPath $noTokenAuthPath

        $summary.Status | Should Be "NoTokens"
        $summary.HasAccessToken | Should Be $false
        $summary.HasIdToken | Should Be $false
        $summary.Error | Should Be $null
    }
}

Describe "test-codex-proxy.ps1" {
    It "returns a stable JSON contract for invalid proxy uris" {
        $captured = & (Join-Path $PSScriptRoot '..\..\scripts\first-pc\test-codex-proxy.ps1') `
            -ProxyUri "not a uri" `
            -CodexHome (Join-Path $PSScriptRoot '..\fixtures') 2>&1 3>&1

        ($captured | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }).Count | Should Be 0
        ($captured | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count | Should Be 0
        $json = ($captured | Where-Object { $_ -is [string] }) -join [Environment]::NewLine
        $result = $json | ConvertFrom-Json

        $result.Paths.AuthJson | Should Be (Join-Path $PSScriptRoot '..\fixtures\auth.json')
        $result.Auth.Status | Should Be "Ready"
        $result.Tcp.IsValidUri | Should Be $false
        $result.Tcp.Error | Should Not Be $null
    }

    It "exposes missing auth file status in the final json contract" {
        $missingHome = Join-Path $TestDrive 'missing-home'
        $captured = & (Join-Path $PSScriptRoot '..\..\scripts\first-pc\test-codex-proxy.ps1') `
            -CodexHome $missingHome 2>&1 3>&1

        ($captured | Where-Object { $_ -is [System.Management.Automation.WarningRecord] }).Count | Should Be 0
        ($captured | Where-Object { $_ -is [System.Management.Automation.ErrorRecord] }).Count | Should Be 0
        $json = ($captured | Where-Object { $_ -is [string] }) -join [Environment]::NewLine
        $result = $json | ConvertFrom-Json

        $result.Auth.Status | Should Be "MissingFile"
        $result.Auth.Error | Should Not Be $null
        $result.Auth.HasAccessToken | Should Be $false
        $result.Auth.HasIdToken | Should Be $false
    }
}
