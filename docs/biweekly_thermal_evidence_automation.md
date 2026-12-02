# Biweekly Thermal Evidence Automation

## Purpose

`Biweekly Thermal Evidence Rollup` converts newly closed high-volume sensor logs into compact, durable findings, commits and pushes those findings, and then removes only the exact raw files proven to be represented by the pushed summary.

This workflow is intentionally transactional. A raw file is not eligible for deletion merely because it is old or large. It must be closed, analyzed, recorded by exact marker in the summary, committed, pushed, and reverified unchanged.

## Schedule And Runtime

| Setting | Value |
|---|---|
| Automation ID | `biweekly-thermal-evidence-rollup` |
| Name | `Biweekly Thermal Evidence Rollup` |
| Status | Active |
| Schedule | Every other Monday at 4:00 AM |
| First scheduled run | 2026-12-07 at 4:00 AM |
| Time basis | Local host time, `America/Los_Angeles` |
| Project | `C:\plex-server` |
| Execution environment | Local project, not an isolated worktree |
| Model | `gpt-6.2-sol`, high reasoning |
| Machine-local definition | `C:\Users\Kyle\.codex\automations\biweekly-thermal-evidence-rollup\automation.toml` |

The automation definition is machine-local and is not committed. This runbook, the skill source, helper, summary, and safety contract are the repository record.

## Components

| Component | Location | Role |
|---|---|---|
| Repository skill | `skills/summarize-thermal-evidence/` | Version-controlled workflow and helper source |
| Installed skill | `C:\Users\Kyle\.codex\skills\summarize-thermal-evidence\` | Runtime skill used by Codex automation |
| Helper | `scripts/Invoke-ThermalEvidenceRollup.ps1` inside the skill | Deterministic preparation, hashing, aggregation, marker parsing, verification, and deletion |
| Durable summary | [`thermal_evidence_summary_2026-10-02_through_2026-11-17.md`](thermal_evidence_summary_2026-10-02_through_2026-11-17.md) | Compact findings and exact processed-file markers |
| Raw evidence | `docs/crash_logs/thermal/` | Local ignored CSV/JSONL sensor streams |
| Logger documentation | [`thermal_monitoring.md`](thermal_monitoring.md) | Sensor sources, format, scheduled logger tasks, and post-crash checks |

## Eligible Evidence

The preparation helper selects only `libre-sensors-*.csv` files that meet every applicable condition:

- Capture date in the filename is later than the baseline date, 2026-11-17.
- Last modification was at least 15 minutes ago.
- The file has no existing processed marker in the durable summary.
- A same-stem JSONL file, when present, is also at least 15 minutes old.

CSV is the analysis source. JSONL contains the same readings in another representation and is never analyzed as an additional sample set.

The helper ignores `latest-sensors.json`, logger metadata, active files, nonmatching files, and all unmarked evidence dated on or before 2026-11-17.

## Transaction

```text
closed raw files
    -> prepare and aggregate
    -> append compact Markdown plus exact markers
    -> validate and secret-scan
    -> commit only the summary
    -> push main
    -> verify local HEAD == expected commit == origin/main
    -> reverify each raw file
    -> delete verified CSV and same-stem JSONL only
```

### Preparation

The automation runs the installed helper with `-Prepare -Json`. Preparation is read-only. It streams newly eligible CSV files, calculates temperature/load/power/fan aggregates, checks retained crash events for the capture windows, hashes every processed CSV, and returns one compact Markdown block.

The block includes:

- Capture coverage by logger session.
- CPU hottest-core, GPU core, and GPU hotspot statistics.
- Serial-specific drive temperature statistics.
- Threshold exposure percentages.
- Retained Kernel-Power, EventLog, fatal WHEA, and HAL event count.
- One hidden deletion-authority marker per CSV.

No empty entry or commit is created when there is no new evidence.

### Commit And Push

When new evidence exists, the automation appends the returned block exactly once, runs `git diff --check`, performs a focused secret scan, stages only the durable summary, commits it, and pushes `main` to `origin`.

Unrelated working-tree changes must be preserved and must never be staged, reset, cleaned, moved, or deleted by this workflow. A push failure stops the deletion phase.

### Deletion Authority

Each marker records:

- Exact CSV filename.
- CSV SHA-256.
- Exact same-stem JSONL filename, when present.
- JSONL byte length and UTC modification timestamp.

Before deletion, the helper requires all of the following:

- Current branch is `main`.
- The durable summary is clean.
- Local `HEAD` matches the full expected commit SHA.
- `origin/main` matches the same SHA.
- CSV is still at least 15 minutes old and its SHA-256 still matches.
- Paired JSONL is still at least 15 minutes old and its size and modification timestamp still match.
- Resolved paths remain inside `docs/crash_logs/thermal/`.

Only then may the helper delete that CSV and its verified same-stem JSONL. A mismatch skips that pair without weakening checks for other pairs.

## Baseline State

The initial summary was created on 2026-12-02 from 11 CSV files and 11 matching JSONL files dated 2026-10-14 through 2026-11-17, totaling about 20.09 GiB. Exact markers for those 11 pairs are committed in the summary.

At automation creation time, the raw directory contained 66 CSV/JSONL pairs. The remaining 55 older pairs were not part of the baseline review, have no markers, and are permanently outside this workflow's deletion authority unless they are deliberately reviewed and added later.

If no new evidence exists on the first scheduled run, the automation creates no empty commit. It may use the current clean, already-pushed commit to delete only the 11 baseline marker-authorized pairs.

## Failure And Recovery

| Condition | Required behavior |
|---|---|
| Active or recently modified file | Skip and reconsider on a later run |
| Unmarked or pre-baseline file | Leave untouched |
| CSV hash mismatch | Skip the pair and report `csv_hash_mismatch` |
| JSONL changed or active | Skip the pair and report `jsonl_changed_or_active` |
| Dirty summary | Stop before deletion |
| Local/remote commit mismatch | Stop before deletion |
| Commit or push failure | Preserve all raw files |
| Partial cleanup failure | Report survivors; a later run may retry only marker-authorized files |
| No new evidence | Do not append or commit; retry verified cleanup only |

The scheduled report should remain compact: capture range, key findings, commit SHA, deleted file count and bytes, skipped files, and actionable blockers.

## Validation Record

Before activation, the helper was tested against the live evidence directory:

- Preparation recognized zero new post-baseline CSV files.
- The summary parser recognized 11 processed baseline markers.
- The corrected diagnostic identifies 55 unmarked pre-baseline CSV files.
- A deliberate wrong-commit deletion test was refused before mutation.
- Raw file count stayed at 132 during the refusal test.
- Repository and installed helper copies matched by SHA-256.

The bundled skill validator could not run because Python is not installed. Manual validation covered skill frontmatter, PowerShell parsing, installed/repository helper parity, preparation behavior, and the destructive commit gate.

## Maintenance

- Keep `skills/summarize-thermal-evidence/` synchronized to `C:\Users\Kyle\.codex\skills\summarize-thermal-evidence\` after every change.
- Re-run the preparation no-op test and the wrong-commit refusal test after modifying deletion logic.
- Update this runbook and the active machine-local automation together when changing the cadence, project, model, prompt, summary path, baseline, or deletion contract.
- If the durable summary is renamed, update the helper, skill instructions, automation prompt, catalog, and this runbook in the same change.
- Do not broaden the filename pattern, evidence root, or deletion authority without explicit user approval.

