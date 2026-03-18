$ProxyUri = $null
$CodexExe = "codex"
$DryRun = $false
$CodexArgs = @()
$passthrough = $false

for ($i = 0; $i -lt $args.Count; $i++) {
    $arg = $args[$i]

    if ($passthrough) {
        $CodexArgs += $arg
        continue
    }

    switch ($arg) {
        '--' {
            $passthrough = $true
            continue
        }
        '-ProxyUri' {
            $i++
            if ($i -ge $args.Count) {
                throw "ProxyUri is required"
            }

            $ProxyUri = $args[$i]
            continue
        }
        '-CodexExe' {
            $i++
            if ($i -ge $args.Count) {
                throw "CodexExe is required"
            }

            $CodexExe = $args[$i]
            continue
        }
        '-DryRun' {
            $DryRun = $true
            continue
        }
        default {
            throw "Unexpected argument: $arg"
        }
    }
}

if ([string]::IsNullOrWhiteSpace($ProxyUri)) {
    throw "ProxyUri is required"
}

Import-Module (Join-Path $PSScriptRoot 'CodexProxyLauncher.psm1') -Force

$envMap = New-CodexProxyEnvironment -ProxyUri $ProxyUri

if ($DryRun) {
    $envMap
    return
}

$backup = @{}
$codexExitCode = $null
foreach ($key in $envMap.Keys) {
    $backup[$key] = [Environment]::GetEnvironmentVariable($key, "Process")
    [Environment]::SetEnvironmentVariable($key, $envMap[$key], "Process")
}

try {
    & $CodexExe @CodexArgs
    $codexExitCode = $LASTEXITCODE
}
finally {
    foreach ($key in $envMap.Keys) {
        [Environment]::SetEnvironmentVariable($key, $backup[$key], "Process")
    }
}

if ($codexExitCode -ne $null) {
    exit $codexExitCode
}
