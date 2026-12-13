# Tasks

## 1. Android discovery

- [ ] 1.1 Route foreground NFC intents to `flutter_nfc_kit` without intercepting background tags or active polling; verify Android compilation in the existing CI build path.

## 2. Shared reading

- [x] 2.1 Reuse the polled-tag conversion and decoder for stream-discovered tags without calling `finish` on the event path; verify with `flutter analyze` and existing project checks.
- [x] 2.2 Show discovered tags on the home screen through the existing scan result, ignore events when another route or operation owns NFC, and verify navigation and operation-guard source paths plus existing checks.
