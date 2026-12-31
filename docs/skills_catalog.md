# Codex Skills Catalog

## Purpose

Catalog the skills available for this project and what they can do. Use this file to pick the right workflow without rediscovering it each time.

---

# Project Media Skills

| Skill | Location | Mutability | Use when | What it can do |
|---|---|---|---|---|
| `arr-current-downloads` | `skills/arr-current-downloads` and installed at `C:\Users\Kyle\.codex\skills\arr-current-downloads` | Read-only | User asks what is downloading now | Runs the helper script first, lists active Arr-managed qBittorrent downloads only, and omits unrelated/manual torrents |
| `plex-stack-health-check` | `skills/plex-stack-health-check` and installed at `C:\Users\Kyle\.codex\skills\plex-stack-health-check` | Read-only | User asks to validate stack health, Docker containers, service ports, config folders, Windows media paths, native qBittorrent paths, or container `/downloads` mounts | Runs `-SummaryOnly` or `-JsonSummary` by default; full evidence is available only when requested |
| `media-internet-search` | `tools/codex-skills/media-internet-search` and installed at `C:\Users\Kyle\.codex\skills\media-internet-search` | Read-only | Ambiguous/current/future media facts, collections, chronology, remake/reboot risk, or sourced public verification | Uses the fewest authoritative public sources needed and hands back compact findings |
| `overnight-media-audit` | `tools/codex-skills/overnight-media-audit` and installed at `C:\Users\Kyle\.codex\skills\overnight-media-audit` | Read-only | User asks what downloaded, completed, imported, or got stuck overnight | Runs the bundled script in compact capped mode, reporting imports, qBittorrent completions, and blockers for a time window |
| `summarize-thermal-evidence` | `skills/summarize-thermal-evidence` and installed at `C:\Users\Kyle\.codex\skills\summarize-thermal-evidence` | Appends a committed summary, then deletes only verified processed raw logs | Scheduled biweekly thermal-evidence rollup or an explicit request to consolidate thermal logs | Analyzes closed CSV captures, records compact temperature/crash-correlation findings, commits and pushes the summary, then removes only hash-marked CSV/JSONL pairs |
| `cleanup-temp-installers` | `skills/cleanup-temp-installers` and installed at `C:\Users\Kyle\.codex\skills\cleanup-temp-installers` | Deletes stale installer payloads from fixed Temp cache roots | Scheduled monthly cleanup or an explicit request to remove abandoned WinGet/Docker Desktop installer downloads | Applies a 24-hour age gate, skips locked files, and reports every deletion and its size in a Markdown table |
| `add-media-to-plex` | `tools/codex-skills/add-media-to-plex` and installed at `C:\Users\Kyle\.codex\skills\add-media-to-plex` | Mutates Arr state and can trigger searches | User asks to add/search/download a movie or show for Plex | Uses Radarr/Sonarr helper lookup first, compact output by default, and deeper queue detail only for troubleshooting |
| `plex-collection-curator` | `skills/plex-collection-curator` and installed at `C:\Users\Kyle\.codex\skills\plex-collection-curator` | Mutates Plex/Arr only in selected modes | User asks to audit, create, update, fill, or posterize a Plex collection | Chooses the smallest mode implied by wording; complete mode only when explicitly requested |
| `plex-movie-poster-repair` | `skills/plex-movie-poster-repair` and installed at `C:\Users\Kyle\.codex\skills\plex-movie-poster-repair` | Read-only until explicit poster selection, then changes one Plex poster | User asks to find or repair the next missing, corrupt, or low-resolution movie poster | Shows the installed poster and resolution, pitches exactly two collection-aware TPDb options, offers two generated custom alternatives on request, supports repitches, and verifies the chosen override |
| `plex-tv-poster-repair` | `skills/plex-tv-poster-repair` and installed at `C:\Users\Kyle\.codex\skills\plex-tv-poster-repair` | Read-only until explicit poster selection, then changes the selected show/season poster family | User asks to find or repair the next missing, corrupt, or low-resolution TV or season poster | Shows the installed show/season poster and resolution, pitches exactly two collection-aware TPDb options, offers two generated custom alternatives, favors single-season matching repairs, and uses complete season sets when multiple seasons are affected |

# Service Update Skills

These skills check the configured stable release channel, apply an update only when needed, verify the affected service, update its service record, and maintain `docs/service_versions.json`. A skill cannot select its own model; use the listed launch model when starting the task or delegating it to a subagent.

| Skill | Service | Recommended model | Update boundary |
|---|---|---|---|
| `update-plex-media-server` | Native Windows Plex | GPT-5.6 Sol, high | Official public Windows x64 release; block active streams by default |
| `update-qbittorrent` | Native Windows qBittorrent | GPT-5.6 Sol, high | Stable WinGet package; no torrent mutations |
| `update-docker-desktop` | Docker Desktop runtime | GPT-5.6 Sol, high | Stable WinGet package plus full stack validation |
| `update-sonarr` | Sonarr container | GPT-5.6 Sol, medium | Configured `latest` image; recreate Sonarr only |
| `update-radarr` | Radarr container | GPT-5.6 Sol, medium | Configured `latest` image; recreate Radarr only |
| `update-prowlarr` | Prowlarr container | GPT-5.6 Sol, medium | Configured `latest` image; recreate Prowlarr only |
| `update-bazarr` | Bazarr container | GPT-5.6 Sol, medium | Configured `latest` image; recreate Bazarr only |
| `update-tautulli` | Tautulli container | GPT-5.6 Sol, medium | Configured `latest` image; recreate Tautulli only |
| `update-uptime-kuma` | Uptime Kuma container | GPT-5.6 Sol, high | Stay on configured v1 line; v2 requires a separate migration approval |
| `update-homarr` | Optional Homarr container | GPT-5.6 Sol, medium | Skip while stopped and retain the existing image |
| `update-unpackerr` | Unpackerr container | GPT-5.6 Sol, medium | Configured `latest` image; recreate Unpackerr only |
| `update-jackett` | Optional Jackett image | GPT-5.6 Sol, medium | Pull the legacy profile image without enabling a stopped service |

## Shared Update Contract

- Repo sources are under `skills/update-*`; installed copies are under `C:\Users\Kyle\.codex\skills\update-*`.
- Each helper supports a check-only path and an apply path. An apply request runs the helper once with `-Apply`; the helper checks first and changes only an outdated target.
- Successful checks and updates maintain `docs/service_versions.json`. Failed apply runs record the installed pre-attempt state, attempted target, a sanitized failure signature, and the consecutive recurrence count instead of leaving an older `current` result in place. Real updates also require the related `docs/services/*.md` version details and dated history entry to be updated.
- Container skills compare image digests and recreate only their own service. A no-op container check does not run the full stack health audit.
- Container ledger entries keep application version, image version label, image source revision, and digest as separate evidence. Do not infer an application release from a mutable tag such as `main` when those fields disagree.
- Docker Desktop updates require engine recovery and full stack validation. Plex verifies the official installer checksum and running identity version. qBittorrent verifies `I:\torrentfiles` and its native Web UI without acting on torrents.
- Jackett remains disabled. Uptime Kuma remains on v1 until a separately approved migration.
- Downloaded installers and temporary artifacts are local-only and must remain ignored by Git.

## Scheduled Update Sweep

The active Codex automation `weekly-plex-ecosystem-updates` runs every Monday at 2:00 AM in the local `C:\plex-server` project. It uses GPT-5.6 Sol with high reasoning as the coordinator and uses the model guidance above when delegation is supported.

Checks may run concurrently, but Docker Desktop updates must complete before container mutations and writes to `docs/service_versions.json` must be serialized. After all apply runs finish, the coordinator batches service-document edits and official release-note lookups for changed application versions only. The final report contains one row per service with current application and image identity, `No` or `old -> new` upgrade status, and official upstream release notes for versions actually installed. See `docs/weekly_service_update_automation.md` for the complete execution, reporting, and maintenance contract.

## Scheduled Thermal Evidence Rollup

The active Codex automation `biweekly-thermal-evidence-rollup` runs every other Monday at 4:00 AM in the local `C:\plex-server` project, beginning 2026-12-07. It invokes `summarize-thermal-evidence`, appends compact findings only when new closed captures exist, commits and pushes the summary, and then deletes only exact processed files whose markers and remote commit pass every verification gate.

Older unreviewed evidence, active files, changed files, metadata, and `latest-sensors.json` remain outside its deletion scope. See `docs/biweekly_thermal_evidence_automation.md` for the complete contract.

## Scheduled Temp Installer Cleanup

The active Codex automation `monthly-temp-installer-cleanup` runs at 5:00 AM local time on the first day of every month in `C:\plex-server`. It invokes `cleanup-temp-installers`, deletes only installer payloads at least 24 hours old from the skill's fixed WinGet and Docker Desktop Temp cache roots, and returns a table containing every deleted file and its size.

General Temp content, application data, Docker data, Plex data, media, and Windows package caches remain outside its scope. See `docs/monthly_temp_installer_cleanup_automation.md` for the complete contract.

## Project Skill Rules

- Read-only skills must not trigger searches, downloads, imports, refreshes, deletes, moves, torrent actions, or path repairs.
- Use `media-internet-search` before direct public-web media fact lookups by the main agent or any project skill.
- For exact add requests where title, year, and media type are clear, `add-media-to-plex` may try the Arr lookup helper first. Use `media-internet-search` when title identity, year, media type, collection membership, chronology, remake/reboot status, current/future release status, or similarly named media could affect the requested action.
- `add-media-to-plex` can mutate Sonarr/Radarr and trigger searches because that is its purpose.
- Plex library refreshes are never part of these skills unless the user separately confirms a Plex refresh.
- All skills must keep API keys, qBittorrent credentials, tracker credentials, passkeys, cookies, tokens, hashes, magnets, and secret URLs out of repo docs and final reports.
- Helper success paths should not be cross-checked with MCP, public web, or extra APIs unless the user asks for verification or the helper output is ambiguous.
- Default reports should be compact: summarize counts and notable failures, cap long item lists, and avoid raw JSON/XML/log output.
- Default searches should honor `.rgignore`; do not search `docs/crash_logs/**` unless the task is explicitly about crash, thermal, or evidence logs.

---

# General Codex Skills

| Skill | Use when | What it can do |
|---|---|---|
| `imagegen` | A task needs AI-created or edited bitmap visuals | Generate or edit raster images, illustrations, mockups, sprites, textures, or transparent cutouts |
| `openai-docs` | User asks how to build with OpenAI products or APIs | Use up-to-date official OpenAI documentation with citations and model guidance |
| `plugin-creator` | User wants a new personal Codex plugin scaffold | Create plugin directories, manifests, optional plugin folders, and marketplace entries |
| `skill-creator` | User wants to create or update a Codex skill | Guide effective skill design, structure, and instructions |
| `skill-installer` | User wants to list or install Codex skills | Install curated skills or skills from GitHub into the Codex skills directory |

---

# Browser And GitHub Plugin Skills

| Skill / plugin capability | Use when | What it can do |
|---|---|---|
| Browser automation | User asks to open, inspect, navigate, click, type, screenshot, or verify local web targets | Drive the Codex in-app browser for localhost, file URLs, and relevant web UIs |
| GitHub triage | User asks for repo, issue, or PR context | Inspect repositories, summarize PRs/issues, and orient GitHub work |
| Address PR comments | User asks to resolve PR review feedback | Inspect unresolved review threads and implement selected fixes |
| Fix CI | User asks to debug failing PR checks | Inspect GitHub Actions checks/logs, identify failures, and implement fixes |
| Publish draft PR workflow | User asks to publish local changes | Confirm scope, commit intentionally, push branch, and open a draft PR |

---

# Plex Stack Operational Notes

| Action | Skill / workflow | Confirmation rule |
|---|---|---|
| Report current downloads | `arr-current-downloads` | Read-only; no confirmation needed |
| Validate local stack health | `plex-stack-health-check` | Read-only; no confirmation needed |
| Report overnight activity | `overnight-media-audit` | Read-only; no confirmation needed |
| Add/search/download media | `add-media-to-plex` | User request to add/search/download is enough for Arr mutation; still protect secrets |
| Refresh Plex library | Plex HTTP API/manual Plex workflow | Requires explicit confirmation because it is a Plex write action |
| Start/stop/remove torrents | qBittorrent API/Web UI | Confirm paths/categories/mounts first; destructive actions need explicit instruction |
| Repair paths or drive letters | Manual storage/service workflow | Requires careful evidence and explicit user confirmation |
| Inspect crashes | Crash tracker workflow | Start read-only with Event Viewer/Reliability Monitor/log evidence |

## Skill Sync Checklist

- Keep repo skill sources and installed copies in sync after edits:
  - `skills\arr-current-downloads` -> `C:\Users\Kyle\.codex\skills\arr-current-downloads`
  - `skills\plex-stack-health-check` -> `C:\Users\Kyle\.codex\skills\plex-stack-health-check`
  - `skills\plex-collection-curator` -> `C:\Users\Kyle\.codex\skills\plex-collection-curator`
  - `skills\plex-movie-poster-repair` -> `C:\Users\Kyle\.codex\skills\plex-movie-poster-repair`
  - `skills\plex-tv-poster-repair` -> `C:\Users\Kyle\.codex\skills\plex-tv-poster-repair`
  - `tools\codex-skills\add-media-to-plex` -> `C:\Users\Kyle\.codex\skills\add-media-to-plex`
  - `tools\codex-skills\media-internet-search` -> `C:\Users\Kyle\.codex\skills\media-internet-search`
  - `tools\codex-skills\overnight-media-audit` -> `C:\Users\Kyle\.codex\skills\overnight-media-audit`
  - `skills\summarize-thermal-evidence` -> `C:\Users\Kyle\.codex\skills\summarize-thermal-evidence`
  - `skills\cleanup-temp-installers` -> `C:\Users\Kyle\.codex\skills\cleanup-temp-installers`
  - `skills\update-plex-media-server` -> `C:\Users\Kyle\.codex\skills\update-plex-media-server`
  - `skills\update-qbittorrent` -> `C:\Users\Kyle\.codex\skills\update-qbittorrent`
  - `skills\update-docker-desktop` -> `C:\Users\Kyle\.codex\skills\update-docker-desktop`
  - `skills\update-sonarr` -> `C:\Users\Kyle\.codex\skills\update-sonarr`
  - `skills\update-radarr` -> `C:\Users\Kyle\.codex\skills\update-radarr`
  - `skills\update-prowlarr` -> `C:\Users\Kyle\.codex\skills\update-prowlarr`
  - `skills\update-bazarr` -> `C:\Users\Kyle\.codex\skills\update-bazarr`
  - `skills\update-tautulli` -> `C:\Users\Kyle\.codex\skills\update-tautulli`
  - `skills\update-uptime-kuma` -> `C:\Users\Kyle\.codex\skills\update-uptime-kuma`
  - `skills\update-homarr` -> `C:\Users\Kyle\.codex\skills\update-homarr`
  - `skills\update-unpackerr` -> `C:\Users\Kyle\.codex\skills\update-unpackerr`
  - `skills\update-jackett` -> `C:\Users\Kyle\.codex\skills\update-jackett`
- Installed skill docs should use absolute installed script paths. Repo skill docs should use repo-relative paths.
- After syncing, run `Get-ChildItem C:\Users\Kyle\.codex\skills -Recurse -Filter SKILL.md` and confirm expected skill names are present.
