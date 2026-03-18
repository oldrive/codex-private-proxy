function Assert-GostInputs {
    param(
        [string]$GostExe,
        [string]$ConfigPath
    )

    if (-not (Test-Path $GostExe)) {
        throw "gost 可执行文件不存在: $GostExe"
    }

    if (-not (Test-Path $ConfigPath)) {
        throw "gost 配置文件不存在: $ConfigPath"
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

Export-ModuleMember -Function Assert-GostInputs, New-GostStartCommand
