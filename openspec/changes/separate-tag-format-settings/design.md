# Design

## Context

`SettingsPage` currently uses one `otherTagFormatsEnabled` preference for both optional NTAG formats and opens `LegacyQidiPage` for a QIDI write switch plus CFG controls. `startWrite` uses the combined preference; `RecordDetailPage` links to the legacy page when writing is disabled. `QidiListsStore` persists imported CFG separately and `ClassicEditor` already presents its material list. See proposal.md and the tag-format-availability delta.

## Goals / Non-Goals

**Goals:** Three independent top-level switches in the existing Tags section, safe upgrade of existing choices, no extra navigation for QIDI permission, and continued access to CFG controls alongside the legacy material picker.

**Non-Goals:** Changing existing NFC decode/write behavior, altering saved tag payloads, performing device operations, or publishing an APK in this change.

## Decisions

- Store separate `openspool_enabled` and `snapmaker_u1_enabled` preferences. Read each key independently; if absent, fall back to the existing `other_tag_formats_enabled` value (or false). On a successful change, persist only that format's new key. Keep the old combined key only as a read fallback for an untouched switch; once both individual keys exist, the old key can be removed. This avoids silently disabling formats previously enabled while preserving independent changes and not deriving preference from stored records.
- Keep separate saving state for all three switches and update visible values only after a successful preference write. Surface a save failure in the existing Settings snackbar. The legacy QIDI writer remains gated by its persisted switch regardless of an opened record.
- Move CFG import/replace/reset actions from `LegacyQidiPage` into the legacy branch of `ClassicEditor` near its material dropdown. Keep validation, failure messages and reset confirmation. Check persistence results in `QidiListsStore` before showing an import/reset as successful; preserve existing CFG on failed writes where possible. Do not clear persisted CFG on switch-off or during this refactor. Delete the page and redirect the saved-record shortcut to `SettingsPage`. Do not add a fourth top-level Tags row or a second QIDI configuration screen.
- In `startWrite`, show each optional NTAG format only for its own switch when writing a new tag. A scanned tag and a saved tag keep their detected/saved format even when its authoring switch is off, so existing read/edit/export access is unchanged. The Snapmaker Wi-Fi connection row remains distinct from format visibility.

## Risks / Trade-offs

- [Old combined setting on upgrade] → Per-format fallback retains its value without overwriting newer individual keys.
- [CFG actions moved away from settings] → Locate controls where the QIDI materials are selected; preserve import/replace/reset and error recovery in that editor.
- [Rapid switch taps and preference failures] → Disable the in-flight switch until its write completes; do not alter another format's displayed state.
