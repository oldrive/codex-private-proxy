function Test-ProxyUriIsSupported {
    param(
        [string]$ProxyUri
    )

    $uri = [Uri]$ProxyUri
    if ($uri.Scheme -ne "https") {
        throw "Only https proxy addresses are allowed to avoid exposing credentials in plain text."
    }

    $true
}

function New-CodexProxyEnvironment {
    param(
        [string]$ProxyUri
    )

    Test-ProxyUriIsSupported -ProxyUri $ProxyUri | Out-Null

    [ordered]@{
        HTTP_PROXY  = $ProxyUri
        HTTPS_PROXY = $ProxyUri
        ALL_PROXY   = $ProxyUri
        NO_PROXY    = "127.0.0.1,localhost"
    }
}

function Invoke-CodexProxyCommand {
    param(
        [string]$ProxyUri,
        [ScriptBlock]$ScriptBlock,
        [ref]$ExitCode
    )

    if ($null -eq $ScriptBlock) {
        throw "ScriptBlock is required"
    }

    $envMap = New-CodexProxyEnvironment -ProxyUri $ProxyUri
    $backup = @{}

    foreach ($key in $envMap.Keys) {
        $backup[$key] = [Environment]::GetEnvironmentVariable($key, "Process")
        [Environment]::SetEnvironmentVariable($key, $envMap[$key], "Process")
    }

    try {
        & $ScriptBlock
    }
    finally {
        if ($null -ne $ExitCode) {
            $ExitCode.Value = $LASTEXITCODE
        }

        foreach ($key in $envMap.Keys) {
            [Environment]::SetEnvironmentVariable($key, $backup[$key], "Process")
        }
    }
}

Export-ModuleMember -Function Test-ProxyUriIsSupported, New-CodexProxyEnvironment, Invoke-CodexProxyCommand
