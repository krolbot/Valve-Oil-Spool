# Tasks

## 1. Spoolman reader

- [x] 1.1 Add a stable locally persisted reader identity and scan reporting via the existing Moonraker proxy with `create:false`; verify with Flutter analyzer and review endpoint/body against Spoolman v0.27.1 source.
- [x] 1.2 Report physical reads from the scan result without hiding the decoded result on network failure; show matched spool/filament and pairing identity; verify analyzer and both manual/foreground entry call sites by source review.

## 2. Import

- [x] 2.1 Map Valve Oil, QIDI, OpenSpool and U1 decoded properties to a reviewed import draft; verify mapping and missing-value behavior against each production decoder by source review and analyzer.
- [x] 2.2 Resolve exact existing vendors/filaments and create new ones only with confirmed required values; verify payload schemas against Spoolman v0.27.1 and analyzer.
- [x] 2.3 Add explicit create/link flow with UID recheck, confirmed spool ID retention, link-only retry and uncertain POST recovery; verify analyzer, source review for no automatic retry and no NFC write, and existing permitted checks.
- [x] 2.4 Update only necessary UI translations and product documentation for the scan/import flow; verify rendered labels at call sites and repository diff.

## 3. Integration

- [x] 3.1 Run permitted Flutter analyzer and existing checks, inspect the complete staged diff, and validate the OpenSpec change; verify all checks finish successfully.
