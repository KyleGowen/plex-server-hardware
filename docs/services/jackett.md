# Jackett

## Purpose

Jackett is a legacy Torznab/indexer aggregation fallback. Prowlarr is the current active indexer manager. Keep Jackett disabled unless a specific old indexer requires Jackett-specific behavior.

## Deployment

| Item | Value |
|---|---|
| Deployment | Optional Docker container profile |
| Container name | `jackett` |
| Image | `lscr.io/linuxserver/jackett:latest` |
| Current pulled image | `v0.25.57-ls51` |
| Compose profile | `legacy-jackett` |
| Config path | `C:\media-stack\config\jackett` if enabled |
| Web UI | `http://localhost:9117` if enabled |
| Docker restart policy | `unless-stopped` when profile is active |

## Reads From

| Source | Purpose |
|---|---|
| Torrent indexers / trackers | Search/RSS data |
| Jackett config | Indexer definitions and API key |

## Writes To / Sends To

| Target | Purpose |
|---|---|
| Sonarr/Radarr, if configured | Provides Torznab feeds |
| Jackett config/logs | Stores indexer state and test results |

## Operational Rules

- Prefer Prowlarr for current Sonarr/Radarr indexer management.
- Enable Jackett only for a confirmed legacy need.
- Treat Jackett API keys, tracker credentials, cookies, passkeys, and tracker URLs with embedded secrets as local secrets.
- Do not commit Jackett config files or logs containing secrets.

## Current Gaps

- Jackett is not part of the active default stack.
- The `legacy-jackett` profile was started on 2026-05-31 to test SpeedCD as a fallback while Prowlarr SpeedCD grabs were failing.
- SpeedCD was configured in Jackett and Jackett search/test passed, but downloads were blocked by the same SpeedCD account restriction.
- After SpeedCD account download access was restored, SpeedCD worked directly through Prowlarr again. Jackett was stopped and remains unnecessary for active Sonarr/Radarr routing.
- Jackett config may exist locally because of the fallback test. Treat it as secret-bearing local state and do not commit Jackett config files.

## Update History

### 2026-11-30

- Updated the pulled image from `v0.25.24-ls44` to `v0.25.57-ls51`; Jackett remained disabled and no container was enabled.
- [Official v0.25.57 release notes](https://github.com/Jackett/Jackett/releases/tag/v0.25.57) update TamilMV's domain, add a PixelCove category, and update CodeQL tooling. Intervening official releases add or restore indexers, remove retired definitions, and refresh domains, categories, login methods, selectors, and API behavior across multiple indexers.

### 2026-11-23

- Updated the pulled image from `v0.24.3067-ls37` to `v0.25.24-ls44`; Jackett remained disabled and no container was enabled.
- [Official v0.25.24 release notes](https://github.com/Jackett/Jackett/releases/tag/v0.25.24) remove MomentPT, update Sosulki and 52BT domains, and switch TR4KER to the `x-api-key` request header.

### 2026-11-16

- Updated the pulled image from `v0.24.3030-ls30` to `v0.24.3067-ls37`; Jackett remained disabled and no container was enabled.
- [Official v0.24.3067 release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.3067) update MagnetCat and 52BT domains plus RedAngel, LinuxTracker, and GoldenGate categories. Intervening official releases add HDChina, BytePeer, the CyanBug API, and NightBloom while updating login, domain, category, date-parsing, and download behavior across multiple indexers.

### 2026-11-09

- Updated the pulled image from `v0.24.2994-ls24` to `v0.24.3030-ls30`; Jackett remained disabled and no container was enabled.
- [Official v0.24.3030 release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.3030) switch Magnetz to its Torznab API, change BestCore authentication, add a Racing4us category, and filter invalid 52PT titles. Intervening official releases add TamilMV and Red Angel, refresh domains and categories, and update login, selector, filtering, and engine behavior across multiple indexers.

### 2026-11-02

- Updated the pulled image from `v0.24.2918-ls17` to `v0.24.2994-ls24`; Jackett remained disabled and no container was enabled.
- [Official v0.24.2994 release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2994) add Shadow and ZooToons, remove xTorrenty and PigNetwork, and update indexer categories, filters, domains, and core dependencies. Intervening official releases add UATorrent, BigBBS, Sagmire, Deep-Water, and Pornorip while updating domain, selector, login, category, and API behavior across multiple indexers.

### 2026-10-26

- Updated the pulled image from `v0.24.2875-ls9` to `v0.24.2918-ls17`; Jackett remained disabled and no container was enabled.
- [Official v0.24.2918 release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2918) update core packages, remove the retired PTYing and BlueBird definitions, add LinuxTracker categories, and refresh MagnetCat and HDDolby domains. Intervening official releases add BinaryBay, update multiple indexer domains/categories and World of Tomorrow API handling, and remove the dead 52movie and PTLao definitions.

### 2026-10-19

- Updated the pulled image from `v0.24.2865-ls7` to `v0.24.2875-ls9`; Jackett remained disabled and no container was enabled.
- [Official v0.24.2875 release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2875) update MagnetCat and 52BT domains and remove ApacheTorrent. The intervening [v0.24.2867 release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2867) include World of Tomorrow login handling, DonTorrent and World-Torrent domain changes, category fixes, and restoration of Racing4us size reporting.

### 2026-10-17

- Updated the pulled image from `v0.24.2826-ls2` to `v0.24.2865-ls7`; Jackett remained disabled and no container was enabled.
- [Official release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2865): updates the LinuxTracker category mapping.

### 2026-10-12

- Updated the pulled image from `v0.24.2793-ls49` to `v0.24.2826-ls2`; Jackett remained disabled and no container was enabled.
- [Official release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2826): updates indexer domains and categories, renames Sportz247 to Racing4us, fixes TorrentClaw date parsing and a 1337x search template, and adds the 52movie definition.

### 2026-10-05

- Updated the pulled image from `v0.24.2685-ls42` to `v0.24.2793-ls49`; Jackett remained disabled and no container was enabled.
- [Official release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2793): adds the FileIplay private-site definition and refreshes World-Torrent and DonTorrent domains.

### 2026-09-28

- Updated the pulled image from `v0.24.2631-ls35` to `v0.24.2685-ls42`; verified Jackett remained disabled. No container was enabled. The helper updated the version ledger.
- [Official release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2685): updates TorrentTip, TorrentSome, and Torrent9 domains and refreshes WhiteAngel selectors.

### 2026-09-21

- Updated the pulled image from `v0.24.2586-ls28` to `v0.24.2631-ls35`; verified Jackett remained disabled. No container was enabled. The helper updated the version ledger.
- [Official release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2631): MySpleen categories/movie mode, LDU categories, and several indexer-domain updates.

### 2026-09-14

- Updated the pulled image from `v0.24.2541-ls21` to `v0.24.2586-ls28` and verified Jackett remained disabled. No container was enabled.
- [Official target release notes](https://github.com/Jackett/Jackett/releases/tag/v0.24.2586): adds HD-Forever API support and updates Sportz247, TheBrothers categories, and CrnaBerza engine handling.

### 2026-09-03

- Pulled the latest LinuxServer Jackett image, `v0.24.2527-ls18`, for the optional `legacy-jackett` profile.
- Did not start or enable Jackett; Prowlarr remains the active indexer manager.
- Refreshed the local image to the newer upstream digest; the reported LinuxServer version remained `v0.24.2527-ls18`.
- Confirmed the existing Jackett container remained stopped after the refresh.

### 2026-09-07

- Pulled the latest LinuxServer Jackett image, `v0.24.2541-ls21`, for the optional `legacy-jackett` profile.
- Did not start or enable Jackett; Prowlarr remains the active indexer manager.
- Confirmed the existing Jackett container remained stopped after the refresh.
