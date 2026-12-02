# Sonarr

## Purpose

Sonarr manages TV series acquisition and imports. It monitors series, evaluates releases through configured indexers, sends approved downloads to qBittorrent, and imports completed TV episodes into the TV library folders that Plex reads.

## Deployment

| Item | Value |
|---|---|
| Deployment | Docker container |
| Container name | `sonarr` |
| Image | `lscr.io/linuxserver/sonarr:latest` |
| Current version | `4.0.20.3014` (`4.0.20.3014-ls7`) |
| Compose file | `C:\plex-server\docker-compose.media.yml` |
| Config path | `C:\media-stack\config\sonarr` |
| Web UI | `http://localhost:8989` |
| Docker restart policy | `unless-stopped` |

## Current Configuration

As of `2026-05-30`, Sonarr runs in Docker while qBittorrent runs natively on Windows.

| Item | Value |
|---|---|
| Download client host | `host.docker.internal` |
| Download client port | `8080` |
| Download category | `tv-sonarr` |
| Remote path mapping | `I:\torrentfiles\` to `/downloads/` |
| TV root 1 | `/tv/tv1` mapped from `J:\` |
| TV root 2 | `/tv/tv2` mapped from `H:\` |
| TV root 3 | `/tv/tv3` mapped from `G:\` |
| Lanterns audio guard | Series tag `english-audio-only` applies release profile `English audio only - block French and MULTI`, rejecting titles marked `FRENCH`, `TRUEFRENCH`, `FRE`, `VFF`, `VFQ`, or `MULTI` |

## Reads From

| Source | Purpose |
|---|---|
| Prowlarr | TV indexers synced as Torznab feeds |
| qBittorrent | Queue and download status |
| TV root folders | Existing series folders, episode files, imports |
| Sonarr config/database | Series, profiles, root folders, download clients |

## Writes To / Sends To

| Target | Purpose |
|---|---|
| Native qBittorrent at `host.docker.internal:8080` | Sends approved TV releases |
| qBittorrent category `tv-sonarr` | Keeps TV downloads categorized for imports and reporting |
| `/tv/tv1/TV Shows` | Imports to `J:\TV Shows` |
| `/tv/tv2/TV Shows` | Imports to `H:\TV Shows` when `H:` / TV 2 is present |
| `/tv/tv3/TV Shows` | Imports to `G:\TV Shows` |
| Bazarr | Bazarr reads Sonarr metadata through the Sonarr API |

## Operational Rules

- Add series as monitored unless the user explicitly asks otherwise.
- Monitor normal seasons by default and leave specials/season 0 unmonitored unless requested.
- Do not trigger automatic searches/downloads unless the user explicitly asks for search/download behavior.
- Keep Sonarr's download client target as native qBittorrent at `host.docker.internal:8080`, category `tv-sonarr`, with the `I:\torrentfiles\` to `/downloads/` remote path mapping.
- Do not mass-edit paths until drive letters and root folders are confirmed.
- Do not import, move, or repair series paths under `/tv/tv2` while `H:` / TV 2 is absent. On 2026-05-30 `H:` is present again for the current test, but verify it after any crash/reboot before trusting imports.

## Troubleshooting Notes

### Docker Desktop backend stuck while Sonarr port is open

On 2026-08-01, Sonarr API calls timed out even though TCP port `8989` was open. `docker ps` returned `Docker Desktop is unable to start`, `wsl -l -v` showed `docker-desktop` stopped, and the port listener belonged to Docker Desktop backend processes. A clean restart of the user-level Docker Desktop processes restored the WSL engine and all Arr containers without touching media drives or qBittorrent state:

```powershell
Get-Process -Name 'Docker Desktop','com.docker.backend','com.docker.proxy','docker' -ErrorAction SilentlyContinue | Stop-Process -Force
Start-Sleep -Seconds 8
Start-Process -FilePath 'C:\Program Files\Docker\Docker\Docker Desktop.exe' -WindowStyle Hidden
```

After Docker recovers, run the stack health check before trusting imports or adding media:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File C:\Users\Kyle\.codex\skills\plex-stack-health-check\scripts\Test-PlexStackHealth.ps1 -SummaryOnly
```

### Startup database lock during add

Immediately after Sonarr starts, startup tasks such as housekeeping, backup, database vacuum, and refresh can briefly lock `sonarr.db`. On 2026-08-01, adding `President Curtis` returned `500 Internal Server Error` and Sonarr logged `System.Data.SQLite.SQLiteException ... database is locked` while `RefreshSeries` and startup commands were still active. Check command state and wait for startup work to settle before retrying:

```powershell
$config = [xml](Get-Content -LiteralPath 'C:\media-stack\config\sonarr\config.xml' -Raw)
$headers = @{ 'X-Api-Key' = [string]$config.Config.ApiKey }
Invoke-RestMethod -Method Get -Uri 'http://127.0.0.1:8989/api/v3/command' -Headers $headers |
    Select-Object id,name,status,message
```

## Update History

### 2026-11-30

- Refreshed image build `4.0.20.3014-ls6` to `4.0.20.3014-ls7`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Official application update notes were not queried because the application version did not change.

### 2026-11-23

- Refreshed image build `4.0.20.3014-ls5` to `4.0.20.3014-ls6`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Official application update notes were not queried because the application version did not change.

### 2026-11-16

- Refreshed image build `4.0.20.3014-ls4` to `4.0.20.3014-ls5`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Official application update notes were not queried because the application version did not change.

### 2026-11-09

- Refreshed image build `4.0.20.3014-ls2` to `4.0.20.3014-ls4`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Official application update notes were not queried because the application version did not change.

### 2026-11-02

- Refreshed image build `4.0.20.3014-ls1` to `4.0.20.3014-ls2`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Official application update notes were not queried because the application version did not change.

### 2026-10-26

- Refreshed image build `4.0.20.3014-ls329` to `4.0.20.3014-ls1`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Official application update notes were not queried because the application version did not change.

### 2026-10-17

- Refreshed image build `4.0.20.3014-ls327` to `4.0.20.3014-ls329`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Official application update notes were not queried because the application version did not change.

### 2026-10-12

- Refreshed image build `4.0.20.3014-ls326` to `4.0.20.3014-ls327`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Official application update notes were not queried because the application version did not change.

### 2026-09-28

- Updated image build `4.0.20.3014-ls325` to `4.0.20.3014-ls326`; application version remained `4.0.20.3014`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- Replaced the French/MULTI `Lanterns` S01E07 file with the English-only 1080p CAKES release. Added and verified the Lanterns-scoped `english-audio-only` tag and release profile so French-marked and ambiguous `MULTI` releases are rejected for the series.

### 2026-09-21

- Updated `4.0.19.2979-ls324` to `4.0.20.3014-ls325`. Recreated only Sonarr and passed service and stack health verification; the helper updated the version ledger.
- [Official release notes](https://github.com/Sonarr/Sonarr/releases/tag/v4.0.20.3014): fixes unexpected stored languages, Jellyfin/Emby connection testing and authentication, and unnecessary free-space checks.

### 2026-09-14

- Updated image build `4.0.19.2979-ls323` to `4.0.19.2979-ls324`; application version unchanged. Recreated only Sonarr and passed service and stack health verification.
- [Official image release](https://github.com/linuxserver/docker-sonarr/releases/tag/4.0.19.2979-ls324) retains upstream version `4.0.19.2979`.

### 2026-09-03

- Pulled the latest LinuxServer Sonarr image and recreated the container with existing persistent configuration.
- Verified the stack health check passed after startup and `/downloads` still mapped to `I:\`.
- Verified the MoreThanTV indexer warning cleared after MoreThanTV was disabled in Prowlarr and application indexers were synced; the remaining Sonarr health issue is unrelated to indexers.

### 2026-09-07

- Pulled the latest LinuxServer Sonarr image and recreated the container with existing persistent configuration.
- Verified the stack health check passed after the update and the container reported `4.0.19.2979-ls323`.

## Current Gaps

- Confirm completed download handling with one controlled test.
- Verify all TV root mounts before allowing any `/tv/tv2` or `/tv/tv3` imports.
- Confirm existing unmapped folders/import decisions before any bulk import.
- Keep Sonarr API key and qBittorrent credentials out of repo docs and logs.

## Current Indexer State

| Indexer | Source | RSS | Automatic search | Interactive search |
|---|---|---|---|---|
| MoreThanTV | Prowlarr | Disabled / not synced | Disabled / not synced | Disabled / not synced |
| SpeedCD | Prowlarr | Enabled | Enabled | Enabled |

On 2026-05-31, SpeedCD briefly caused Sonarr searches to appear empty because SpeedCD search worked but torrent grabs returned an HTML account restriction page. Sonarr suppressed SpeedCD after repeated failures. After the SpeedCD account restriction was lifted, Prowlarr torrent-download validation passed, SpeedCD was re-enabled, and a Bob's Burgers S16E10 interactive search returned SpeedCD results. See `docs/indexer_outage_2026-05-31.md`.
As of 2026-09-03, MoreThanTV is disabled in Prowlarr and no longer synced to Sonarr; expect Sonarr searches to depend on SpeedCD unless another healthy indexer is added.
