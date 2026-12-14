# Tasks

## 1. Spoolman density form

- [x] 1.1 Replace the ELEGOO-only fallback with exact common-material density presets from Spoolman's pinned built-in list, preserving exact saved density, conflict, manual-edit and unknown-material precedence; inspect create/reuse/update callers and run `flutter analyze` (no tests).
- [x] 1.2 Label preset values as approximate in the form, localize the label, and verify source inspection and `flutter analyze` show the label only for material presets, not exact saved data or user input.

## 2. Signed release

- [x] 2.1 Advance `pubspec.yaml` and the existing signed workflow's version/assertion/artifact metadata to the next unused version; verify the staged diff, release inventory and exact-source CI after normal push.
- [x] 2.2 Run the signed GitHub Actions workflow once for the frozen source, verify the permanent signer, package, native version, SHA-256 and artifact bytes, then publish and read back the public GitHub Release and APK checksum. Do not install on a phone or touch the printer/NFC hardware.
