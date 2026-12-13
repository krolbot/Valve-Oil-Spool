# Proposal

## Why

With VO Spool open, holding a tag to the phone does not read it; the user must tap Read tag first. Android currently handles the tag instead of the app.

## What Changes

- Read a detected tag directly on the home screen while the app is in the foreground, without tapping Read tag.
- Show the same result and available actions as an explicit scan.
- Keep explicit reading, writing and all other NFC operations separate; detection never starts a write.

## Capabilities

### New Capabilities
- `tag-discovery`: Foreground NFC tag discovery and handoff to the existing scan result.

### Modified Capabilities
None.

## Impact

Android `MainActivity`, the existing `flutter_nfc_kit` stream, NFC transport, tag decoding and home screen. No new dependency or background NFC access.
