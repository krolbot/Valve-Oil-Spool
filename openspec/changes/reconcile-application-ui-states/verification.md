# Application state audit and verification

## Scope and method

Audited the reachable application surfaces and their shared state owners, not only the reported Spoolman screen. The companion change `simplify-spoolman-screen-states` owns inventory/setup presentation. Reviewed async completion, cancellation, navigation, persistence and recovery paths. No external dependency or printer configuration changes belong to this correction.

## Findings resolved

- Startup exposed default selections before preferences finished loading. The shell now waits; a failed load is an explicit retryable error, and failed-load defaults cannot overwrite stored preferences.
- The NFC waiting dialog closed immediately on detection although reading/writing/verification was still active. The shared modal now follows the complete exclusive operation. Waiting remains cancellable by Back or Cancel; after detection it instructs the user to keep the tag in place and cannot falsely imply cancellation of an active write.
- The result card was labelled as a read even after a verified write. Both format families now use the accurate generic `Tag data` heading; operation-specific success messages remain distinct.
- A record-file failure looked like an empty library and a later save could overwrite the unreadable file. Failed loads now preserve the file, block mutations, display an error and offer retry. Invalid entries are not silently discarded.
- Record mutations modified the visible list before disk success; concurrent whole-list writes could lose or resurrect records. Entire read/modify/persist/publish operations now run sequentially, and visible state is published only after atomic persistence succeeds. A rejected operation does not poison the queue.
- Failed loading of an imported QIDI CFG looked like no import and exposed built-in material defaults. Settings now distinguish loading/error/absence. Legacy draft actions wait for a valid list; Valve Oil remains independent.
- Failed Snapmaker preferences left editable defaults and an inert save button. Loading disables the form; failure has a retry action, and a failed future is not cached forever. A new connection check clears obsolete success/tool-head presentation.
- Spoolman mixed setup fields, inventory, empty search and printer status; failed refreshes could retain stale results. Setup is separate, the inventory has distinct loading/empty/filtered-empty/error states, and a primary success does not wait for printer diagnostics. Unknown printer slots no longer appear unassigned in the detail sheet. The sheet cannot be dismissed during an in-flight operation and later imply that a submitted mutation was cancelled.

## Complete surface matrix

| Surface / consequential overlay | State owner and exercised boundary | Evidence |
| --- | --- | --- |
| Home, bottom navigation, wide rail, Back | AppState; initial load, failure/retry, destination indices, keyboard navigation | application_states, widget, vo_design |
| NFC status | NfcService; checking/available/disabled/unsupported/error/retry/exclusive work | nfc_service, vo_design |
| Format selector | AppState; Valve Oil, opt-in legacy, OpenSpool and U1; retained drafts | legacy_and_connection_regression, vo_design |
| Valve Oil / legacy read and write | QidiPage, QidiListsStore, NFC owner; read/write/error/offline save, CFG failure, four colors, UTF-8 limits | application_states, vo_design, qidi_tag_service, qidi_valve_oil, valve_oil_color_persistence |
| Material picker, RGB and alpha dialogs | Local dialog draft; filter/no results, selection, invalid HEX, cancel/apply | valve_oil_material_picker, vo_design |
| OpenSpool / U1 read and write | OpenSpoolPage; profile/tier, read result, write verification, save and independent Wi-Fi sending | legacy_and_connection_regression, openspool_tag_service, vo_design |
| NFC operation modal | NfcService; waiting cancel/Back, detection, active work, completion, late poll fencing | nfc_wait_dialog, nfc_late_poll, flutter_nfc_transport |
| Record library | RecordRepository; loading/empty/error/retry/populated, corruption preservation, failed writes, concurrent writes | application_states, record_repository, vo_design |
| Record detail, rename/delete, native import/export dialogs | Repository and route state; cancel, rename/delete, serialization, write/export/send availability and errors | vo_design, tag_record, record_repository, codec suites |
| Settings, language, legacy opt-in | AppState, QidiListsStore; persistence, load error/retry, CFG import/reset, independent format support | application_states, legacy_and_connection_regression, qidi_cfg_parser, vo_design |
| Version, source link, framework license route | Existing platform/framework owners; version fallback and guarded URL launch inspected; no state-owner change | Source inspection; settings renders |
| Snapmaker connection form | Settings store/status service; load/error/retry, validation, current-value save/check, clearing stale success | application_states, legacy_and_connection_regression, vo_design |
| Snapmaker send and overwrite confirmation | Dialog and service; load/error/retry, selection, confirmation, send/error, return | snapmaker_service, vo_design; physical printer action excluded |
| Spoolman setup/edit connection | Secure connection store, page; restoration, validation, credential URL binding, edit cancel | spoolman_states, spoolman_widget, spoolman_integration, legacy_and_connection_regression |
| Spoolman inventory/search/archive/pagination | Page/client; initial load, empty, filtered-empty/reset, error/retry, no stale list, independent printer request | spoolman_states, spoolman_client, spoolman_integration |
| Find by tag / UID dialog | NFC session and lookup generation; match/archived/unknown/error/cancel/retry/disposal | spoolman_tag_lookup; native response mocked, physical NFC excluded |
| Spoolman detail / printer slots | Detail/client; unknown versus assigned, status retry, archived constraints, fresh preflight and in-flight operation guard | spoolman_states, spoolman_integration, spoolman_client |
| Spool/filament/vendor editor and shared-data confirmation | Editor/client; typed fields, false/zero/null/ranges, no-op save, conflicts, readback | spoolman_integration, spoolman_field_coverage |
| Weighing, UID linking, slot assignment confirmations | Existing detail/client owners; validation, cancellation, acknowledged mutation and readback inspected | Client/integration tests; prior hardware evidence is not claimed for this candidate |
| Prepare tag, format/profile choice and pushed tag form | Detail, existing tag forms; explicit selection, return, field mapping without physical-write claims | spoolman_integration, vo_design |

Test names above refer to `test/<name>_test.dart`.

## Executed verification

Execution locus: Linux development host, repository working tree based on `e1ed113969beccd25d016676e6cd0278fd4a00a2`, Flutter 3.47.7.

- `flutter analyze --no-pub`: exit 0, no issues.
- `flutter test --no-pub --reporter expanded`: exit 0, **149 tests passed**, including all new regression files under normal discovery.
- Rendered the maintained screen inventory and new failure/Spoolman state cases in RU/EN, at 390px normal text and 320px with 1.4x text; setup also tested at 1.5x. The widget framework reported no layout exceptions. Captures are fixture-backed Flutter renders, not screenshots from an installed Android release.
- Focused review of the eight new setup/inventory/error captures found no overflowed actions or mixed-language states. A reported single-line URL truncation is the standard horizontally scrollable text field, not data truncation or a disabled edit control; it was not treated as a blocker.
- Existing release signing, credentials, tag wire formats, legacy records and printer safety checks remain unchanged.

## Source publication

Implementation commit `76cd2c8f787e97b33ecb3652b79bf90d7ada3ca7` was fast-forward pushed to `origin/main`; an exact remote-ref read returned the same SHA. This publishes source, not a new installed APK.

## Hardware boundary

No physical NFC tag was used. No new device, native file-picker, physical printer mutation or signed-APK acceptance is claimed by this change. Those boundaries cannot be substituted with mocked transports or historical acceptance of another release. Phone input was not attempted while a conflicting automation session was known to own the device.
