param(
    [switch]$Apply,
    [switch]$Json,
    [ValidateRange(1, 720)]
    [int]$MinimumAgeHours = 24
)

$ErrorActionPreference = "Stop"
$tempRoot = Join-Path $env:LOCALAPPDATA "Temp"
$cutoff = (Get-Date).AddHours(-$MinimumAgeHours)
$allowedExtensions = @(".exe", ".msi", ".msix", ".msixbundle", ".d4w")

function Test-FileUnlocked {
    param([string]$LiteralPath)
    try {
        $stream = [System.IO.File]::Open($LiteralPath, [System.IO.FileMode]::Open, [System.IO.FileAccess]::Read, [System.IO.FileShare]::None)
        $stream.Dispose()
        return $true
    } catch {
        return $false
    }
}

function Get-Candidates {
    $candidates = @()
    $wingetRoot = Join-Path $tempRoot "WinGet"
    if (Test-Path -LiteralPath $wingetRoot) {
        $packageDirs = Get-ChildItem -LiteralPath $wingetRoot -Directory -Force -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -ne "cache" }
        foreach ($directory in $packageDirs) {
            $files = Get-ChildItem -LiteralPath $directory.FullName -File -Recurse -Force -ErrorAction SilentlyContinue |
                Where-Object { $allowedExtensions -contains $_.Extension.ToLowerInvariant() -and $_.LastWriteTime -le $cutoff }
            foreach ($file in $files) {
                $candidates += [pscustomobject]@{ Cache = "WinGet"; File = $file }
            }
        }
    }

    foreach ($definition in @(
        @{ Name = "Docker Desktop Updates"; Path = (Join-Path $tempRoot "DockerDesktopUpdates"); Extensions = @(".exe") },
        @{ Name = "Docker Desktop Installers"; Path = (Join-Path $tempRoot "DockerDesktopInstallers"); Extensions = @(".exe", ".d4w") }
    )) {
        if (-not (Test-Path -LiteralPath $definition.Path)) { continue }
        $files = Get-ChildItem -LiteralPath $definition.Path -File -Recurse -Force -ErrorAction SilentlyContinue |
            Where-Object { $definition.Extensions -contains $_.Extension.ToLowerInvariant() -and $_.LastWriteTime -le $cutoff }
        foreach ($file in $files) {
            $candidates += [pscustomobject]@{ Cache = $definition.Name; File = $file }
        }
    }

    return @($candidates | Sort-Object { $_.File.FullName } -Unique)
}

$results = @()
foreach ($candidate in Get-Candidates) {
    $file = $candidate.File
    $status = if ($Apply) { "pending" } else { "would_delete" }
    $errorMessage = $null

    if ($Apply) {
        if (-not (Test-FileUnlocked -LiteralPath $file.FullName)) {
            $status = "skipped_locked"
        } else {
            try {
                Remove-Item -LiteralPath $file.FullName -Force -ErrorAction Stop
                $status = if (Test-Path -LiteralPath $file.FullName) { "failed" } else { "deleted" }
                if ($status -eq "failed") { $errorMessage = "The file still exists after deletion." }
            } catch {
                $status = "failed"
                $errorMessage = ([string]$_.Exception.Message -split "`r?`n", 2)[0]
            }
        }
    }

    $results += [pscustomobject][ordered]@{
        cache = $candidate.Cache
        name = $file.Name
        path = $file.FullName
        size_bytes = [int64]$file.Length
        last_modified = $file.LastWriteTime.ToString("o")
        status = $status
        error = $errorMessage
    }
}

$deleted = @($results | Where-Object { $_.status -eq "deleted" })
$summary = [pscustomobject][ordered]@{
    mode = if ($Apply) { "apply" } else { "check-only" }
    minimum_age_hours = $MinimumAgeHours
    candidate_count = $results.Count
    deleted_count = $deleted.Count
    deleted_bytes = [int64](($deleted | Measure-Object size_bytes -Sum).Sum)
    problem_count = @($results | Where-Object { $_.status -in @("skipped_locked", "failed") }).Count
    items = $results
}

if ($Json) {
    $summary | ConvertTo-Json -Depth 5 -Compress
} else {
    $summary
}
