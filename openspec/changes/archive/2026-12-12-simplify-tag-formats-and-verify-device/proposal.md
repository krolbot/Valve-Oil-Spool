# Proposal

## Why

VO Spool currently exposes legacy QIDI controls beside Valve Oil, even for people who never use the old format. The connection screen also shows an untranslated instruction and offers no clear recovery when the reachable printer has no Spoolman component; the user's actual Android device and printer are available to verify these paths.

## What Changes

- Add a persistent, disabled-by-default legacy QIDI switch in Settings. Gate legacy authoring and writing, retaining saved records, export and detection without data loss.
- Name the normal format Valve Oil; hide unnecessary legacy selectors and configuration unless enabled.
- Run a designer review of the five tabs and relevant forms; correct demonstrated usability, localization and layout defects without replacing the existing brand or transport.
- Exercise the signed app through ADB and read-only printer APIs, fix reproduced application defects, add regression coverage, then publish the verified source and signed maintenance release.

## Capabilities

### New Capabilities

- `tag-format-availability`: explicit legacy opt-in across settings, authoring, NFC and saved records.
- `printer-connection`: actionable and localized Moonraker/Spoolman connection states.

### Modified Capabilities

None; this is the first OpenSpec change in this repository.

## Impact

AppState persistence, settings, tag selection/QidiPage, saved record actions, NFC landing copy, Spoolman client and screen, translations, widget fixtures/tests and release metadata. No new dependencies or NFC payload changes. Existing saved data and permanent Android signing identity remain intact. Verification excludes printer motion, heat, firmware/configuration changes, real consumption writes and unattended NFC writes. Missing printer-side Spoolman configuration is an external setup state, not permission to reconfigure the printer.