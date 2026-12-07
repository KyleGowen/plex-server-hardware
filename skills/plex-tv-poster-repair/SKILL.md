---
name: plex-tv-poster-repair
description: Find the highest-priority show or season poster problem in Kyle's Plex TV library, show the installed artwork, pitch two collection-aware TPDb choices or generate two custom alternatives, and apply only the user's selection.
---

# Plex TV Poster Repair

Repair one show family per run. Missing posters have highest priority, followed by corrupt/unreadable posters, then posters below 600x900. Within the same priority, choose the first show alphabetically, with its show cover before its seasons.

## Find The Target

Run `scripts/Find-FirstTvPosterIssue.ps1` first using PowerShell 7, which supports the scanner's parallel poster checks. The command is:

```powershell
pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "skills\plex-tv-poster-repair\scripts\Find-FirstTvPosterIssue.ps1"
```

Use its single `Candidate`, `AffectedSeasonCount`, and `SeasonPosters`. The scanner automatically excludes an entire show family when any show or season pitch for it is waiting for the user's decision. If the helper fails, report the short failure and stop. If it returns no candidate and `SkippedPendingCount` is greater than zero, report that there is no new eligible show and identify the already-pitched shows still awaiting approval; do not repitch them. If it returns no candidate and nothing was skipped, report that no missing, corrupt, or low-resolution show/season poster was found.

Plex may serve WebP poster bytes with an `image/jpeg` header. The scanner measures the original WebP canvas and checks that Plex can render it. Use the original dimensions for the threshold, even if Plex generates a preview at another size.

## Pending Approval Queue

The durable pending ledger is local runtime state, not project documentation. A show family stays in it while its show-cover, season, whole-family, repitch, or custom-art pitch awaits the user's decision. Do not remove it merely because another scheduled run starts.

Only after both options are ready, immediately before returning a discovery pitch, record the candidate's parent show identity:

```powershell
pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "skills\plex-tv-poster-repair\scripts\Update-TvPosterApprovalState.ps1" -Action Add -ParentRatingKey <parentRatingKey> -ShowTitle "<showTitle>" -Year "<year>" -CandidateRatingKey <ratingKey> -CandidateKind <ShowOrSeason> -SeasonIndex <seasonIndex>
```

Omit `-SeasonIndex` for a show-cover candidate. If recording fails, report the short failure instead of returning a pitch that would be repeated. A repitch or custom-generation request for an already-pending show continues the same entry. When the user responds to an existing pitch, continue that exact show family from the conversation; do not run discovery and switch to a new candidate.

## Show The Current Poster

Before pitching replacements, show what Plex currently has for the exact show cover or season being replaced. Display `Candidate.CurrentPosterPreviewPath` inline when available and list the exact `Width x Height`, status, show title, year, and season index when applicable. If the poster is missing or corrupt and cannot be rendered, say so clearly and list its resolution as `none` or `unreadable`; never substitute a metadata-provider image and call it the installed poster.

## Choose The Pitch Mode

- **Show cover:** Pitch exactly two adequate show-cover posters.
- **Exactly one affected season:** First try to repair only that season with artwork from the same uploader/set family as the existing show and adequate seasons. Pitch exactly two season-poster options that preserve that family when possible.
- **Multiple affected seasons:** Pitch exactly two complete TPDb poster families covering the show and all existing normal seasons. Include specials when the selected family provides them. Prefer complete coverage; disclose every gap and never silently mix sets.

Use ThePosterDB for the selected show and year. Use browser access when normal HTTP search is blocked. Inspect every proposed direct `https://theposterdb.com/api/assets/<id>` payload and require readable posters at least 600x900; prefer 1000x1500 or better.

## Collection-Aware Pitch Contract

Inspect the show's live Plex collection tags. Resolve each exact name in `C:\plex-server\COLLECTIONS.md` and read only the linked records. Also resolve the show in `C:\plex-server\TV_SHOWS.md` when tracked. Prefer artwork from an uploader/set already used by the relevant collections or the show's existing seasons.

For a readable low-resolution poster, look for a higher-resolution copy of the installed artwork before searching for a replacement design. Start with the known collection or season set page and check uploader variants for the exact title, year, and season. Compare the decoded original and the installed preview at the same size. Match the image crop, title placement, logos, and framing. Use the ledger to find leads and the live image to confirm the match. When you find an adequate match, recommend it as option 1 and use option 2 for a distinct adequate choice. Download and measure originals only for plausible matches and finalists.

Pitch exactly two options per discovery or repitch run. Each pitch must include:

- inline preview(s), creator, TPDb set link, original dimensions, and season coverage;
- why the composition works at Plex thumbnail size;
- every relevant Plex collection and whether the option matches its installed poster family;
- a concrete description of matching traits such as typography, logo placement, framing, palette, or montage style;
- two or three inline examples from neighboring collection items or adjacent seasons;
- an explicit warning when an option would be a one-off mismatch or requires a whole-show restyle.

Recommend the option that best preserves the established collection and season design unless its coverage, artwork, or resolution is materially worse.

After the two pitches, offer these actions:

1. Apply option 1.
2. Apply option 2.
3. Generate two custom poster alternatives.

Do not change Plex until the user selects option 1 or 2. If the user asks to repitch both, replace both choices; if they ask to repitch one, preserve the other and replace only the requested choice. A repitch still presents exactly two replacement options and remains pending in the approval queue.

## Generate Custom Alternatives

When the user chooses the custom-generation action, read and use the installed `imagegen` skill with its built-in image generation tool. Generate exactly two distinct 2:3 portrait posters, one tool call per poster. Base both on the show or season identity, the current artwork, adjacent seasons, and the visual language of relevant Plex collections. Avoid watermarks and unrelated branding. If title or season text is included, require the exact wording and inspect spelling; retry once with a targeted correction or present it honestly as textless when necessary.

For a show cover or single-season repair, the two generated images are the two selectable poster options. In multiple-season whole-set mode, generate exactly two representative show-cover concepts first and pitch them as competing design systems. After the user selects a concept, generate the matching season family, show every generated season poster for approval, and only then apply it.

Pitch both generated options with dimensions, thumbnail readability, design concept, season/collection fit, and matching traits. Label them clearly as custom rather than TPDb sets. Stop for the user to select generated option 1 or 2 or request a generated repitch. Do not apply generated artwork automatically.

## Apply A Selection

After explicit selection, match the exact show/year and season indexes again. Apply only the selected original TPDb assets using Plex poster upload endpoints.

- For a single-season repair, change only that season.
- For a whole-set selection, apply the selected family to the show cover and all covered existing seasons; leave uncovered seasons unchanged and report them.

For selected generated artwork, upload the chosen local PNG/JPEG as the binary body of the Plex poster endpoint with the correct image content type. In whole-set mode, require explicit approval of the completed generated family before uploading any member.

Use the local Plex token at runtime and never print or store it. Verify every expected rating key in one read-only Plex SQLite query: each `metadata_items.user_thumb_url` must be `upload://posters/...`. Also verify Plex serves each changed poster at the expected adequate dimensions.

Only after every selected poster change and verification succeeds, remove the show family from the pending queue:

```powershell
pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "skills\plex-tv-poster-repair\scripts\Update-TvPosterApprovalState.ps1" -Action Remove -ParentRatingKey <parentRatingKey>
```

Keep it pending if application or verification fails so the user's unresolved decision is not lost.

Update applicable collection records and the tracked `tv-shows/` record with set details, changed seasons, and the current `Updated at` date. Do not refresh libraries, edit unrelated metadata, or invoke Arr/qBittorrent.
