---
name: plex-movie-poster-repair
description: Find the highest-priority movie poster problem in Kyle's Plex Movies library, show the installed artwork, pitch two collection-aware TPDb replacements or generate two custom alternatives, and apply only the user's selection.
---

# Plex Movie Poster Repair

Repair one movie poster per run. Missing posters have highest priority, followed by corrupt/unreadable posters, then posters below 600x900. Within the same priority, choose the first title alphabetically.

## Find The Target

Run `scripts/Find-FirstMoviePosterIssue.ps1` first. The scanner requires PowerShell 7 for parallel poster checks.

```powershell
pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "skills\plex-movie-poster-repair\scripts\Find-FirstMoviePosterIssue.ps1"
```

Use its single `Candidate`. The scanner automatically excludes movies that already have a pitch waiting for the user's decision. If the helper fails, report the short failure and stop. If it returns no candidate and `SkippedPendingCount` is greater than zero, report that there is no new eligible movie and identify the already-pitched movies still awaiting approval; do not repitch them. If it returns no candidate and nothing was skipped, report that no missing, corrupt, or low-resolution movie poster was found.

Plex may serve WebP poster bytes with an `image/jpeg` header. The scanner measures the original WebP canvas and checks that Plex can render it. Use the original dimensions for the threshold, even if Plex generates a preview at another size.

## Pending Approval Queue

The durable pending ledger is local runtime state, not project documentation. A movie stays in it while its pitch, repitch, or custom alternatives await the user's decision. Do not remove it merely because another scheduled run starts.

Only after both options are ready, immediately before returning a discovery pitch, record the candidate:

```powershell
pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "skills\plex-movie-poster-repair\scripts\Update-MoviePosterApprovalState.ps1" -Action Add -RatingKey <ratingKey> -Title "<title>" -Year "<year>"
```

If recording fails, report the short failure instead of returning a pitch that would be repeated. A repitch or custom-generation request for an already-pending movie continues the same entry. When the user responds to an existing pitch, continue that exact movie from the conversation; do not run discovery and switch to a new candidate.

## Show The Current Poster

Before pitching replacements, show what Plex currently has. Display `Candidate.CurrentPosterPreviewPath` inline when it is available and list the exact `Width x Height`, status, title, and year. If the poster is missing or corrupt and cannot be rendered, say that clearly and list its resolution as `none` or `unreadable`; never substitute a metadata-provider image and call it the installed poster.

## Research And Pitch

Use ThePosterDB for the selected title and year. Use browser access when normal HTTP search is blocked. Inspect the direct `https://theposterdb.com/api/assets/<id>` payload and require a readable poster at least 600x900; prefer 1000x1500 or better.

Inspect the candidate's live Plex collection tags. Resolve each exact name in `C:\plex-server\COLLECTIONS.md` and read only the linked collection records. Prefer an adequate replacement from the uploader/set already used by those collections. A second option may offer a credible alternate style.

For a readable low-resolution poster, look for a higher-resolution copy of the installed artwork before searching for a replacement design. Start with the known collection set page when available and check uploader variants for the exact title and year. Compare the decoded original and the installed preview at the same size. Match the image crop, title placement, logos, and framing. Use the ledger to find leads and the live image to confirm the match. When you find an adequate match, recommend it as option 1 and use option 2 for a distinct adequate choice. Download and measure originals only for plausible matches and finalists.

Pitch exactly two options per discovery or repitch run. Each pitch must include:

- inline preview, creator, TPDb set link, and original dimensions;
- why the composition works at Plex thumbnail size;
- every relevant Plex collection and whether the option matches its installed poster family;
- a concrete description of matching traits such as typography, logo placement, framing, palette, or montage style;
- two or three inline examples from neighboring collection items when a coordinated set exists;
- an explicit warning when an option would be a one-off mismatch or would make sense only as a future collection-wide restyle.

Recommend the option that best preserves an established collection design unless its artwork or resolution is materially worse.

After the two pitches, offer these actions:

1. Apply option 1.
2. Apply option 2.
3. Generate two custom poster alternatives.

Do not change Plex until the user selects option 1 or 2. If the user asks to repitch both, replace both choices; if they ask to repitch one, preserve the other and replace only the requested choice. A repitch still presents exactly two replacement options and remains pending in the approval queue.

## Generate Custom Alternatives

When the user chooses the custom-generation action, read and use the installed `imagegen` skill with its built-in image generation tool. Generate exactly two distinct 2:3 portrait movie posters, one tool call per poster. Base both designs on the title's identity, the current poster, and the visual language of relevant Plex collections, but give the two concepts meaningfully different compositions. Avoid watermarks and unrelated branding. If title text is included, require the exact title and inspect spelling; retry once with a targeted correction or present it honestly as textless when necessary.

Show both generated posters inline and pitch each with its dimensions, thumbnail readability, design concept, and precise collection-fit analysis. Generated art has no TPDb creator or set; label it clearly as custom. Stop again for the user to choose generated option 1 or 2 or request a generated repitch. Do not apply generated artwork automatically.

## Apply A Selection

After explicit selection, match the exact Plex title and year again. Apply only the chosen original TPDb asset with:

`POST /library/metadata/{ratingKey}/posters?url={encodedAssetUrl}`

For a selected generated poster, upload the chosen local PNG/JPEG as the binary request body to the same poster endpoint with the correct image content type. Do not upload the unselected generated alternative.

Use the local Plex token at runtime and never print or store it. Verify both:

1. `metadata_items.user_thumb_url` is an `upload://posters/...` value using Plex SQLite read-only.
2. Plex serves the selected poster at the expected adequate dimensions.

Only after the poster change and both verifications succeed, remove the movie from the pending queue:

```powershell
pwsh.exe -NoProfile -ExecutionPolicy Bypass -File "skills\plex-movie-poster-repair\scripts\Update-MoviePosterApprovalState.ps1" -Action Remove -RatingKey <ratingKey>
```

Keep it pending if application or verification fails so the user's unresolved decision is not lost.

Update every applicable collection record's poster history and `Updated at` date when the movie is using a tracked collection set. Do not refresh libraries, edit unrelated metadata, or invoke Arr/qBittorrent.
