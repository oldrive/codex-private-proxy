param(
    [string]$GostExe,
    [string]$ConfigPath = (Join-Path $PSScriptRoot '..\..\deploy\second-pc\gost\gost.yaml'),
    [switch]$WhatIf
)

Import-Module (Join-Path $PSScriptRoot 'GostServer.psm1') -Force

$command = New-GostStartCommand -GostExe $GostExe -ConfigPath $ConfigPath

if ($WhatIf) {
    $command
    return
}

& $command.FilePath @($command.ArgumentList)
