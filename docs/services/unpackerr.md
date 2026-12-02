# Unpackerr

## Purpose

Unpackerr extracts archived completed downloads so Sonarr and Radarr can import them. It does not choose releases, search indexers, or manage Plex libraries.

## Deployment

| Item | Value |
|---|---|
| Deployment | Docker container |
| Container name | `unpackerr` |
| Image | `golift/unpackerr:latest` |
| Current version | `1.1.0` |
| Compose file | `C:\plex-server\docker-compose.media.yml` |
| Config path | `C:\media-stack\config\unpackerr` |
| Web UI | None expected |
| Docker restart policy | `unless-stopped` |

## Reads From

| Source | Purpose |
|---|---|
| `/downloads` | Finds completed archived downloads |
| Sonarr API, when configured | Tracks TV imports and extraction decisions |
| Radarr API, when configured | Tracks movie imports and extraction decisions |
| Unpackerr config | App URLs, keys, extraction behavior |

## Writes To / Sends To

| Target | Purpose |
|---|---|
| `/downloads` | Writes extracted files beside or within completed download paths |
| Sonarr/Radarr | Extracted files become available for import |
| Unpackerr logs | Extraction status and errors |

## Operational Rules

- Configure Sonarr/Radarr API URLs and keys before relying on extraction automation.
- Treat Arr API keys as secrets.
- Do not test on critical downloads first; use a small/non-critical archived item if a test is needed.
- Keep `/downloads` mapped to `I:\torrentfiles` so Unpackerr sees the same completed files that native qBittorrent writes and Sonarr/Radarr import through remote path mappings.
- After Sonarr or Radarr API-key repair, update Unpackerr and confirm logs show one Sonarr server and one Radarr server. A running container is not enough.
- Keep commented example blocks fully commented; TOML duplicate keys can put Unpackerr into a restart loop.

## Current Gaps

- Confirm watched folders and extraction destination behavior with a small non-critical archived download once `/downloads` is healthy.
- As of the 2026-05-26 repair, Unpackerr logs showed one configured Sonarr server, one configured Radarr server, and an idle queue with zero failures.

## Update History

### 2026-11-30

- Updated Unpackerr from `1.0.1` to `1.1.0`. Recreated only Unpackerr with its existing configuration, verified the service and stack, and confirmed download storage remained available; the helper updated the version ledger.
- [Official release notes](https://github.com/Unpackerr/unpackerr/releases/tag/v1.1.0) remove the top-level delete-delay setting in favor of per-instance behavior, improve Syncthing completeness and stalled-download handling, add gate command hooks, expand disc-image/UDF and incomplete-volume support, and disable Multipath TCP listeners to avoid the affected socket behavior. Review the linked upgrade notes before changing delete-delay configuration.

### 2026-11-02

- Updated Unpackerr from `1.0.0` to `1.0.1`. Recreated only Unpackerr with its existing configuration, verified the service and stack, and confirmed download storage remained available; the helper updated the version ledger.
- [Official release notes](https://github.com/Unpackerr/unpackerr/releases/tag/v1.0.1): fixes Web UI row IDs in insecure contexts, environment-configured file fields, file-path API-key startup validation, Starr download-path display, and login/queue-log defaults.

### 2026-10-26

- Updated Unpackerr from `0.16.1` to `1.0.0`. Recreated only Unpackerr with its existing configuration, verified the service and stack, and confirmed download storage remained available; the helper updated the version ledger.
- [Official release notes](https://github.com/Unpackerr/unpackerr/releases/tag/v1.0.0): adds a web UI and authenticated HTTP API, persistent queue/history, richer webhook and extractor behavior, and xtractr 0.8.0. The major release also changes configuration naming, Whisparr integration, per-folder polling, metrics authentication, and extraction limits; consult the linked upgrade guide before enabling the UI or editing configuration through it.

### 2026-09-03

- Pulled the latest Unpackerr image and recreated the container with existing persistent configuration.
- Verified Unpackerr reports version `0.16.1` and `/downloads` still mapped to `I:\`.
