# Tasks

- [x] 1. Fix record names, color localization and NFC wait cancellation/error handling across callers; add targeted tests and run analysis/tests.
- [x] 2. Inspect the authorized real printer Spoolman integration, preserving live settings and inventory. The real integration was already connected; no configuration rewrite was needed.
- [x] 3. Build the signed candidate via GitHub and test corrected flows on MI 9.
- [ ] 4. Finish every exposed Spoolman action on Android: tag preparation for all formats, custom-field editing and archived protection. Inventory/edit/measure/vendor/filament/UID-cancel/slot actions passed; all test records and fields were removed and original assignments restored. Restore test-only language/color preferences after exclusive device access returns. Physical NFC is excluded by the owner's follow-up.
- [x] 5. Publish verified source and signed CI artifact; record exact acceptance boundaries in verification.md. Source is on main, candidate is installed; no claim of complete device acceptance.
