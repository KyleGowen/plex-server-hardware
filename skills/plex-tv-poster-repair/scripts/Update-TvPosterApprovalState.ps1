#Requires -Version 7.0

[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [ValidateSet('Add', 'Remove', 'List')]
    [string]$Action,
    [string]$ParentRatingKey,
    [string]$ShowTitle,
    [string]$Year,
    [string]$CandidateRatingKey,
    [string]$CandidateKind,
    [Nullable[int]]$SeasonIndex,
    [string]$StatePath = (Join-Path $env:LOCALAPPDATA 'Codex\PlexPosterRepair\tv-pending-approvals.json')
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
        throw 'TV poster pending-approval state is unreadable.'
    }
}

if ($Action -in @('Add', 'Remove') -and [string]::IsNullOrWhiteSpace($ParentRatingKey)) {
    throw 'ParentRatingKey is required for Add and Remove.'
}

switch ($Action) {
    'Add' {
        if ([string]::IsNullOrWhiteSpace($ShowTitle) -or [string]::IsNullOrWhiteSpace($Year)) {
            throw 'ShowTitle and Year are required for Add.'
        }
        $entries = @($entries | Where-Object { [string]$_.ParentRatingKey -ne $ParentRatingKey })
        $entries += [pscustomobject]@{
            ParentRatingKey = $ParentRatingKey
            ShowTitle = $ShowTitle
            Year = $Year
            CandidateRatingKey = $CandidateRatingKey
            CandidateKind = $CandidateKind
            SeasonIndex = $SeasonIndex
            WaitingSinceUtc = [DateTime]::UtcNow.ToString('o')
        }
    }
    'Remove' {
        $entries = @($entries | Where-Object { [string]$_.ParentRatingKey -ne $ParentRatingKey })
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
