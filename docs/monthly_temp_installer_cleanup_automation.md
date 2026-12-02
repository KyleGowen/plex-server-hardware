# Monthly Temp Installer Cleanup Automation

## Purpose

`Monthly Temp Installer Cleanup` removes abandoned installer payloads from known Windows Temp caches and reports exactly what it deleted. It is intentionally narrower than a general Temp cleanup.

## Schedule And Runtime

| Setting | Value |
|---|---|
| Automation ID | `monthly-temp-installer-cleanup` |
| Status | Active |
| Schedule | First day of every month at 5:00 AM |
| Time basis | Local host time, `America/Los_Angeles` |
| Project | `C:\plex-server` |
| Execution environment | Local saved project |
| Skill | `cleanup-temp-installers` |

## Cleanup Boundary

The helper considers only installer payloads at least 24 hours old under:

- `%LOCALAPPDATA%\Temp\WinGet\<package>\`
- `%LOCALAPPDATA%\Temp\DockerDesktopUpdates\`
- `%LOCALAPPDATA%\Temp\DockerDesktopInstallers\`

It skips locked files. It does not clean general Temp content, application data, Docker data, Plex data, media, or Windows package caches.

## Report Contract

Every run returns one Markdown table:

| Deleted item | Cache | Size |
|---|---|---:|
| Example installer | WinGet | 575.9 MiB |
| **Total** |  | **575.9 MiB** |

When no files are eligible, the table contains a `Nothing eligible` row with `0 B`. A short `Problems` section is added only when a file is locked, skipped, or fails deletion.

## Maintenance

- Keep `skills/cleanup-temp-installers` synchronized with `C:\Users\Kyle\.codex\skills\cleanup-temp-installers`.
- Update this document and the active automation together when changing the schedule, cache roots, age gate, or report schema.
- Adding a new cleanup root requires a separate safety review; do not broaden the helper during a scheduled run.
