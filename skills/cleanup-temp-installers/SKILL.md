---
name: cleanup-temp-installers
description: Remove stale installer payloads from Kyle's known Windows Temp caches and report exactly what was deleted. Use for periodic installer-cache cleanup or when C: needs space from abandoned WinGet, Docker Desktop updater, or Docker Desktop installer downloads; do not use for general Temp cleanup.
---

# Cleanup Temp Installers

Run the bundled helper with `-Apply -Json` for an authorized cleanup:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File scripts\Remove-TempInstallers.ps1 -Apply -Json
```

Without `-Apply`, the helper is check-only. It considers only installer payloads at least 24 hours old in these known cache locations:

- `%LOCALAPPDATA%\Temp\WinGet\<package>\`
- `%LOCALAPPDATA%\Temp\DockerDesktopUpdates\`
- `%LOCALAPPDATA%\Temp\DockerDesktopInstallers\`

It never scans or deletes general Temp content, application data, Docker data, Plex data, media, or Windows package caches. Locked files are skipped. Do not broaden the roots or extensions during a run.

Report one compact Markdown table with columns `Deleted item`, `Cache`, and `Size`. Use one row per item whose status is `deleted`, followed by a bold `Total` row. If nothing was deleted, include one `Nothing eligible` row with `0 B`. Add a short `Problems` section only for skipped or failed items.
