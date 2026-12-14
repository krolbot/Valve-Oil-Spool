# Proposal

## Why

The spool detail exposes 17 slot buttons at once and hides archiving inside the general editor. It has no way to delete a spool. The resulting screen obscures the current slot and makes routine inventory cleanup difficult.

## What Changes

- Show the spool's current printer assignment and offer one explicit action to choose a slot or remove that assignment. Offer positions A–D only in boxes confirmed online by Moonraker, plus the external position; keep existing assignments visible even when their box is offline. Distinguish physical insertion from Spoolman assignment instead of interpreting a missing mapping as an empty position.
- Expose archive/restore and permanent deletion directly in spool details, with clear confirmations and distinct consequences.
- Prevent leaving a printer slot pointing to a spool that is archived or deleted; preserve the existing assignment safeguards during printing and when a slot changes concurrently.
- Keep NFC links, material/filament/vendor editing and existing Spoolman inventory intact. Do not modify real inventory or printer state while developing this UI.

## Capabilities

### New Capabilities
- `spoolman-spool-management`: Printer slot assignment and lifecycle actions on an existing Spoolman spool.

### Modified Capabilities
None.

## Impact

`lib/ui/spoolman/spoolman_page.dart`, `lib/services/spoolman_client.dart`, localization and Spoolman documentation. Printer topology comes from `multi_color_controller.box_count` and `box_extras.boxes[*]` alongside `vo_spoolman.spools`. Deletion uses Spoolman's existing `DELETE /v1/spool/{id}` through the Moonraker proxy; archiving uses its existing spool PATCH endpoint. No new dependencies or printer commands.
