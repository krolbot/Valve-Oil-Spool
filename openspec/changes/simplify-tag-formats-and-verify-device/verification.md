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

Focused tests cover preference upgrade/restart, legacy read and blocked record write, draft retention, credential binding, initial URL errors and absent/present component classification. Combined local acceptance: Flutter analysis reports no issues; all 116 non-hidden tests pass with concurrency 1; strict OpenSpec validation passes. The first CI-built candidate (source `e63baf2a67e7b0ecfc22a0732b19a2b435605987`) failed real-device persistence: R8 renamed `kotlin.coroutines.Continuation` to `a5`, while generated SharedPreferences JNI bindings still requested the original full descriptor. APK DEX inspection confirmed the mismatched `getAll(String,List,a5)` signature; Android reported `NoSuchMethodError`. Inspecting the JNI library's complete Kotlin bridge also identified name-based lookups for coroutine intrinsics, Result/Failure and Unit; retaining only registrar parameter types was insufficient. The application release rules now retain the exact Kotlin runtime classes and members used by that bridge, without disabling shrinking or editing dependency source. The APK workflow rejects candidates missing those DEX descriptors. Final acceptance requires the rebuilt signed APK, persistence after process restart and clean application logs.
