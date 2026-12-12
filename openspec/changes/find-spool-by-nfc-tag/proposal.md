## Why
VO Spool can link a hardware UID to a selected spool, but cannot open that spool when the user scans its tag.

## What Changes
Add an explicit NFC lookup action to the connected Spoolman page. Reuse the native UID-only dialog and Moonraker proxy with the documented GET /v1/spool?tag= filter. Open the existing detail sheet for a match, including archived spools, and provide localized not-found/error feedback.

## Capabilities
### New Capabilities
- `spool-tag-lookup`: Find and open an existing Spoolman spool by hardware UID.
### Modified Capabilities
None.

## Impact
Spoolman client/query, page, shared UID-dialog callers, RU/EN translations and regression tests. No dependencies, tag writes, inventory mutations, reader pairing or external scan broadcasts.
