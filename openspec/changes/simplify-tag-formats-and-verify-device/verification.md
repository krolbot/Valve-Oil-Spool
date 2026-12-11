# Device and design findings

## Baseline

Source `daae9bb8af1940761e5529520db64293da56888a`, signed APK 0.3.0, installed through authorized ADB onto Xiaomi MI 9 (Android 16, 1080×2340). The five top-level tabs were opened and captured. The user's Moonraker `/server/info` responded with Klipper ready and no `spoolman` component. Connecting from the actual app reproduced a generic 404, an English status placeholder and inventory controls despite unavailable inventory. No printer data/configuration was changed.

## Designer review disposition

The named designer profile inspected pixels of all five baseline Android tabs and read related source. Parent corrections:

1. Legacy opt-in, default Valve Oil naming and saved-record write guard.
2. Initial invalid URL errors shown even before a client exists.
3. Missing Spoolman classified using actual Moonraker component information; unusable inventory controls hidden.
4. Typed keys preserved while editing; stored credentials scoped on connection submission.
5. Clipped horizontal format selector replaced by a full-width dropdown.
6. English/duplicate setup placeholders removed; optional key label shortened.
7. Consistent tap-then-present NFC instructions; duplicate idle notices and block/key implementation details removed from landing view.
8. OpenSpool draft retained across family selection through the existing widget state.
9. Spoolman profile picker begins with an explicit unselected action, not an apparently selected default.
10. Assigned slots have check icons/accessibility labels; confirmations name assign versus clear.
11. Snapmaker uses one Save and check action against validated current fields; editing clears stale displayed status.

No new dependencies, payload layouts, discovery service or printer reconfiguration. Successful inventory/mutation paths remain fixture-tested because live Spoolman is not configured. Physical NFC writing and real consumption accounting are not acceptance claims for this pass.

## Verification

Focused tests cover preference upgrade/restart, legacy read and blocked record write, draft retention, credential binding, initial URL errors and absent/present component classification. Combined local acceptance: Flutter analysis reports no issues; all 116 non-hidden tests pass with concurrency 1; strict OpenSpec validation passes. Changed-APK device acceptance remains pending until installation of the CI-built candidate.
