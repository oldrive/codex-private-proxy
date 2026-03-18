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
}

Describe "Assert-GostInputs" {
    It "throws when config file is missing" {
        $gostExe = New-Item -ItemType File -Path (Join-Path $TestDrive 'gost.exe') -Force
        $missingConfigPath = Join-Path $TestDrive 'missing.yaml'

        { Assert-GostInputs -GostExe $gostExe.FullName -ConfigPath $missingConfigPath } |
            Should Throw
    }
}
