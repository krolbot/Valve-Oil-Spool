# Proposal

## Why

Reading a tag in VO Spool currently ends at a local preview or lookup of an existing Spoolman spool. It does not let a phone act as a Spoolman reader or add a new spool from the decoded tag, so the intended NFC-to-inventory journey stops halfway.

## What Changes

- Report a physical tag read to Spoolman's reader endpoint when a connection is configured; expose the reader's stable identity for pairing and do not create on a passive read.
- Offer an import action for decoded Valve Oil, QIDI, OpenSpool and U1 tags. Reuse an existing spool if the UID is linked; otherwise review decoded properties and create/link a new spool with explicit confirmation.
- Reuse exact matching vendor/filament records, ask only for Spoolman-required values absent from the tag, and keep ambiguous matches and partial writes recoverable without silently duplicating inventory.
- Keep local saved records, physical tag data, printer assignments and manual NFC operations unchanged.

## Capabilities

### New Capabilities
- `spoolman-nfc-import`: Reader reporting, existing-tag resolution and explicit creation of a spool from a decoded NFC tag.

### Modified Capabilities
None.

## Impact

Scan result, Spoolman client and import route, format mapping and UI translations; Moonraker Spoolman proxy (`/v1/tag/scan`, `/v1/vendor`, `/v1/filament`, `/v1/spool`, `/v1/spool/{id}/tag`). Direct crypto dependency for a hashed local pending-import key; no server configuration. No physical or live-server mutations during development.
