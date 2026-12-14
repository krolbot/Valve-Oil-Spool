# Proposal

## Why

Creating a Spoolman filament from a scanned tag is blocked by required density even for common materials. The user should not have to look up an approximate density each time, while preserving accurate values already recorded in Spoolman.

## What Changes

- Prefill new-filament density from an unambiguous exact Spoolman match; when unavailable, offer an editable, clearly approximate material preset matching Spoolman's built-in common-material values.
- Keep conflicting exact-match values unresolved and never overwrite manual input or an existing filament during editing.
- Publish a new signed Android release with an incremented version and the existing application identity.

## Capabilities

### New Capabilities
- `spoolman-filament-creation`: Density sourcing and validation when creating a filament from an NFC-import draft.

### Modified Capabilities
None.

## Impact

`lib/ui/spoolman/spoolman_import_page.dart`, its localized strings, OpenSpec; the existing signed APK workflow, version metadata, and GitHub release. Spoolman server data is not changed except through a future user-initiated create action in the app. No printer or physical NFC actions are needed for development or publication.
