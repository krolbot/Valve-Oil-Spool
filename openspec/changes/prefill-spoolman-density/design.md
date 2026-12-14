# Design

## Context

The only `createFilament` production caller is `SpoolmanImportPage`; the generic Spoolman editor updates existing records. `_prefillDensity` already respects manual edits, exact matches and conflicts but special-cases ELEGOO PETG and otherwise leaves new filaments blank. See `proposal.md` for the user problem. Previous `unify-single-spool-color` and `import-nfc-spoolman` changes forbid generic estimates; this user request intentionally supersedes that restriction for exact common-material names.

## Goals / Non-Goals

**Goals:** Reuse the current form's prefill lifecycle and validation. Show the difference between a material estimate and a verified density. Release with the existing signed workflow.

**Non-Goals:** Changing existing Spoolman filament records, filling approximate density for unrecognized compounds, modifying Spoolman or the printer, installing or testing on the phone.

## Decisions

- Use Spoolman 0.26 built-in material values from [`client_v2/src/lib/data/materials.ts`](https://github.com/Donkie/Spoolman/blob/bdb92b17935b20cead4469ed57c9b7405edfdf4f/client_v2/src/lib/data/materials.ts), in g/cm³. Exact case-insensitive material name only; no `startsWith` for PETG-CF/PETG Pro. No new dependency or network preset fetch. Preserve saved exact density first and conflict handling; otherwise use a built-in material value. Remove the now redundant ELEGOO-only branch if the same PETG value applies, and keep the generic estimate visibly labeled. This source is Spoolman's approximate material catalog, not a Gecsalit product sheet.
- Keep validation and the current create journal/write ordering unchanged. No backfill or migration of server data. Generic editor keeps its saved fields untouched.
- Bump `pubspec.yaml` marketing/native version and the existing signed workflow's version/asserted artifact name/metadata together. Use the existing permanent signer, CI and GitHub Releases. Never build release APK locally or add tests under the project's explicit test ban.

## Risks / Trade-offs

- Approximate density can shift filament usage calculations → show it as approximate and keep it editable before create; prefer exact saved data.
- Upstream defaults can change → pin the upstream source revision above and update only upon a later deliberate change.
- Runtime interaction on physical hardware is user-owned → verify source, analyzer, CI, signed artifact and public release bytes without touching the printer or NFC tag.
