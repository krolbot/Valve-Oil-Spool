# Tasks

## 1. Legacy format availability

- [x] 1.1 Add persistent disabled-by-default legacy preference and normalize old selections; verify load, toggle and restart tests without deleting data.
- [x] 1.2 Gate legacy authoring/configuration and saved-record writes, retain read/import/export, and consistently name Valve Oil; verify UI and NFC-transport regression tests and update user documentation.

## 2. Device and designer findings

- [x] 2.1 Reproduce safe app flows on authorized Android and printer, classify failures, and record actual evidence including missing printer-side configuration.
- [x] 2.2 Correct confirmed connection/error/localization and designer usability defects in existing widgets; add focused regressions including RU/EN narrow/enlarged layouts and update connection guidance.

## 3. Combined acceptance and delivery

- [x] 3.1 Run final Flutter analysis/tests and strict OpenSpec validation against the combined candidate; reconcile all named designer findings and record results.
- [x] 3.2 Publish source, build the signed maintenance APK through existing GitHub workflow, verify package/version/signer/checksum, install via ADB and exercise restart/settings/tag/connection/navigation flows; have designer inspect final actual screenshots.

## Workflow follow-up

- Sync and archive the verified change, publish the final planning state, and provide the release link with actual device findings.
