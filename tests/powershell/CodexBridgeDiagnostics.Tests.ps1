Import-Module (Join-Path $PSScriptRoot '..\..\scripts\first-pc\CodexBridgeDiagnostics.psm1') -Force

Describe "Get-CodexBridgeToolingSummary" {
    It "reports ssh and scp availability from command resolution" {
        Mock Get-Command {
            param([string]$Name)

            switch ($Name) {
                'ssh.exe' { [pscustomobject]@{ Name = 'ssh.exe' } }
                'scp.exe' { $null }
            }
        } -ModuleName CodexBridgeDiagnostics

        $summary = Get-CodexBridgeToolingSummary

        $summary.HasSsh | Should Be $true
        $summary.HasScp | Should Be $false
    }
}

Describe "Test-CodexBridgeTcpReachability" {
    It "returns a normalized tcp probe summary" {
        Mock Test-NetConnection {
            param(
                [string]$ComputerName,
                [int]$Port
            )

            [pscustomobject]@{
                ComputerName     = $ComputerName
                RemotePort       = $Port
                TcpTestSucceeded = $true
            }
        } -ModuleName CodexBridgeDiagnostics

        $result = Test-CodexBridgeTcpReachability -RemoteHost 'bridge.example' -RemotePort 2222

        $result.Host | Should Be 'bridge.example'
        $result.Port | Should Be 2222
        $result.TcpTestSucceeded | Should Be $true
    }
}
