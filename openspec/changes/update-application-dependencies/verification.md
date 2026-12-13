# Dependency upgrade verification

## Scope and versions

- Flutter stable 3.50.3 (`493b58a7f990b9f69491a0116208c713946ece77`), Dart 3.14.3; CI and signed APK SDK pins synchronized.
- Direct updates: provider 6.1.6, file_picker 13.6.1, http 1.7.0. Other existing direct application packages already match the latest stable pub.dev releases.
- Added the official material_ui 1.13.0 package as required by the deprecated Flutter Material entrypoint; all application and test imports migrated together.
- Transitive dependencies refreshed by Pub, including JNI, Android preferences, file-picker platform packages, XML, parser and native asset tools.
- Kotlin 2.5.0, AGP 9.4.1 and Gradle 9.8.1. The latter two are the maximum fully supported versions in the [Kotlin compatibility matrix](https://kotlinlang.org/docs/gradle-configure-project.html); newer AGP 9.5.3 and Gradle 9.9.4 are intentionally not forced.
- No persistence, NFC format, signing identity, package ID or application version changes.

## Remaining upstream constraints

`flutter pub outdated --json` reports no outdated direct dependencies and only these constrained transitives:

- cross_file 0.3.5+5, latest 0.4.0: the latest file_picker family requires ^0.3.5+4.
- material_color_utilities 0.13.0, latest 0.13.1: exact Flutter SDK pin.
- test_api 0.7.14, latest 0.7.16: exact flutter_test SDK pin.

No dependency overrides were added. Native dependencies owned by Flutter plugins retain those plugins' supported constraints.

## Local verification

- `flutter pub get --enforce-lockfile`: passed.
- `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub --reporter expanded`: 149 passed.
- Focused font-loading regression rerun: 27 passed. Font loading moved out of individual widget tests into setUpAll; no assertions disabled.
- Independent bounded dependency/import review: no demonstrated blockers.

## Android build and publication

Verified implementation source: `ef6e2b801df0c4c7605a51697e844ff7904c9397`, read back from `origin/main`.

- [CI 49043465799](https://github.com/krolbot/Valve-Oil-Spool/actions/runs/49043465799): Linux and Windows passed. Windows now explicitly installs unzip before Flutter archive extraction.
- [Signed APK 49044150252](https://github.com/krolbot/Valve-Oil-Spool/actions/runs/49044150252): passed, including package identity, universal ABIs, alignment, permanent signer and R8/JNI runtime descriptors.
- Downloaded APK SHA-256: `bae998f8b82f6123fbdbe4d3da1519311e45281bb3a9796ad96dc62f79de0f6a`; independently matched build-info.json and verified ZIP integrity.
- Signer SHA-256: `1f71687617118ec112b1570bf71d8dc39e78a9d2c9f4dd13f098678897ce2425` (unchanged).
- Earlier build attempts failed on Maven Central HTTP 429 before compilation; the same Android source succeeded after a cooldown without repository overrides.

The verification APK retains version 0.3.3+9 and is a CI artifact, not a replacement of the published 0.3.3 release. No release publication or physical-device action is part of this dependency update.
