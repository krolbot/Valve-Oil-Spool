# Tasks

## 1. Independent format preferences

- [ ] 1.1 Replace the combined NTAG preference with independently saved OpenSpool and Snapmaker U1 values; retain the old combined value as fallback for upgrades and verify all affected production callers and the default disabled state by source review and Flutter analysis.
- [ ] 1.2 Render exactly three top-level switches in Settings → Tags, including the direct QIDI switch; handle disabled-in-flight and failed-save states; verify no extra QIDI navigation row remains and Flutter analysis passes.
- [ ] 1.3 Update the new-tag format picker to gate OpenSpool, Snapmaker U1 and legacy QIDI separately while preserving scanned/saved-format paths; verify each combination in source and build the Flutter debug bundle without running tests.

## 2. Legacy configuration without its own screen

- [ ] 2.1 Move QIDI CFG import/replace/reset into the legacy tag editor near material selection; preserve CFG storage, validation, reset confirmation and failure recovery, including checking persistence results before reporting success; verify those paths by source review and Flutter analysis.
- [ ] 2.2 Delete the obsolete legacy settings page, route saved-record setup to Settings, remove dead references and obsolete translation keys while retaining needed English display strings; verify repository-wide references, Flutter analysis, and debug bundle build. Do not perform NFC or device operations.
