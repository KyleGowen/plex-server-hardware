---
name: update-homarr
description: Check for and apply updates to Kyle's Homarr Docker container, recreate only Homarr when its configured image digest changes, verify stack health, and update Homarr documentation and the service version ledger. Use when the user asks to check, update, upgrade, pull, or install Homarr.
---

# Update Homarr

Use `GPT-5.6 Sol` with `medium` reasoning when selecting a model for this task. A skill cannot switch its own model; do not stop solely because the task was launched on another capable model.

## Workflow

Homarr is on hold. When the helper reports `skipped_disabled`, keep the container stopped and retain the existing image and ledger entry. Do not enable the profile or retry the update.

1. For a check-only request, run `powershell -NoProfile -ExecutionPolicy Bypass -File skills\update-homarr\scripts\Update-DockerService.ps1 -ServiceName homarr -Json`.
2. For an update request, run that command once with `-Apply`; it checks the digest before changing anything.
3. When `updated` is true, read `docs/services/homarr.md`, then use `apply_patch` to update image/version details and append a dated update-history entry. The helper updates `docs/service_versions.json`.
4. When already current, do not read or edit the service document.

The helper records application version, mutable image label, source revision, and digest separately. Do not infer a Homarr release from `main` when upstream source evidence is ambiguous; failed applies retain sanitized attempt and recurrence evidence. Do not print or modify `HOMARR_SECRET_ENCRYPTION_KEY`, dashboard configuration, users, or integrations. If the helper fails, report the concise failure and stop.
