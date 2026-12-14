# Design

## Context

`_SpoolDetail` currently renders 17 slot buttons in a `Wrap`; its confirmation, printing warning, optimistic slot check and printer read-back live in `_bind`. `SpoolmanEditor` already supports `archived`, but the action is buried in a long form. The client exposes generic PATCH, but no spool deletion method. Spoolman provides `DELETE /v1/spool/{id}` and PATCH `archived`; deleting a spool unlinks its tags (Spoolman API, pinned source linked in `docs/spoolman.md`). The application routes these requests through Moonraker. Neither feature should trigger a real printer/NFC operation during development.

## Goals / Non-Goals

**Goals:** Keep the existing printer write path and guards while making assignment state legible; make archive/restore and delete discoverable without a second, conflicting archive control. Verify outcomes before closing the detail.

**Non-Goals:** Bulk inventory editing, deleting filaments or vendors, rewriting NFC tags, changing slot numbering or issuing actual commands to a printer during development.

## Decisions

1. Replace the detail-page slot `Wrap` with current assignments and a single `Назначить слот`/`Изменить слот` action. Read `multi_color_controller.box_count`, `box_extras.boxes[*].is_online` and each online position's `box_inserted` with `vo_spoolman.spools`; reject missing, contradictory or malformed topology rather than guessing. The chooser groups A–D under only confirmed online boxes (Box 1 = slots 0–3), plus the external slot 16. Label Spoolman assignment and physical insertion separately: an absent mapping means no Spoolman assignment, not a physically empty holder; `loaded_slot` is neither. Continue to show existing assignments in offline boxes and allow explicit removal after fresh assignment/topology and printing guards, but do not offer offline boxes for a new assignment. Existing `_bind` owns final confirmation, printing warning, unchanged-occupant check and `assignSlot` read-back; recheck box availability immediately before a new write. If printer state is unavailable, show unknown plus refresh, not an empty slot as though confirmed.
2. Add direct `В архив`/`Вернуть из архива` and `Удалить катушку` actions below the edit controls. Remove the `archived` switch from the generic editor to keep a single understandable lifecycle path. Preserve the same client `patch('spool', id, {'archived': value}, expected: spool)` so concurrent archive state is checked. Before archiving or deleting, read current printer assignment across all 17 possible slot IDs, including offline boxes; if a slot holds this spool or the state is unavailable, block rather than leave a dangling reference. Restore requires no slot read. This deliberately does not unassign a physical printer on the user's behalf.
3. Add a dedicated, ID-validated `deleteSpool` client method using the Moonraker proxy. Re-read the spool before sending DELETE and reject a changed snapshot; read printer state again after confirmation and require no assignment. After DELETE, read the exact spool ID: 404 confirms absence; any other response or failure reports an unknown/failed outcome and keeps the detail open. Do not retry DELETE blindly. Confirm in the UI with the spool number, permanence and NFC-link consequence; do not claim its filament/vendor were deleted. A blocked or uncertain request must not be presented as success.
4. Localize new visible strings through the existing `LText`/translation mechanism. Keep checks limited to formatting, `flutter analyze --no-pub`, a non-APK debug bundle, and strict OpenSpec validation; no test files, test runs, physical NFC or live Moonraker mutations. The user keeps APK issuance and on-device verification.

## Risks / Trade-offs

- Printer and Spoolman are separate systems, so the slot check and archive/delete cannot be atomic. Re-read immediately before the write and refuse on uncertainty; a concurrent external assignment after the check remains possible.
- Requiring printer state to archive/delete means cleanup cannot proceed through this UI when the printer is unavailable. This is intentional to avoid orphaning an assigned slot; the user can retry when state returns.
- A lost delete response is ambiguous. Read back the specific record before declaring success; otherwise show a refresh-needed error, never a success message.

## Migration Plan

No schema or data migration. Existing archived spools and NFC links remain untouched until the user performs an action. Source-only delivery; no APK release.
