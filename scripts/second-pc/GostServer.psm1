function Assert-GostInputs {
    param(
        [string]$GostExe,
        [string]$ConfigPath
    )

    if ([string]::IsNullOrWhiteSpace($GostExe)) {
        throw "gost exe path is required"
    }

    if (-not (Test-Path -LiteralPath $GostExe -PathType Leaf)) {
        throw "gost exe must be an existing file: $GostExe"
    }

    if ([string]::IsNullOrWhiteSpace($ConfigPath)) {
        throw "gost config path is required"
    }

    if (-not (Test-Path -LiteralPath $ConfigPath -PathType Leaf)) {
        throw "gost config must be an existing file: $ConfigPath"
    }
}

function New-GostStartCommand {
    param(
        [string]$GostExe,
        [string]$ConfigPath
    )

    Assert-GostInputs -GostExe $GostExe -ConfigPath $ConfigPath

    [pscustomobject]@{
        FilePath    = $GostExe
        ArgumentList = @('-C', $ConfigPath)
    }
}

Export-ModuleMember -Function New-GostStartCommand
