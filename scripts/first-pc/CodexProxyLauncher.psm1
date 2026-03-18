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

Export-ModuleMember -Function Test-ProxyUriIsSupported, New-CodexProxyEnvironment
