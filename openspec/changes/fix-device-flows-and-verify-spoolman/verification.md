# VO Spool 0.3.2 acceptance

Source: `4c5f1a643d4d629a2becbae1b84b07272c96b48f`.
Artifact: `VO-Spool-0.3.2.apk`, version code 8, SHA-256 `73502ab62aeb4a5592ad198bdbcf4a991339c8d61e67b026027f7fbf4272bb68`.
Permanent signing certificate unchanged. GitHub push CI `49030507248` and signed APK run `49031046258` succeeded. Flutter analysis passed; 124 tests passed.

## Installed Android verification

Installed the signed APK as an update on Xiaomi MI 9, serial `578f1795`, Android 16. The following were exercised on this candidate, not inferred from mocks:

- Valve Oil NFC read waiting: system Back cancels without exiting; explicit Cancel works; a subsequent poll starts successfully.
- Timeout in Russian and English displays localized actionable text, without `PlatformException` or a misleading QIDI prefix.
- OpenSpool Back cancellation and Snapmaker U1 explicit cancellation work.
- Saved-record write waiting can be cancelled with Back.
- English color actions are translated; four-color limit enforced.
- Saved Valve Oil record defaults to `QIDI PLA Basic`, not `QIDI QIDI PLA Basic`; four colors and the record survive process restart. The test record was deleted through the UI.
- Saved Moonraker URL survives the update/restart. Reconnection recovers after a real temporary server timeout.
- Real inventory loads, searches, paginates (31 active / 32 including archived fixtures), and shows exact total counts.
- UID-only dialog starts and cancels using Back; no physical UID reading was performed.
- Spool price edited to 13.25 through the UI, read back from the real API.
- Gross weight 875 g entered through the UI; server returned 675 g remaining with 200 g tare.
- Shared filament and vendor edits require confirmation; updated names read back from the real API.
- External-holder assignment/unassignment and loaded Box slot assignment/unassignment were executed through the UI. Exact printer state was read back. Assigning loaded slot 0 set the active Moonraker spool; clearing it removed active accounting.

## Real printer/backend verification

The actual Moonraker had a connected Spoolman 0.27.1 and `vo_spoolman` module when inspected in this run. No installation/configuration rewrite or printer restart was needed or performed by this task.

Created one dedicated test vendor, one filament and 32 spools through the printer's real Moonraker proxy. Used the application's actual Dart `SpoolmanClient`, not a substitute transport, to verify pagination without duplication, search, archive inclusion, spool edits, stale-field conflict rejection, gross-weight measurement, UID binding and duplicate-UID rejection, external/Box assignment, active accounting selection, clearing and archived-spool assignment rejection.

UID `FA032032` was an explicitly synthetic API fixture, not evidence of physical NFC reading/writing. No extrusion, motion, heating or print job was started. Active accounting selection is verified; physical consumption during printing is not claimed.

Created nine temporary extra-field definitions and verified real API round-trips for text, integer, float, integer range, float range, datetime, boolean, single choice and multiple choice; partial updates preserved other extra values and explicit null cleared a value. Actual Spoolman data mapped to four colors and U1 nominal weight/diameter/temperatures; standard OpenSpool correctly rejected lossy multicolor conversion.

Deleted all 32 fixture spools, their filament/vendor, and all nine temporary field definitions; exact readback restored the original empty inventory/field registry. Printer assignments are empty, active spool is null, pending consumption reports are empty, and Spoolman is connected.

## Remaining Android boundary

Preparation reached the format selector and Valve Oil material picker but was interrupted by a competing Tunnly controller on the same physical phone. Foreground changed to `io.tunnly.app.updaterqa` / `io.tunnly.app`; subsequent UIAutomator dumps repeatedly exited 137. The owner reserved the phone for VO Spool, but conflicting control continued; input stopped rather than killing another task's automation.

Still pending on the installed candidate: complete preparation/reopening of Valve Oil, OpenSpool and U1 from the inventory; edit custom fields and inspect archived-assignment protection through the Android UI. Those contracts have client/widget/backend evidence, not completed device evidence. Test-only English language and four-color draft still require UI restoration when exclusive device access is available.

The owner explicitly excluded physical NFC tags for this continuation. Physical NFC read/write, physical UID association and Box RFID recognition are not claimed.

Evidence: local `vo-spool-032-evidence/` contains screen XML/PNG captures, extended-client log and cleanup readback. The OpenSpec change stays open until the remaining device paths and preference restoration are complete.
