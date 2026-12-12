# Proposal

## Why
Real-device testing found duplicate brand names, untranslated color actions and no way to cancel NFC waiting. Full Spoolman acceptance requires the user's actual printer rather than fixtures.

## What Changes
- Correct default record naming and RU/EN color actions.
- Provide safe cancellation of NFC waiting and actionable timeout/error text.
- Configure the authorized printer integration using its supported setup and test inventory/editing/measurement/tag preparation/assignment with isolated test records.

## Capabilities
### New Capabilities
- `tag-operation-feedback`: Naming, localized actions and cancellable NFC waiting.
### Modified Capabilities
None; existing printer-connection behavior is verified against real services.

## Impact
Flutter record repository, localization, NFC session transport/owner, affected screens and tests. Existing GitHub signing workflow remains. Printer integration configuration and separate test records are authorized; no physical extrusion, motion, heating or modifications to user inventory.
