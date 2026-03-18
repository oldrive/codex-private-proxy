Import-Module (Join-Path $PSScriptRoot '..\..\scripts\second-pc\GostServer.psm1') -Force

Describe "New-GostStartCommand" {
    It "builds a gost config launch command" {
        $gostExe = New-Item -ItemType File -Path (Join-Path $TestDrive 'gost.exe') -Force
        $configPath = New-Item -ItemType File -Path (Join-Path $TestDrive 'gost.yaml') -Force

        $command = New-GostStartCommand `
            -GostExe $gostExe.FullName `
            -ConfigPath $configPath.FullName

        $command.FilePath | Should Be $gostExe.FullName
        $command.ArgumentList | Should Be @('-C', $configPath.FullName)
    }

    It "rejects a directory gost exe" {
        $gostExeDir = New-Item -ItemType Directory -Path (Join-Path $TestDrive 'gost-bin') -Force
        $configPath = New-Item -ItemType File -Path (Join-Path $TestDrive 'gost.yaml') -Force

        { New-GostStartCommand -GostExe $gostExeDir.FullName -ConfigPath $configPath.FullName } |
            Should Throw
    }

    It "rejects a directory config path" {
        $gostExe = New-Item -ItemType File -Path (Join-Path $TestDrive 'gost.exe') -Force
        $configDir = New-Item -ItemType Directory -Path (Join-Path $TestDrive 'gost-config') -Force

        { New-GostStartCommand -GostExe $gostExe.FullName -ConfigPath $configDir.FullName } |
            Should Throw
    }
}

Describe "start-gost.ps1" {
    It "throws a controlled error when gost exe is missing" {
        $configPath = New-Item -ItemType File -Path (Join-Path $TestDrive 'gost.yaml') -Force

        $error = $null
        try {
            & (Join-Path $PSScriptRoot '..\..\scripts\second-pc\start-gost.ps1') -ConfigPath $configPath.FullName
        }
        catch {
            $error = $_
        }

        $error.Exception.Message | Should Be 'gost exe path is required'
    }

    It "returns a command object when WhatIf is set" {
        $gostExe = New-Item -ItemType File -Path (Join-Path $TestDrive 'gost.exe') -Force
        $configPath = New-Item -ItemType File -Path (Join-Path $TestDrive 'gost.yaml') -Force

        $command = & (Join-Path $PSScriptRoot '..\..\scripts\second-pc\start-gost.ps1') `
            -GostExe $gostExe.FullName `
            -ConfigPath $configPath.FullName `
            -WhatIf

        $command.FilePath | Should Be $gostExe.FullName
        $command.ArgumentList | Should Be @('-C', $configPath.FullName)
    }
}
