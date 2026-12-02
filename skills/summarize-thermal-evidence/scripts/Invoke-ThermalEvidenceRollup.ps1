param(
    [string]$ProjectRoot = "C:\plex-server",
    [switch]$Prepare,
    [switch]$DeleteProcessed,
    [string]$ExpectedCommit,
    [int]$MinimumAgeMinutes = 15,
    [switch]$Json
)

$ErrorActionPreference = "Stop"

if ($Prepare -and $DeleteProcessed) { throw "Choose either -Prepare or -DeleteProcessed." }
if (-not $Prepare -and -not $DeleteProcessed) { $Prepare = $true }

$thermalRoot = Join-Path $ProjectRoot "docs\crash_logs\thermal"
$summaryPath = Join-Path $ProjectRoot "docs\thermal_evidence_summary_2026-10-02_through_2026-11-17.md"
$stableBefore = (Get-Date).AddMinutes(-$MinimumAgeMinutes)
$baselineCaptureDate = [datetime]"2026-11-17"
$markerPattern = '<!-- thermal-evidence-file:v1 name="([^"]+)" sha256="([A-Fa-f0-9]{64})" jsonl="([^"]*)" jsonl_length="(\d+)" jsonl_mtime_utc="([^"]*)" -->'

if (-not (Test-Path -LiteralPath $thermalRoot)) { throw "Thermal log root not found: $thermalRoot" }
if (-not (Test-Path -LiteralPath $summaryPath)) { throw "Thermal summary not found: $summaryPath" }

function Get-ProcessedMarkers {
    $markers = @{}
    $text = Get-Content -Raw -LiteralPath $summaryPath
    foreach ($match in [regex]::Matches($text, $markerPattern)) {
        $markers[$match.Groups[1].Value] = [pscustomobject]@{
            Name = $match.Groups[1].Value
            Sha256 = $match.Groups[2].Value.ToUpperInvariant()
            Jsonl = $match.Groups[3].Value
            JsonlLength = [int64]$match.Groups[4].Value
            JsonlMtimeUtc = $match.Groups[5].Value
        }
    }
    return $markers
}

function Assert-PathInsideThermalRoot([string]$Path) {
    $root = [System.IO.Path]::GetFullPath($thermalRoot).TrimEnd('\') + '\'
    $full = [System.IO.Path]::GetFullPath($Path)
    if (-not $full.StartsWith($root, [System.StringComparison]::OrdinalIgnoreCase)) {
        throw "Refusing path outside thermal root: $full"
    }
    return $full
}

function Invoke-Git([string[]]$Arguments) {
    $output = & git -C $ProjectRoot @Arguments 2>&1 | Out-String
    if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') failed: $($output.Trim())" }
    return $output.Trim()
}

if ($DeleteProcessed) {
    if ($ExpectedCommit -notmatch '^[A-Fa-f0-9]{40}$') { throw "-ExpectedCommit must be a full 40-character commit SHA." }
    $branch = Invoke-Git -Arguments @("branch", "--show-current")
    if ($branch -ne "main") { throw "Deletion requires the main branch; current branch is $branch." }
    $summaryStatus = Invoke-Git -Arguments @("status", "--porcelain", "--", "docs/thermal_evidence_summary_2026-10-02_through_2026-11-17.md")
    if ($summaryStatus) { throw "Deletion requires a clean committed thermal summary." }
    $head = Invoke-Git -Arguments @("rev-parse", "HEAD")
    if ($head -ne $ExpectedCommit) { throw "Local HEAD does not match -ExpectedCommit." }
    $remoteLine = Invoke-Git -Arguments @("ls-remote", "origin", "refs/heads/main")
    $remoteHead = ($remoteLine -split '\s+')[0]
    if ($remoteHead -ne $ExpectedCommit) { throw "origin/main does not match -ExpectedCommit." }

    $markers = Get-ProcessedMarkers
    $deleted = @()
    $skipped = @()
    foreach ($marker in $markers.Values) {
        if ($marker.Name -notmatch '^libre-sensors-.+\.csv$') { continue }
        $csvPath = Join-Path $thermalRoot $marker.Name
        if (-not (Test-Path -LiteralPath $csvPath)) { continue }
        $csv = Get-Item -LiteralPath (Assert-PathInsideThermalRoot $csvPath)
        if ($csv.LastWriteTime -gt $stableBefore) {
            $skipped += [pscustomobject]@{ file = $csv.Name; reason = "active_or_recent" }
            continue
        }
        $hash = (Get-FileHash -LiteralPath $csv.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
        if ($hash -ne $marker.Sha256) {
            $skipped += [pscustomobject]@{ file = $csv.Name; reason = "csv_hash_mismatch" }
            continue
        }

        $jsonl = $null
        if ($marker.Jsonl) {
            $jsonlPath = Join-Path $thermalRoot $marker.Jsonl
            if (Test-Path -LiteralPath $jsonlPath) {
                $jsonl = Get-Item -LiteralPath (Assert-PathInsideThermalRoot $jsonlPath)
                $mtime = $jsonl.LastWriteTimeUtc.ToString("o")
                if ($jsonl.LastWriteTime -gt $stableBefore -or $jsonl.Length -ne $marker.JsonlLength -or $mtime -ne $marker.JsonlMtimeUtc) {
                    $skipped += [pscustomobject]@{ file = $csv.Name; reason = "jsonl_changed_or_active" }
                    continue
                }
            }
        }

        $csvBytes = $csv.Length
        Remove-Item -LiteralPath $csv.FullName -Force
        $deleted += [pscustomobject]@{ file = $csv.Name; bytes = $csvBytes }
        if ($jsonl) {
            $jsonlBytes = $jsonl.Length
            Remove-Item -LiteralPath $jsonl.FullName -Force
            $deleted += [pscustomobject]@{ file = $jsonl.Name; bytes = $jsonlBytes }
        }
    }

    $result = [pscustomobject][ordered]@{
        mode = "delete-processed"
        expected_commit = $ExpectedCommit
        deleted_file_count = $deleted.Count
        deleted_bytes = [int64](($deleted | Measure-Object bytes -Sum).Sum)
        deleted = $deleted
        skipped = $skipped
    }
    if ($Json) { $result | ConvertTo-Json -Depth 6 -Compress } else { $result }
    exit 0
}

if (-not ("ThermalRollupAnalyzer" -as [type])) {
    Add-Type -Language CSharp -TypeDefinition @'
using System;
using System.IO;
using System.Collections.Generic;
using System.Globalization;
using System.Linq;

public sealed class RollupStat {
  public RollupStat() { Min = double.MaxValue; Max = double.MinValue; }
  public string Key { get; set; }
  public long Count { get; set; }
  public double Min { get; set; }
  public double Max { get; set; }
  public double Sum { get; set; }
  public string MaxTimestamp { get; set; }
  public long Ge60 { get; set; }
  public long Ge80 { get; set; }
  public long Ge90 { get; set; }
  public double Average { get { return Count == 0 ? 0 : Sum / Count; } }
  public void Add(double value, string timestamp) {
    Count++; Sum += value;
    if (value < Min) Min = value;
    if (value > Max) { Max = value; MaxTimestamp = timestamp; }
    if (value >= 60) Ge60++;
    if (value >= 80) Ge80++;
    if (value >= 90) Ge90++;
  }
}
public sealed class RollupFile {
  public string File { get; set; }
  public string Session { get; set; }
  public string Start { get; set; }
  public string End { get; set; }
  public long RelevantRows { get; set; }
}
public sealed class RollupSession {
  public string Session { get; set; }
  public string Start { get; set; }
  public string End { get; set; }
}
public sealed class RollupResult {
  public RollupFile[] Files { get; set; }
  public RollupSession[] Sessions { get; set; }
  public RollupStat[] Stats { get; set; }
}
public static class ThermalRollupAnalyzer {
  static RollupStat Get(Dictionary<string,RollupStat> stats, string key) {
    RollupStat value;
    if (!stats.TryGetValue(key, out value)) { value = new RollupStat { Key = key }; stats[key] = value; }
    return value;
  }
  public static RollupResult Analyze(string[] paths) {
    var stats = new Dictionary<string,RollupStat>();
    var files = new List<RollupFile>();
    var sessions = new Dictionary<string,RollupSession>();
    var separator = new string[] { "\",\"" };
    foreach (var path in paths) {
      var name = Path.GetFileName(path);
      var nameParts = name.Split('-');
      var sessionId = nameParts.Length >= 5 ? nameParts[4].Replace(".csv", "") : "unknown";
      string first = null, last = null, cpuTimestamp = null;
      double cpuMaximum = double.MinValue;
      long relevantRows = 0;
      using (var reader = new StreamReader(path)) {
        reader.ReadLine();
        string line;
        while ((line = reader.ReadLine()) != null) {
          bool temperature = line.IndexOf("\",\"Temperature\",\"", StringComparison.Ordinal) >= 0;
          bool cpuLoad = line.IndexOf("\"Load\",\"CPU Total\"", StringComparison.Ordinal) >= 0;
          bool gpuLoad = line.IndexOf("\"Load\",\"GPU Core\"", StringComparison.Ordinal) >= 0;
          bool cpuPower = line.IndexOf("\"Power\",\"CPU Package\"", StringComparison.Ordinal) >= 0 && line.IndexOf("\"CpuCoreTemp\"", StringComparison.Ordinal) >= 0;
          bool gpuFan = line.IndexOf("\"Fan\",\"GPU Fan\"", StringComparison.Ordinal) >= 0;
          if (!(temperature || cpuLoad || gpuLoad || cpuPower || gpuFan)) continue;
          var fields = line.Split(separator, StringSplitOptions.None);
          if (fields.Length != 7) continue;
          var timestamp = fields[0].Length > 0 && fields[0][0] == '\"' ? fields[0].Substring(1) : fields[0];
          double number;
          if (!double.TryParse(fields[5], NumberStyles.Float, CultureInfo.InvariantCulture, out number)) continue;
          var hardware = fields[1]; var hardwareName = fields[2]; var sensor = fields[4];
          if (first == null) first = timestamp;
          last = timestamp; relevantRows++;
          if (temperature && hardware == "CpuCoreTemp" && sensor.StartsWith("CPU Core #", StringComparison.Ordinal)) {
            if (cpuTimestamp != null && timestamp != cpuTimestamp) {
              Get(stats, "CPU hottest core C").Add(cpuMaximum, cpuTimestamp);
              cpuMaximum = double.MinValue;
            }
            cpuTimestamp = timestamp;
            if (number > cpuMaximum) cpuMaximum = number;
          } else if (temperature && hardware.StartsWith("Gpu", StringComparison.Ordinal) && sensor == "GPU Core") Get(stats, "GPU core C").Add(number, timestamp);
          else if (temperature && hardware.StartsWith("Gpu", StringComparison.Ordinal) && sensor.IndexOf("Hot Spot", StringComparison.Ordinal) >= 0) Get(stats, "GPU hotspot C").Add(number, timestamp);
          else if (temperature && hardware == "Smartctl") Get(stats, "Drive C | " + hardwareName).Add(number, timestamp);
          else if (cpuLoad && hardware == "Cpu") Get(stats, "CPU total load %").Add(number, timestamp);
          else if (gpuLoad && hardware.StartsWith("Gpu", StringComparison.Ordinal)) Get(stats, "GPU core load %").Add(number, timestamp);
          else if (cpuPower && hardware == "CpuCoreTemp") Get(stats, "CPU package power W").Add(number, timestamp);
          else if (gpuFan && hardware.StartsWith("Gpu", StringComparison.Ordinal)) Get(stats, "GPU fan RPM").Add(number, timestamp);
        }
      }
      if (cpuTimestamp != null) Get(stats, "CPU hottest core C").Add(cpuMaximum, cpuTimestamp);
      if (first != null) {
        files.Add(new RollupFile { File=name, Session=sessionId, Start=first, End=last, RelevantRows=relevantRows });
        RollupSession session;
        if (!sessions.TryGetValue(sessionId, out session)) { session = new RollupSession { Session=sessionId, Start=first, End=last }; sessions[sessionId]=session; }
        if (String.CompareOrdinal(first,session.Start) < 0) session.Start=first;
        if (String.CompareOrdinal(last,session.End) > 0) session.End=last;
      }
    }
    return new RollupResult { Files=files.ToArray(), Sessions=sessions.Values.OrderBy(x=>x.Start).ToArray(), Stats=stats.Values.OrderBy(x=>x.Key).ToArray() };
  }
}
'@
}

$markers = Get-ProcessedMarkers
$allCsv = @(Get-ChildItem -LiteralPath $thermalRoot -Filter "libre-sensors-*.csv" -File | Sort-Object Name)
$active = @($allCsv | Where-Object { $_.LastWriteTime -gt $stableBefore })
$preBaseline = @($allCsv | Where-Object {
    $_.Name -match '^libre-sensors-(\d{8})-' -and
    [datetime]::ParseExact($matches[1], 'yyyyMMdd', [Globalization.CultureInfo]::InvariantCulture) -le $baselineCaptureDate -and
    -not $markers.ContainsKey($_.Name)
})
$eligible = @()
foreach ($csv in $allCsv) {
    if ($csv.LastWriteTime -gt $stableBefore -or $markers.ContainsKey($csv.Name)) { continue }
    if ($csv.Name -match '^libre-sensors-(\d{8})-' -and [datetime]::ParseExact($matches[1], 'yyyyMMdd', [Globalization.CultureInfo]::InvariantCulture) -le $baselineCaptureDate) { continue }
    $jsonlPath = [System.IO.Path]::ChangeExtension($csv.FullName, ".jsonl")
    if (Test-Path -LiteralPath $jsonlPath) {
        $jsonlItem = Get-Item -LiteralPath $jsonlPath
        if ($jsonlItem.LastWriteTime -gt $stableBefore) { continue }
    }
    $eligible += $csv
}

$analyzable = @($eligible | Where-Object { $_.Length -gt 100 })
$analysis = if ($analyzable.Count) { [ThermalRollupAnalyzer]::Analyze([string[]]$analyzable.FullName) } else { [pscustomobject]@{ Files=@(); Sessions=@(); Stats=@() } }
$fileRecords = @()
foreach ($csv in $eligible) {
    $jsonlPath = [System.IO.Path]::ChangeExtension($csv.FullName, ".jsonl")
    $jsonl = if (Test-Path -LiteralPath $jsonlPath) { Get-Item -LiteralPath $jsonlPath } else { $null }
    $fileRecords += [pscustomobject][ordered]@{
        name = $csv.Name
        sha256 = (Get-FileHash -LiteralPath $csv.FullName -Algorithm SHA256).Hash.ToUpperInvariant()
        csv_bytes = $csv.Length
        jsonl = if ($jsonl) { $jsonl.Name } else { "" }
        jsonl_bytes = if ($jsonl) { $jsonl.Length } else { 0 }
        jsonl_mtime_utc = if ($jsonl) { $jsonl.LastWriteTimeUtc.ToString("o") } else { "" }
    }
}

$lines = [System.Collections.Generic.List[string]]::new()
if ($eligible.Count) {
    $date = Get-Date -Format "yyyy-MM-dd"
    $totalBytes = [int64](($fileRecords | ForEach-Object { $_.csv_bytes + $_.jsonl_bytes } | Measure-Object -Sum).Sum)
    $lines.Add("")
    $lines.Add("## Biweekly Thermal Evidence Update: $date")
    $lines.Add("")
    $lines.Add("Processed $($eligible.Count) closed CSV capture file(s) and their same-stem JSONL copies ($([math]::Round($totalBytes / 1GB, 2)) GiB total raw evidence). Active or recently modified files were excluded.")
    $lines.Add("")
    if ($analysis.Sessions.Count) {
        $lines.Add("### Capture Coverage")
        $lines.Add("")
        foreach ($session in $analysis.Sessions) { $lines.Add("- `$($session.Start)` through `$($session.End)` (session `$($session.Session)`).") }
        $lines.Add("")
    }

    $stats = @{}; foreach ($stat in $analysis.Stats) { $stats[$stat.Key] = $stat }
    $thermalKeys = @("CPU hottest core C", "GPU core C", "GPU hotspot C")
    $thermalStats = @($thermalKeys | Where-Object { $stats.ContainsKey($_) } | ForEach-Object { $stats[$_] })
    if ($thermalStats.Count) {
        $lines.Add("### CPU And GPU")
        $lines.Add("")
        $lines.Add("| Sensor | Minimum | Average | Maximum | At/above 80 C | At/above 90 C |")
        $lines.Add("|---|---:|---:|---:|---:|---:|")
        foreach ($stat in $thermalStats) {
            $label = $stat.Key -replace ' C$',''
            $p80 = if ($stat.Count) { [math]::Round(100 * $stat.Ge80 / $stat.Count, 1) } else { 0 }
            $p90 = if ($stat.Count) { [math]::Round(100 * $stat.Ge90 / $stat.Count, 1) } else { 0 }
            $lines.Add("| $label | $([math]::Round($stat.Min,1)) C | $([math]::Round($stat.Average,1)) C | $([math]::Round($stat.Max,1)) C | $p80% | $p90% |")
        }
        $lines.Add("")
    }

    $driveStats = @($analysis.Stats | Where-Object { $_.Key -like "Drive C | *" } | Sort-Object Key)
    if ($driveStats.Count) {
        $lines.Add("### Drive Temperatures")
        $lines.Add("")
        $lines.Add("| Drive | Minimum | Average | Maximum | At/above 60 C | At/above 80 C |")
        $lines.Add("|---|---:|---:|---:|---:|---:|")
        foreach ($stat in $driveStats) {
            $label = $stat.Key.Substring("Drive C | ".Length)
            $p60 = if ($stat.Count) { [math]::Round(100 * $stat.Ge60 / $stat.Count, 1) } else { 0 }
            $p80 = if ($stat.Count) { [math]::Round(100 * $stat.Ge80 / $stat.Count, 1) } else { 0 }
            $lines.Add("| $label | $([math]::Round($stat.Min,1)) C | $([math]::Round($stat.Average,1)) C | $([math]::Round($stat.Max,1)) C | $p60% | $p80% |")
        }
        $lines.Add("")
    }

    $eventRows = @()
    foreach ($session in $analysis.Sessions) {
        $start = [datetimeoffset]::Parse($session.Start).LocalDateTime
        $end = [datetimeoffset]::Parse($session.End).LocalDateTime
        $events = @(Get-WinEvent -FilterHashtable @{ LogName="System"; StartTime=$start; EndTime=$end } -ErrorAction SilentlyContinue | Where-Object {
            ($_.ProviderName -eq "Microsoft-Windows-Kernel-Power" -and $_.Id -eq 41) -or
            ($_.ProviderName -eq "EventLog" -and $_.Id -eq 6008) -or
            ($_.ProviderName -eq "Microsoft-Windows-WHEA-Logger" -and $_.Id -eq 1) -or
            ($_.ProviderName -eq "Microsoft-Windows-HAL" -and $_.Id -eq 15)
        })
        $eventRows += $events
    }
    $lines.Add("### Interpretation")
    $lines.Add("")
    if ($analysis.Stats.Count) {
        $hottest = @($analysis.Stats | Where-Object { $_.Key -match '^(CPU hottest|GPU hotspot|Drive C)' } | Sort-Object Max -Descending | Select-Object -First 1)
        if ($hottest) { $lines.Add(('- Highest observed thermal reading: {0} in `{1}` at `{2}`.' -f [math]::Round($hottest[0].Max,1), $hottest[0].Key, $hottest[0].MaxTimestamp)) }
    } else {
        $lines.Add("- The closed files contained no usable sensor rows.")
    }
    $lines.Add("- Matching retained Kernel-Power 41, EventLog 6008, fatal WHEA-Logger 1, or HAL 15 events found inside these capture windows: $($eventRows.Count).")
    $lines.Add("- Elevated temperatures establish a cooling condition but do not by themselves prove crash causation.")
    $lines.Add("")
    $lines.Add("### Processed Raw Evidence")
    $lines.Add("")
    $lines.Add("The following markers are the deletion authority for exact processed files after this summary is committed and verified on `origin/main`.")
    $lines.Add("")
    foreach ($record in $fileRecords) {
        $lines.Add(('<!-- thermal-evidence-file:v1 name="{0}" sha256="{1}" jsonl="{2}" jsonl_length="{3}" jsonl_mtime_utc="{4}" -->' -f $record.name, $record.sha256, $record.jsonl, $record.jsonl_bytes, $record.jsonl_mtime_utc))
    }
}

$result = [pscustomobject][ordered]@{
    mode = "prepare"
    new_csv_count = $eligible.Count
    active_csv_count = $active.Count
    already_processed_csv_count = $markers.Count
    ignored_prebaseline_csv_count = $preBaseline.Count
    source_bytes = [int64](($fileRecords | ForEach-Object { $_.csv_bytes + $_.jsonl_bytes } | Measure-Object -Sum).Sum)
    files = $fileRecords
    markdown = ($lines -join "`n")
}
if ($Json) { $result | ConvertTo-Json -Depth 7 -Compress } else { $result }
