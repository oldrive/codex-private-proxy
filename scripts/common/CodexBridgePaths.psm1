function Get-CodexBridgeProjectKey {
    param(
        [ValidateNotNullOrEmpty()]
        [string]$ProjectPath
    )

    $fullPath = [IO.Path]::GetFullPath($ProjectPath)
    $rootPath = [IO.Path]::GetPathRoot($fullPath)

    if ($fullPath -eq $rootPath) {
        $normalized = $fullPath.ToLowerInvariant()
    }
    else {
        $normalized = $fullPath.TrimEnd('\\').ToLowerInvariant()
    }
    $sha256 = [Security.Cryptography.SHA256]::Create()

    try {
        $bytes = [Text.Encoding]::UTF8.GetBytes($normalized)
        $hash = $sha256.ComputeHash($bytes)
    }
    finally {
        $sha256.Dispose()
    }

    (($hash | ForEach-Object { $_.ToString('x2') }) -join '').Substring(0, 16)
}

function Get-CodexBridgePaths {
    param(
        [ValidateNotNullOrEmpty()]
        [string]$WorkspaceRoot,
        [ValidateNotNullOrEmpty()]
        [string]$ProjectKey,
        [ValidateNotNullOrEmpty()]
        [string]$TempRoot = "C:\codex-bridge\tmp"
    )

    [pscustomobject]@{
        WorkspacePath = Join-Path $WorkspaceRoot $ProjectKey
        RemoteArchivePath = Join-Path $TempRoot ($ProjectKey + '.zip')
        LocalArchiveName = $ProjectKey + '.zip'
    }
}

Export-ModuleMember -Function Get-CodexBridgeProjectKey, Get-CodexBridgePaths
