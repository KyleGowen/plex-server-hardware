---
name: summarize-thermal-evidence
description: Analyze newly closed Plex thermal sensor logs, append compact findings to the committed thermal evidence summary, and delete only raw CSV/JSONL files whose exact processed record is verified on origin/main. Use for the scheduled biweekly thermal evidence rollup or when the user asks to consolidate thermal crash logs.
---

# Summarize Thermal Evidence

## Scope

Maintain `docs/thermal_evidence_summary_2026-10-02_through_2026-11-17.md` as the durable low-footprint evidence record. Raw evidence lives under `docs/crash_logs/thermal/` and remains ignored by Git.

This workflow is authorized to delete only raw `libre-sensors-*.csv` files and their same-stem `.jsonl` copies after all verification gates pass. Do not delete metadata, `latest-sensors.json`, active files, unmatched files, or evidence outside that directory.

## Workflow

1. Read `AGENTS.md` and `docs/thermal_monitoring.md`. Do not load raw logs manually.
2. From `C:\plex-server`, run the deterministic preparation helper:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File skills\summarize-thermal-evidence\scripts\Invoke-ThermalEvidenceRollup.ps1 -Prepare -Json
```

3. If `new_csv_count` is greater than zero, append the returned `markdown` exactly once to the summary using `apply_patch`.
4. Validate the summary with `git diff --check`. Scan the changed summary for secrets, stage only that file, commit with a concise dated thermal-evidence message, and push `main` to `origin`.
5. Verify the pushed commit is both local `HEAD` and `origin/main`, then run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File skills\summarize-thermal-evidence\scripts\Invoke-ThermalEvidenceRollup.ps1 -DeleteProcessed -ExpectedCommit <40-character-commit-sha> -Json
```

6. If there are no new files, do not create an empty summary entry or commit. Use the current clean, already-pushed `HEAD` for `-DeleteProcessed`; this safely retries cleanup of previously summarized files.
7. Report the capture range, key thermal findings, commit, deleted file count/bytes, skipped files, and any blocker. Keep output compact.

## Safety Gates

- Never summarize or delete a file modified within the last 15 minutes.
- The helper analyzes CSV only; JSONL is a duplicate representation and is paired by exact stem.
- Every processed CSV receives an exact filename and SHA-256 marker in the committed summary. Paired JSONL size and timestamp are recorded in the same marker.
- Deletion requires a clean summary, exact local commit, and matching `origin/main` commit.
- A CSV hash mismatch, JSONL size/timestamp mismatch, active file, missing marker, push failure, dirty summary, branch mismatch, or remote mismatch must skip deletion.
- Preserve unrelated working-tree changes. Never stage, commit, reset, clean, move, or delete them.
- Do not claim thermal causation when the data only establishes correlation or elevated temperatures.

