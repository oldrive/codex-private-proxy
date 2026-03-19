function Get-CodexBridgeToolingSummary {
    [pscustomobject]@{
        HasSsh = [bool](Get-Command -Name 'ssh.exe' -ErrorAction SilentlyContinue)
        HasScp = [bool](Get-Command -Name 'scp.exe' -ErrorAction SilentlyContinue)
    }
}

function Test-CodexBridgeTcpReachability {
    param(
        [ValidateNotNullOrEmpty()]
        [string]$RemoteHost,
        [int]$RemotePort = 22
    )

    $probe = Test-NetConnection -ComputerName $RemoteHost -Port $RemotePort

    [pscustomobject]@{
        Host             = $RemoteHost
        Port             = $RemotePort
        TcpTestSucceeded = [bool]$probe.TcpTestSucceeded
    }
}

Export-ModuleMember -Function Get-CodexBridgeToolingSummary, Test-CodexBridgeTcpReachability
