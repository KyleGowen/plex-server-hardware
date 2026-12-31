param(
    [string]$ProjectRoot = "C:\plex-server",
    [string]$ComposeFile = "docker-compose.media.yml",
    [string]$EnvFile = ".env",
    [switch]$SummaryOnly,
    [switch]$JsonSummary
)

$ErrorActionPreference = "Stop"

$secretNamePattern = '(?i)(api[_-]?key|apikey|token|secret|password|passwd|pwd|cookie|session|sid|passkey|announce|tracker|credential|auth)'
$secretValuePattern = '(?i)(X-Plex-Token=)[^&\s]+|([?&](?:apikey|api_key|token|passkey|password|sid)=)[^&\s]+|(Bearer\s+)[A-Za-z0-9._~+\/=-]+'

$script:Results = New-Object System.Collections.Generic.List[object]
$script:DockerArgs = @()

function Redact-Text {
    param([AllowNull()][object]$Value)

    if ($null -eq $Value) { return "" }
    $text = [string]$Value
    $text = [regex]::Replace($text, $secretValuePattern, {
        param($match)
        if ($match.Groups[1].Success) { return $match.Groups[1].Value + "[REDACTED]" }
        if ($match.Groups[2].Success) { return $match.Groups[2].Value + "[REDACTED]" }
        if ($match.Groups[3].Success) { return $match.Groups[3].Value + "[REDACTED]" }
        return "[REDACTED]"
    })
    return $text
}

function Redact-Value {
    param(
        [string]$Name,
        [AllowNull()][object]$Value
    )

    if ($Name -match $secretNamePattern) { return "[REDACTED]" }
    return Redact-Text $Value
}

function Add-Check {
    param(
        [string]$Group,
        [string]$Name,
        [ValidateSet("PASS", "WARN", "FAIL", "SKIP", "INFO")]
        [string]$Status,
        [string]$Detail,
        [object[]]$Evidence = @()
    )

    $evidenceLines = New-Object System.Collections.Generic.List[string]
    foreach ($item in $Evidence) {
        if ($null -eq $item) { continue }
        if ($item -is [array]) {
            foreach ($inner in $item) {
                if ($null -ne $inner) { $evidenceLines.Add((Redact-Text $inner)) }
            }
        } else {
            $evidenceLines.Add((Redact-Text $item))
        }
    }

    $script:Results.Add([pscustomobject]@{
        Group = $Group
        Name = $Name
        Status = $Status
        Detail = Redact-Text $Detail
        Evidence = @($evidenceLines)
    })
}

function ConvertTo-WindowsPathText {
    param([string]$Path)

    if (-not $Path) { return "" }
    return ($Path -replace '/', '\')
}

function Normalize-PathForCompare {
    param([string]$Path)

    return (ConvertTo-WindowsPathText $Path).TrimEnd('\').ToLowerInvariant()
}

function Invoke-Docker {
    param([string[]]$Arguments)

    & docker @script:DockerArgs @Arguments
}

function Format-ContainerRows {
    param([hashtable]$Containers)

    if ($Containers.Count -eq 0) { return @("docker ps -a returned no parseable containers.") }
    return @($Containers.Keys | Sort-Object | ForEach-Object {
        $row = $Containers[$_]
        "$($row.Names): Image=$($row.Image); Status=$($row.Status); Ports=$($row.Ports)"
    })
}

function Get-DriveEvidence {
    param([string]$Path)

    $evidence = New-Object System.Collections.Generic.List[string]
    $windowsPath = ConvertTo-WindowsPathText $Path
    $root = ""
    try {
        $root = [System.IO.Path]::GetPathRoot($windowsPath)
    } catch {}

    $evidence.Add("Configured path: $Path")
    if ($windowsPath -ne $Path) { $evidence.Add("Windows-normalized path: $windowsPath") }
    $evidence.Add("Test-Path result: $(Test-Path -LiteralPath $Path)")

    if ($root -match '^([A-Za-z]):\\$') {
        $driveLetter = $matches[1]
        $drive = Get-PSDrive -Name $driveLetter -ErrorAction SilentlyContinue
        if ($drive) {
            $evidence.Add("Drive $driveLetter`: present; used=$([math]::Round($drive.Used / 1GB, 1))GB; free=$([math]::Round($drive.Free / 1GB, 1))GB")
        } else {
            $evidence.Add("Drive $driveLetter`: not visible to PowerShell in this session.")
        }
    }

    return @($evidence)
}

function Get-PortEvidence {
    param(
        [string]$HostName,
        [int]$Port,
        [string]$EnvName,
        [string]$EnvValue,
        [string]$ContainerName,
        [hashtable]$Containers
    )

    $evidence = New-Object System.Collections.Generic.List[string]
    $evidence.Add("Port source: $EnvName=$EnvValue")
    $evidence.Add("TCP target tested: $HostName`:$Port")
    if ($Containers.ContainsKey($ContainerName)) {
        $row = $Containers[$ContainerName]
        $evidence.Add("Related container: found; Status=$($row.Status); Docker ports=$($row.Ports)")
    } else {
        $evidence.Add("Related container: $ContainerName was not found in docker ps -a output.")
    }

    try {
        $listeners = @(Get-NetTCPConnection -LocalPort $Port -State Listen -ErrorAction SilentlyContinue)
        if ($listeners.Count -gt 0) {
            foreach ($listener in $listeners) {
                $procName = ""
                try {
                    $procName = (Get-Process -Id $listener.OwningProcess -ErrorAction Stop).ProcessName
                } catch {
                    $procName = "unknown"
                }
                $evidence.Add("Local listener: $($listener.LocalAddress):$($listener.LocalPort); PID=$($listener.OwningProcess); Process=$procName")
            }
        } else {
            $evidence.Add("Local listener scan: no LISTEN socket found on port $Port.")
        }
    } catch {
        $evidence.Add("Local listener scan failed: $($_.Exception.Message)")
    }

    return @($evidence)
}

function Read-DotEnv {
    param([string]$Path)

    $values = @{}
    if (-not (Test-Path -LiteralPath $Path)) {
        Add-Check "Project files" ".env file" "FAIL" "Missing env file: $Path"
        return $values
    }

    Add-Check "Project files" ".env file" "PASS" "Found env file: $Path"
    $lineNumber = 0
    foreach ($line in Get-Content -LiteralPath $Path) {
        $lineNumber++
        $trimmed = $line.Trim()
        if (-not $trimmed -or $trimmed.StartsWith("#")) { continue }
        if ($trimmed -notmatch '^\s*([^=]+?)\s*=\s*(.*)\s*$') {
            Add-Check "Project files" ".env line $lineNumber" "WARN" "Could not parse line; value not displayed."
            continue
        }
        $name = $matches[1].Trim()
        $value = $matches[2].Trim().Trim('"').Trim("'")
        $values[$name] = $value
    }

    return $values
}

function Get-EnvValue {
    param(
        [hashtable]$Env,
        [string]$Name,
        [string]$Default = ""
    )

    if ($Env.ContainsKey($Name) -and $Env[$Name]) { return $Env[$Name] }
    return $Default
}

function Test-TcpPort {
    param(
        [string]$HostName,
        [int]$Port,
        [int]$TimeoutMs = 1200
    )

    $client = [System.Net.Sockets.TcpClient]::new()
    try {
        $async = $client.BeginConnect($HostName, $Port, $null, $null)
        if (-not $async.AsyncWaitHandle.WaitOne($TimeoutMs, $false)) { return $false }
        $client.EndConnect($async)
        return $true
    } catch {
        return $false
    } finally {
        $client.Close()
    }
}

function Resolve-ProjectPath {
    param([string]$Path)

    if ([System.IO.Path]::IsPathRooted($Path)) { return $Path }
    return Join-Path $ProjectRoot $Path
}

function Get-ContainerMap {
    $containers = @{}
    try {
        $raw = Invoke-Docker @("ps", "-a", "--format", "{{json .}}") 2>&1
        if ($LASTEXITCODE -ne 0) {
            Add-Check "Docker" "docker ps -a" "FAIL" "Docker command failed." @("Command: docker $($script:DockerArgs -join ' ') ps -a --format '{{json .}}'", "Output:", ($raw -join "`n"))
            return $containers
        }
        foreach ($line in $raw) {
            if (-not $line) { continue }
            $row = $line | ConvertFrom-Json
            $containers[$row.Names] = $row
        }
        Add-Check "Docker" "docker ps -a" "PASS" "Docker responded with $(@($raw).Count) container rows." @(
            "Command: docker $($script:DockerArgs -join ' ') ps -a --format '{{json .}}'",
            "Visible containers:",
            (Format-ContainerRows $containers)
        )
    } catch {
        Add-Check "Docker" "docker ps -a" "FAIL" $_.Exception.Message @("Command attempted: docker $($script:DockerArgs -join ' ') ps -a --format '{{json .}}'")
    }
    return $containers
}

function Test-PathDetail {
    param(
        [string]$Group,
        [string]$Name,
        [string]$Path,
        [bool]$Required = $true
    )

    if (-not $Path) {
        $status = if ($Required) { "FAIL" } else { "SKIP" }
        Add-Check $Group $Name $status "Path is not configured." @("No configured value was available for this path check.")
        return
    }

    $exists = Test-Path -LiteralPath $Path
    if (-not $exists) {
        $status = if ($Required) { "FAIL" } else { "WARN" }
        Add-Check $Group $Name $status "Missing path: $Path" (Get-DriveEvidence $Path)
        return
    }

    $item = Get-Item -LiteralPath $Path
    $root = [System.IO.Path]::GetPathRoot($item.FullName)
    $driveNote = ""
    if ($root -match '^([A-Za-z]):\\$') {
        $drive = Get-PSDrive -Name $matches[1] -ErrorAction SilentlyContinue
        if ($drive) {
            $freeGb = [math]::Round($drive.Free / 1GB, 1)
            $usedGb = [math]::Round($drive.Used / 1GB, 1)
            $driveNote = " Drive $($drive.Name): used ${usedGb}GB, free ${freeGb}GB."
        }
    }

    Add-Check $Group $Name "PASS" "Exists: $($item.FullName).$driveNote" (Get-DriveEvidence $Path)
}

$ProjectRoot = (Resolve-Path -LiteralPath $ProjectRoot).Path
$composePath = Resolve-ProjectPath $ComposeFile
$envPath = Resolve-ProjectPath $EnvFile
$dockerConfigPath = Join-Path $ProjectRoot ".docker-cli"

if (Test-Path -LiteralPath $dockerConfigPath) {
    $script:DockerArgs = @("--config", $dockerConfigPath)
}

Add-Check "Run context" "Timestamp" "INFO" (Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz")
Add-Check "Run context" "Project root" "INFO" $ProjectRoot
Add-Check "Run context" "Computer" "INFO" $env:COMPUTERNAME
if ($script:DockerArgs.Count -gt 0) {
    Add-Check "Run context" "Docker CLI config" "INFO" "Using project Docker CLI config: $dockerConfigPath"
} else {
    Add-Check "Run context" "Docker CLI config" "INFO" "Using default Docker CLI config; no project .docker-cli folder found."
}

$driveInventory = @(Get-PSDrive -PSProvider FileSystem | Sort-Object Name | ForEach-Object {
    "$($_.Name): Root=$($_.Root); Used=$([math]::Round($_.Used / 1GB, 1))GB; Free=$([math]::Round($_.Free / 1GB, 1))GB"
})
Add-Check "Run context" "Visible Windows drives" "INFO" "PowerShell currently sees $($driveInventory.Count) filesystem drive(s)." $driveInventory

if (Test-Path -LiteralPath $composePath) {
    $composeServices = @(Select-String -Path $composePath -Pattern '^\s{2}([a-zA-Z0-9_-]+):\s*$' | ForEach-Object { $_.Matches[0].Groups[1].Value })
    Add-Check "Project files" "Compose file" "PASS" "Found compose file: $composePath" @(
        "Compose path: $composePath",
        "Services declared: $($composeServices -join ', ')"
    )
} else {
    Add-Check "Project files" "Compose file" "FAIL" "Missing compose file: $composePath" @("Resolved compose path: $composePath")
}

$envValues = Read-DotEnv $envPath
foreach ($requiredName in @(
    "MEDIA_STACK_CONFIG",
    "DOWNLOADS_ROOT",
    "MOVIES_1_ROOT",
    "MOVIES_2_ROOT",
    "MOVIES_3_ROOT",
    "TV_1_ROOT",
    "TV_2_ROOT",
    "TV_3_ROOT",
    "SONARR_PORT",
    "RADARR_PORT",
    "PROWLARR_PORT",
    "BAZARR_PORT",
    "TAUTULLI_PORT",
    "UPTIME_KUMA_PORT",
    "HOMARR_PORT",
    "HOMARR_SECRET_ENCRYPTION_KEY",
    "QBITTORRENT_WEBUI_PORT",
    "QBITTORRENT_TORRENT_PORT"
)) {
    if ($envValues.ContainsKey($requiredName) -and $envValues[$requiredName]) {
        Add-Check "Environment" $requiredName "PASS" ("Configured as " + (Redact-Value $requiredName $envValues[$requiredName])) @(
            "Source file: $envPath",
            "Variable present: true",
            "Raw value after redaction/normalization for display: $(Redact-Value $requiredName $envValues[$requiredName])"
        )
    } else {
        Add-Check "Environment" $requiredName "FAIL" "Required variable is missing or empty." @(
            "Source file: $envPath",
            "Variable present: $($envValues.ContainsKey($requiredName))"
        )
    }
}

$containerMap = Get-ContainerMap
$expectedRunning = @(
    "sonarr",
    "radarr",
    "prowlarr",
    "bazarr",
    "tautulli",
    "uptime-kuma",
    "unpackerr"
)

foreach ($name in $expectedRunning) {
    if (-not $containerMap.ContainsKey($name)) {
        Add-Check "Expected containers" $name "FAIL" "Container was not found by docker ps -a." @(
            "Expected container name: $name",
            "Visible container names: $(($containerMap.Keys | Sort-Object) -join ', ')",
            "Full visible container rows:",
            (Format-ContainerRows $containerMap)
        )
        continue
    }

    $row = $containerMap[$name]
    $status = [string]$row.Status
    $state = if ($status -match '^(Up)\b') { "PASS" } else { "FAIL" }
    Add-Check "Expected containers" $name $state "Image=$($row.Image); Status=$status; Ports=$($row.Ports)" @(
        "Matched docker ps row: Name=$($row.Names); Image=$($row.Image); Status=$status; Ports=$($row.Ports); ID=$($row.ID)"
    )
}

if ($containerMap.ContainsKey("homarr")) {
    $homarr = $containerMap["homarr"]
    $homarrStatus = if ([string]$homarr.Status -match '^Up\b') { "WARN" } else { "INFO" }
    Add-Check "Optional containers" "homarr" $homarrStatus "Homarr is disabled by default. Status=$($homarr.Status)." @(
        "Only start the homarr profile when the dashboard is requested."
    )
}

if ($containerMap.ContainsKey("jackett")) {
    $jackett = $containerMap["jackett"]
    $jackettStatus = if ([string]$jackett.Status -match '^Up\b') { "WARN" } else { "INFO" }
    Add-Check "Optional containers" "jackett" $jackettStatus "Jackett exists with Status=$($jackett.Status). It should only run when the legacy-jackett profile is intentional." @(
        "Matched docker ps row: Name=$($jackett.Names); Image=$($jackett.Image); Status=$($jackett.Status); Ports=$($jackett.Ports)"
    )
} else {
    Add-Check "Optional containers" "jackett" "PASS" "Not present/running, consistent with keeping Jackett disabled unless legacy-jackett is intentionally used." @(
        "Visible container names: $(($containerMap.Keys | Sort-Object) -join ', ')",
        "Compose service has profile legacy-jackett, so absence is expected unless intentionally enabled."
    )
}

$hostIp = Get-EnvValue $envValues "WEBUI_HOST_IP" "127.0.0.1"
if ($hostIp -eq "0.0.0.0") { $testHost = "127.0.0.1" } else { $testHost = $hostIp }

$servicePorts = @(
    @{ Name = "Sonarr Web UI"; Env = "SONARR_PORT"; Default = "8989"; Container = "sonarr"; Required = $true },
    @{ Name = "Radarr Web UI"; Env = "RADARR_PORT"; Default = "7878"; Container = "radarr"; Required = $true },
    @{ Name = "Prowlarr Web UI"; Env = "PROWLARR_PORT"; Default = "9696"; Container = "prowlarr"; Required = $true },
    @{ Name = "Bazarr Web UI"; Env = "BAZARR_PORT"; Default = "6767"; Container = "bazarr"; Required = $true },
    @{ Name = "Tautulli Web UI"; Env = "TAUTULLI_PORT"; Default = "8181"; Container = "tautulli"; Required = $true },
    @{ Name = "Uptime Kuma Web UI"; Env = "UPTIME_KUMA_PORT"; Default = "3001"; Container = "uptime-kuma"; Required = $true },
    @{ Name = "Homarr Web UI"; Env = "HOMARR_PORT"; Default = "7575"; Container = "homarr"; Required = $false },
    @{ Name = "qBittorrent Web UI"; Env = "QBITTORRENT_WEBUI_PORT"; Default = "8080"; Container = "native-qbittorrent"; Required = $true },
    @{ Name = "qBittorrent torrent TCP"; Env = "QBITTORRENT_TORRENT_PORT"; Default = "6881"; Container = "native-qbittorrent"; Required = $true },
    @{ Name = "Jackett Web UI"; Env = "JACKETT_PORT"; Default = "9117"; Container = "jackett"; Required = $false }
)

foreach ($entry in $servicePorts) {
    $portText = Get-EnvValue $envValues $entry.Env $entry.Default
    $port = 0
    if (-not [int]::TryParse($portText, [ref]$port)) {
        Add-Check "Service ports" $entry.Name "FAIL" "$($entry.Env) is not a valid integer: $portText" @(
            "Port source: $($entry.Env)=$portText",
            "Related container: $($entry.Container)"
        )
        continue
    }

    $containerRunning = $containerMap.ContainsKey($entry.Container) -and ([string]$containerMap[$entry.Container].Status -match '^Up\b')
    if (-not $containerRunning -and -not $entry.Required) {
        Add-Check "Service ports" $entry.Name "SKIP" "Optional container $($entry.Container) is not running; skipped port $testHost`:$port." (Get-PortEvidence $testHost $port $entry.Env $portText $entry.Container $containerMap)
        continue
    }

    $open = Test-TcpPort $testHost $port
    if ($open) {
        Add-Check "Service ports" $entry.Name "PASS" "TCP connect succeeded at $testHost`:$port." (Get-PortEvidence $testHost $port $entry.Env $portText $entry.Container $containerMap)
    } else {
        $status = if ($entry.Required) { "FAIL" } else { "WARN" }
        Add-Check "Service ports" $entry.Name $status "TCP connect failed at $testHost`:$port." (Get-PortEvidence $testHost $port $entry.Env $portText $entry.Container $containerMap)
    }
}

$configRoot = Get-EnvValue $envValues "MEDIA_STACK_CONFIG" "C:\media-stack\config"
Test-PathDetail "Config folders" "Config root" $configRoot $true
foreach ($service in @("sonarr", "radarr", "prowlarr", "bazarr", "tautulli", "uptime-kuma", "homarr", "unpackerr")) {
    Test-PathDetail "Config folders" "$service config" (Join-Path $configRoot $service) $true
}
Test-PathDetail "Config folders" "jackett config (optional)" (Join-Path $configRoot "jackett") $false
Test-PathDetail "Config folders" "native qBittorrent config" (Join-Path $env:APPDATA "qBittorrent") $true

$windowsPathChecks = @(
    @{ Name = "Downloads root"; Env = "DOWNLOADS_ROOT"; Required = $true },
    @{ Name = "Movies root 1"; Env = "MOVIES_1_ROOT"; Required = $true },
    @{ Name = "Movies root 2"; Env = "MOVIES_2_ROOT"; Required = $true },
    @{ Name = "Movies root 3"; Env = "MOVIES_3_ROOT"; Required = $true },
    @{ Name = "TV root 1"; Env = "TV_1_ROOT"; Required = $true },
    @{ Name = "TV root 2"; Env = "TV_2_ROOT"; Required = $true },
    @{ Name = "TV root 3"; Env = "TV_3_ROOT"; Required = $true }
)

foreach ($pathCheck in $windowsPathChecks) {
    $pathValue = Get-EnvValue $envValues $pathCheck.Env ""
    Test-PathDetail "Windows paths" "$($pathCheck.Name) ($($pathCheck.Env))" $pathValue ([bool]$pathCheck.Required)
}

$downloadsRoot = Get-EnvValue $envValues "DOWNLOADS_ROOT" ""
if ($downloadsRoot) {
    if ((Normalize-PathForCompare $downloadsRoot) -eq (Normalize-PathForCompare "I:\torrentfiles")) {
        Add-Check "Windows paths" "Expected qBittorrent host path" "PASS" "DOWNLOADS_ROOT is $(ConvertTo-WindowsPathText $downloadsRoot)." @(
            "Configured DOWNLOADS_ROOT: $downloadsRoot",
            "Windows-normalized DOWNLOADS_ROOT: $(ConvertTo-WindowsPathText $downloadsRoot)",
            "Expected normalized path: I:\torrentfiles"
        )
    } else {
        Add-Check "Windows paths" "Expected qBittorrent host path" "WARN" "DOWNLOADS_ROOT is $downloadsRoot; operational notes expect I:\torrentfiles." @(
            "Configured DOWNLOADS_ROOT: $downloadsRoot",
            "Windows-normalized DOWNLOADS_ROOT: $(ConvertTo-WindowsPathText $downloadsRoot)",
            "Expected normalized path: I:\torrentfiles"
        )
    }
}

foreach ($downloadContainer in @("sonarr", "radarr", "unpackerr")) {
if ($containerMap.ContainsKey($downloadContainer) -and ([string]$containerMap[$downloadContainer].Status -match '^Up\b')) {
    try {
        $dfCommand = "docker $($script:DockerArgs -join ' ') exec $downloadContainer sh -c `"df -P -B1 /downloads | tail -n 1`""
        $dfRaw = Invoke-Docker @("exec", $downloadContainer, "sh", "-c", "df -P -B1 /downloads | tail -n 1") 2>&1
        if ($LASTEXITCODE -eq 0 -and $dfRaw) {
            $parts = ([string]$dfRaw).Trim() -split '\s+'
            if ($parts.Count -ge 6) {
                $sizeBytes = [int64]$parts[1]
                $usedBytes = [int64]$parts[2]
                $availableBytes = [int64]$parts[3]
                $capacityNote = "Filesystem=$($parts[0]); Size=$([math]::Round($sizeBytes / 1GB, 1))GB; Used=$([math]::Round($usedBytes / 1GB, 1))GB; Available=$([math]::Round($availableBytes / 1GB, 1))GB; Mount=$($parts[5])"
                if ($sizeBytes -lt 100GB) {
                    Add-Check "Container /downloads mount" "$downloadContainer df capacity" "FAIL" "$capacityNote. This looks like the tiny/full placeholder filesystem failure mode, not the media drive." @(
                        "Command: $dfCommand",
                        "Raw df row: $dfRaw",
                        "Threshold: size must be at least 100GB to look like the expected media-drive mount."
                    )
                } else {
                    Add-Check "Container /downloads mount" "$downloadContainer df capacity" "PASS" $capacityNote @(
                        "Command: $dfCommand",
                        "Raw df row: $dfRaw",
                        "Threshold: size must be at least 100GB to look like the expected media-drive mount."
                    )
                }
            } else {
                Add-Check "Container /downloads mount" "$downloadContainer df capacity" "WARN" "Unexpected df output: $dfRaw" @("Command: $dfCommand", "Raw df output: $dfRaw")
            }
        } else {
            Add-Check "Container /downloads mount" "$downloadContainer df capacity" "FAIL" "df command failed or returned no output." @("Command: $dfCommand", "Raw output:", ($dfRaw -join "`n"))
        }
    } catch {
        Add-Check "Container /downloads mount" "$downloadContainer df capacity" "FAIL" $_.Exception.Message @("Command attempted: docker $($script:DockerArgs -join ' ') exec $downloadContainer sh -c `"df -P -B1 /downloads | tail -n 1`"")
    }

    try {
        $writableCommand = "docker $($script:DockerArgs -join ' ') exec $downloadContainer sh -c `"test -d /downloads && test -w /downloads && echo writable || echo not_writable`""
        $writableRaw = Invoke-Docker @("exec", $downloadContainer, "sh", "-c", "test -d /downloads && test -w /downloads && echo writable || echo not_writable") 2>&1
        if ($LASTEXITCODE -eq 0 -and ([string]$writableRaw).Trim() -eq "writable") {
            Add-Check "Container /downloads mount" "$downloadContainer write permission" "PASS" "/downloads exists and is writable from inside $downloadContainer." @("Command: $writableCommand", "Raw result: $writableRaw")
        } else {
            Add-Check "Container /downloads mount" "$downloadContainer write permission" "FAIL" "Result: $writableRaw" @("Command: $writableCommand", "Raw result: $writableRaw")
        }
    } catch {
        Add-Check "Container /downloads mount" "$downloadContainer write permission" "FAIL" $_.Exception.Message @("Command attempted: docker $($script:DockerArgs -join ' ') exec $downloadContainer sh -c `"test -d /downloads && test -w /downloads && echo writable || echo not_writable`"")
    }
} else {
    Add-Check "Container /downloads mount" "$downloadContainer checks" "SKIP" "$downloadContainer container is not running." @(
        "$downloadContainer present in docker ps -a: $($containerMap.ContainsKey($downloadContainer))",
        "Visible container names: $(($containerMap.Keys | Sort-Object) -join ', ')",
        "Skipped commands: df -P -B1 /downloads; test -d /downloads"
    )
}
}

$tvMountChecks = @(
    @{ Container = "sonarr"; Mount = "/tv/tv1"; Name = "TV root 1" },
    @{ Container = "sonarr"; Mount = "/tv/tv2"; Name = "TV root 2" },
    @{ Container = "sonarr"; Mount = "/tv/tv3"; Name = "TV root 3" },
    @{ Container = "bazarr"; Mount = "/tv/tv1"; Name = "TV root 1" },
    @{ Container = "bazarr"; Mount = "/tv/tv2"; Name = "TV root 2" },
    @{ Container = "bazarr"; Mount = "/tv/tv3"; Name = "TV root 3" }
)

foreach ($mountCheck in $tvMountChecks) {
    $container = $mountCheck.Container
    $mount = $mountCheck.Mount
    $checkName = "$container $($mountCheck.Name) $mount"
    if ($containerMap.ContainsKey($container) -and ([string]$containerMap[$container].Status -match '^Up\b')) {
        try {
            $dfCommand = "docker $($script:DockerArgs -join ' ') exec $container sh -c `"df -P -B1 $mount | tail -n 1`""
            $dfRaw = Invoke-Docker @("exec", $container, "sh", "-c", "df -P -B1 $mount | tail -n 1") 2>&1
            if ($LASTEXITCODE -eq 0 -and $dfRaw) {
                $parts = ([string]$dfRaw).Trim() -split '\s+'
                if ($parts.Count -ge 6) {
                    $sizeBytes = [int64]$parts[1]
                    $availableBytes = [int64]$parts[3]
                    $capacityNote = "Filesystem=$($parts[0]); Size=$([math]::Round($sizeBytes / 1GB, 1))GB; Available=$([math]::Round($availableBytes / 1GB, 1))GB; Mount=$($parts[5])"
                    if ($sizeBytes -lt 100GB) {
                        Add-Check "Container TV mounts" $checkName "FAIL" "$capacityNote. This looks like a tiny placeholder filesystem, not a TV media drive." @(
                            "Command: $dfCommand",
                            "Raw df row: $dfRaw",
                            "Threshold: size must be at least 100GB to look like the expected TV media-drive mount."
                        )
                    } else {
                        Add-Check "Container TV mounts" $checkName "PASS" $capacityNote @(
                            "Command: $dfCommand",
                            "Raw df row: $dfRaw",
                            "Threshold: size must be at least 100GB to look like the expected TV media-drive mount."
                        )
                    }
                } else {
                    Add-Check "Container TV mounts" $checkName "WARN" "Unexpected df output: $dfRaw" @("Command: $dfCommand", "Raw df output: $dfRaw")
                }
            } else {
                Add-Check "Container TV mounts" $checkName "FAIL" "df command failed or returned no output." @("Command: $dfCommand", "Raw output:", ($dfRaw -join "`n"))
            }
        } catch {
            Add-Check "Container TV mounts" $checkName "FAIL" $_.Exception.Message @("Command attempted: docker $($script:DockerArgs -join ' ') exec $container sh -c `"df -P -B1 $mount | tail -n 1`"")
        }
    } else {
        Add-Check "Container TV mounts" $checkName "SKIP" "$container container is not running." @(
            "$container present in docker ps -a: $($containerMap.ContainsKey($container))",
            "Visible container names: $(($containerMap.Keys | Sort-Object) -join ', ')",
            "Skipped command: df -P -B1 $mount"
        )
    }
}

$groups = $script:Results | Group-Object Group
$counts = $script:Results | Group-Object Status | Sort-Object Name

if ($JsonSummary) {
    [pscustomobject]@{
        ok = -not [bool]@($script:Results | Where-Object { $_.Status -eq "FAIL" })
        generated = (Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz")
        projectRoot = $ProjectRoot
        counts = [ordered]@{}
        notable = @($script:Results |
            Where-Object { $_.Status -in @("FAIL", "WARN") } |
            Select-Object Status, Group, Name, Detail)
    } | ForEach-Object {
        foreach ($count in $counts) {
            $_.counts[$count.Name] = $count.Count
        }
        $_
    } | ConvertTo-Json -Depth 5 -Compress
    exit 0
}

Write-Output "# Plex Stack Health Check"
Write-Output ""
Write-Output "Project root: $ProjectRoot"
Write-Output "Generated: $(Get-Date -Format "yyyy-MM-dd HH:mm:ss zzz")"
Write-Output ""
Write-Output "## Summary"
foreach ($count in $counts) {
    Write-Output "- $($count.Name): $($count.Count)"
}

if ($SummaryOnly) {
    $notable = @($script:Results | Where-Object { $_.Status -in @("FAIL", "WARN") })
    Write-Output ""
    Write-Output "## Notable Checks"
    if ($notable.Count -eq 0) {
        Write-Output "- No FAIL or WARN checks."
    } else {
        foreach ($check in $notable) {
            Write-Output "- [$($check.Status)] $($check.Group) / $($check.Name): $($check.Detail)"
        }
    }
    exit 0
}

foreach ($group in $groups) {
    Write-Output ""
    Write-Output "## $($group.Name)"
    foreach ($check in $group.Group) {
        Write-Output "- [$($check.Status)] $($check.Name): $($check.Detail)"
        if ($check.Evidence.Count -gt 0) {
            Write-Output "  Evidence:"
            foreach ($evidenceLine in $check.Evidence) {
                if ($null -eq $evidenceLine -or [string]$evidenceLine -eq "") { continue }
                $splitLines = ([string]$evidenceLine) -split "`r?`n"
                foreach ($splitLine in $splitLines) {
                    if ($splitLine -ne "") {
                        Write-Output "  - $splitLine"
                    }
                }
            }
        }
    }
}
