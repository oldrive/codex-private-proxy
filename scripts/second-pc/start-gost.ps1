param(
    [string]$GostExe,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\..\deploy\second-pc\gost\gost.yaml'),
    [switch]$WhatIf
)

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

Import-Module (Join-Path $PSScriptRoot 'GostServer.psm1') -Force

Assert-GostInputs -GostExe $GostExe -ConfigPath $ConfigPath

$command = New-GostStartCommand -GostExe $GostExe -ConfigPath $ConfigPath

if ($WhatIf) {
    $command
    return
}

& $command.FilePath @($command.ArgumentList)
