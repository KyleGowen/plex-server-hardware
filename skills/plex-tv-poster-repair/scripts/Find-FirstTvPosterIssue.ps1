#Requires -Version 7.0

[CmdletBinding()]
param(
    [int]$MinimumWidth = 600,
    [int]$MinimumHeight = 900,
    [ValidateRange(1, 16)]
    [int]$ThrottleLimit = 8,
    [string]$PendingApprovalPath = (Join-Path $env:LOCALAPPDATA 'Codex\PlexPosterRepair\tv-pending-approvals.json')
)

$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.Drawing.Common
$tokenPath = 'C:\Users\Kyle\AppData\Local\Plex Media Server\.LocalAdminToken'
$baseUri = 'http://127.0.0.1:32400'

if (-not (Test-Path -LiteralPath $tokenPath)) {
    throw 'Plex token file is missing.'
}

$pendingApprovals = @()
if (Test-Path -LiteralPath $PendingApprovalPath) {
    try {
        $pendingJson = Get-Content -Raw -LiteralPath $PendingApprovalPath
        if (-not [string]::IsNullOrWhiteSpace($pendingJson)) {
            $pendingApprovals = @(ConvertFrom-Json -InputObject $pendingJson)
        }
    } catch {
        throw 'TV poster pending-approval state is unreadable.'
    }
}

$pendingByParentRatingKey = @{}
foreach ($entry in $pendingApprovals) {
    if (-not [string]::IsNullOrWhiteSpace([string]$entry.ParentRatingKey)) {
        $pendingByParentRatingKey[[string]$entry.ParentRatingKey] = $entry
    }
}

$token = (Get-Content -Raw -LiteralPath $tokenPath).Trim()
function Get-LibraryXml([int]$type) {
    $uri = "$baseUri/library/sections/1/all?type=$type&X-Plex-Container-Start=0&X-Plex-Container-Size=100000&X-Plex-Token=$([uri]::EscapeDataString($token))"
    [xml](Invoke-WebRequest -UseBasicParsing -Uri $uri -TimeoutSec 60).Content
}

$showsXml = Get-LibraryXml 2
$seasonsXml = Get-LibraryXml 3
$items = @(
    $showsXml.MediaContainer.Directory | ForEach-Object {
        [pscustomobject]@{ Kind='Show'; ShowTitle=[string]$_.title; Title=[string]$_.title; Year=[string]$_.year; SeasonIndex=$null; ParentRatingKey=[string]$_.ratingKey; RatingKey=[string]$_.ratingKey; Thumb=[string]$_.thumb }
    }
    $seasonsXml.MediaContainer.Directory | ForEach-Object {
        [pscustomobject]@{ Kind='Season'; ShowTitle=[string]$_.parentTitle; Title=[string]$_.title; Year=[string]$_.parentYear; SeasonIndex=[int]$_.index; ParentRatingKey=[string]$_.parentRatingKey; RatingKey=[string]$_.ratingKey; Thumb=[string]$_.thumb }
    }
)

$scan = @($items | ForEach-Object -Parallel {
    $item = $_
    if ([string]::IsNullOrWhiteSpace($item.Thumb)) {
        return [pscustomobject]@{ Kind=$item.Kind; ShowTitle=$item.ShowTitle; Title=$item.Title; Year=$item.Year; SeasonIndex=$item.SeasonIndex; ParentRatingKey=$item.ParentRatingKey; RatingKey=$item.RatingKey; Thumb=$item.Thumb; Status='Missing'; Width=$null; Height=$null }
    }

    $client = [System.Net.Http.HttpClient]::new()
    try {
        $client.DefaultRequestHeaders.Add('X-Plex-Token', $using:token)
        $posterUri = $using:baseUri + $item.Thumb
        [byte[]]$bytes = $client.GetByteArrayAsync($posterUri).GetAwaiter().GetResult()

        # Plex can serve WebP with an image/jpeg content type. Measure the original
        # canvas, then let Plex render it so a valid header alone cannot pass.
        $ascii = [System.Text.Encoding]::ASCII
        $isWebP = $bytes.Length -ge 30 -and $ascii.GetString($bytes, 0, 4) -eq 'RIFF' -and $ascii.GetString($bytes, 8, 4) -eq 'WEBP'
        if ($isWebP) {
            switch ($ascii.GetString($bytes, 12, 4)) {
                'VP8X' {
                    $width = 1 + ([BitConverter]::ToUInt32($bytes, 24) -band 0xFFFFFF)
                    $height = 1 + ([BitConverter]::ToUInt32($bytes, 27) -band 0xFFFFFF)
                }
                'VP8 ' {
                    $width = [BitConverter]::ToUInt16($bytes, 26) -band 0x3FFF
                    $height = [BitConverter]::ToUInt16($bytes, 28) -band 0x3FFF
                }
                'VP8L' {
                    $flags = [BitConverter]::ToUInt32($bytes, 21)
                    $width = 1 + ($flags -band 0x3FFF)
                    $height = 1 + (($flags -shr 14) -band 0x3FFF)
                }
                default { throw 'Unsupported WebP header.' }
            }
            $encodedThumb = [uri]::EscapeDataString($item.Thumb)
            $bytes = $client.GetByteArrayAsync("$using:baseUri/photo/:/transcode?width=600&height=900&minSize=1&url=$encodedThumb").GetAwaiter().GetResult()
        }

        Add-Type -AssemblyName System.Drawing.Common -ErrorAction SilentlyContinue
        $stream = [System.IO.MemoryStream]::new($bytes)
        try {
            $image = [System.Drawing.Image]::FromStream($stream, $false, $true)
            try {
                if (-not $isWebP) {
                    $width = $image.Width
                    $height = $image.Height
                }
            } finally { $image.Dispose() }
        } finally { $stream.Dispose() }

        $status = if ($width -lt $using:MinimumWidth -or $height -lt $using:MinimumHeight) { 'Low resolution' } else { 'OK' }
        [pscustomobject]@{ Kind=$item.Kind; ShowTitle=$item.ShowTitle; Title=$item.Title; Year=$item.Year; SeasonIndex=$item.SeasonIndex; ParentRatingKey=$item.ParentRatingKey; RatingKey=$item.RatingKey; Thumb=$item.Thumb; Status=$status; Width=$width; Height=$height }
    } catch {
        [pscustomobject]@{ Kind=$item.Kind; ShowTitle=$item.ShowTitle; Title=$item.Title; Year=$item.Year; SeasonIndex=$item.SeasonIndex; ParentRatingKey=$item.ParentRatingKey; RatingKey=$item.RatingKey; Thumb=$item.Thumb; Status='Corrupt/unreadable'; Width=$null; Height=$null }
    } finally {
        $client.Dispose()
    }
} -ThrottleLimit $ThrottleLimit)

$rank = @{ 'Missing'=0; 'Corrupt/unreadable'=1; 'Low resolution'=2 }
$kindRank = @{ 'Show'=0; 'Season'=1 }
$problems = @($scan | Where-Object Status -ne 'OK' | Sort-Object @{Expression={$rank[$_.Status]}}, ShowTitle, @{Expression={$kindRank[$_.Kind]}}, SeasonIndex)
$skippedPendingApprovals = @($problems | Where-Object {
    $pending = $pendingByParentRatingKey[[string]$_.ParentRatingKey]
    $null -ne $pending -and
        [string]$pending.ShowTitle -eq [string]$_.ShowTitle -and
        [string]$pending.Year -eq [string]$_.Year
})
$candidate = $problems | Where-Object {
    $pending = $pendingByParentRatingKey[[string]$_.ParentRatingKey]
    $null -eq $pending -or
        [string]$pending.ShowTitle -ne [string]$_.ShowTitle -or
        [string]$pending.Year -ne [string]$_.Year
} | Select-Object -First 1
$seasonPosters = @()
$affectedSeasonCount = 0

if ($candidate) {
    $seasonPosters = @($scan | Where-Object { $_.Kind -eq 'Season' -and $_.ParentRatingKey -eq $candidate.ParentRatingKey } | Sort-Object SeasonIndex)
    $affectedSeasonCount = @($seasonPosters | Where-Object Status -ne 'OK').Count
    [xml]$metadata = (Invoke-WebRequest -UseBasicParsing -Uri "$baseUri/library/metadata/$($candidate.ParentRatingKey)?X-Plex-Token=$([uri]::EscapeDataString($token))" -TimeoutSec 30).Content
    $node = $metadata.MediaContainer.Directory | Select-Object -First 1
    $candidate | Add-Member -NotePropertyName Collections -NotePropertyValue @($node.Collection | ForEach-Object { [string]$_.tag } | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    $previewPath = $null
    if ($candidate.Status -eq 'Low resolution' -and -not [string]::IsNullOrWhiteSpace($candidate.Thumb)) {
        $previewDirectory = Join-Path ([System.IO.Path]::GetTempPath()) 'codex-plex-poster-previews'
        New-Item -ItemType Directory -Path $previewDirectory -Force | Out-Null
        $previewPath = Join-Path $previewDirectory "tv-$($candidate.RatingKey).png"
        $client = [System.Net.Http.HttpClient]::new()
        try {
            $client.DefaultRequestHeaders.Add('X-Plex-Token', $token)
            $encodedThumb = [uri]::EscapeDataString($candidate.Thumb)
            $posterUri = "$baseUri/photo/:/transcode?width=600&height=900&minSize=1&url=$encodedThumb"
            [byte[]]$bytes = $client.GetByteArrayAsync($posterUri).GetAwaiter().GetResult()
            $stream = [System.IO.MemoryStream]::new($bytes)
            try {
                $image = [System.Drawing.Image]::FromStream($stream)
                try { $image.Save($previewPath, [System.Drawing.Imaging.ImageFormat]::Png) } finally { $image.Dispose() }
            } finally { $stream.Dispose() }
        } catch {
            $previewPath = $null
        } finally {
            $client.Dispose()
        }
    }
    $candidate | Add-Member -NotePropertyName CurrentPosterPreviewPath -NotePropertyValue $previewPath
}

$strategy = if (-not $candidate) { 'None' } elseif ($candidate.Kind -eq 'Show') { 'PitchShowCovers' } elseif ($affectedSeasonCount -le 1) { 'RepairSingleSeasonMatchingExistingSet' } else { 'PitchCompleteShowAndSeasonSets' }

[pscustomobject]@{
    Library = 'TV Shows'
    Threshold = "${MinimumWidth}x${MinimumHeight}"
    Scanned = $scan.Count
    ProblemCounts = [pscustomobject]@{
        Missing = @($scan | Where-Object Status -eq 'Missing').Count
        CorruptUnreadable = @($scan | Where-Object Status -eq 'Corrupt/unreadable').Count
        LowResolution = @($scan | Where-Object Status -eq 'Low resolution').Count
    }
    PendingApprovalPath = $PendingApprovalPath
    PendingApprovalCount = $pendingApprovals.Count
    SkippedPendingCount = $skippedPendingApprovals.Count
    SkippedPendingApprovals = @($skippedPendingApprovals | Select-Object Kind, ShowTitle, Title, Year, SeasonIndex, ParentRatingKey, RatingKey, Status)
    Candidate = $candidate
    AffectedSeasonCount = $affectedSeasonCount
    Strategy = $strategy
    SeasonPosters = $seasonPosters
} | ConvertTo-Json -Depth 8
