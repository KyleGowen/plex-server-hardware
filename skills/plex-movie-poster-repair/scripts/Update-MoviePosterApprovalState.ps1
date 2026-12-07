#Requires -Version 7.0

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Add', 'Remove', 'List')]
    [string]$Action,
    [string]$RatingKey,
    [string]$Title,
    [string]$Year,
    [string]$StatePath = (Join-Path $env:LOCALAPPDATA 'Codex\PlexPosterRepair\movie-pending-approvals.json')
)

$ErrorActionPreference = 'Stop'
$entries = @()

if (Test-Path -LiteralPath $StatePath) {
    try {
        $json = Get-Content -Raw -LiteralPath $StatePath
        if (-not [string]::IsNullOrWhiteSpace($json)) {
            $entries = @(ConvertFrom-Json -InputObject $json)
        }
    } catch {
        throw 'Movie poster pending-approval state is unreadable.'
    }
}

if ($Action -in @('Add', 'Remove') -and [string]::IsNullOrWhiteSpace($RatingKey)) {
    throw 'RatingKey is required for Add and Remove.'
}

switch ($Action) {
    'Add' {
        if ([string]::IsNullOrWhiteSpace($Title) -or [string]::IsNullOrWhiteSpace($Year)) {
            throw 'Title and Year are required for Add.'
        }
        $entries = @($entries | Where-Object { [string]$_.RatingKey -ne $RatingKey })
        $entries += [pscustomobject]@{
            RatingKey = $RatingKey
            Title = $Title
            Year = $Year
            WaitingSinceUtc = [DateTime]::UtcNow.ToString('o')
        }
    }
    'Remove' {
        $entries = @($entries | Where-Object { [string]$_.RatingKey -ne $RatingKey })
    }
}

if ($Action -ne 'List') {
    $stateDirectory = Split-Path -Parent $StatePath
    New-Item -ItemType Directory -Path $stateDirectory -Force | Out-Null
    $tempPath = "$StatePath.$PID.tmp"
    try {
        $serialized = ConvertTo-Json -InputObject @($entries) -Depth 4
        [System.IO.File]::WriteAllText($tempPath, $serialized, [System.Text.UTF8Encoding]::new($false))
        [System.IO.File]::Move($tempPath, $StatePath, $true)
    } finally {
        if (Test-Path -LiteralPath $tempPath) {
            Remove-Item -LiteralPath $tempPath -Force
        }
    }
}

[pscustomobject]@{
    Action = $Action
    StatePath = $StatePath
    PendingCount = $entries.Count
    Entries = @($entries)
} | ConvertTo-Json -Depth 5
