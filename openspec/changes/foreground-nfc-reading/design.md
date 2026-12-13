# Design

## Context

The installed `flutter_nfc_kit` already exposes Android `tagStream` and `FlutterNfcKitPlugin.handleTag(Tag)` for foreground dispatch. The existing decoder reads through the plugin's selected tag technology, but the explicit scan path starts by polling; no foreground dispatch is configured. See proposal.md.

## Goals / Non-Goals

**Goals:** Reuse the same decoder, result page and NFC-operation exclusion for detected tags and button-initiated scans.

**Non-Goals:** Background app launch on tag presentation, default app selection for tags, or automatic writing. Physical tag checks are user-owned.

## Decisions

- Use the plugin's documented Android foreground-dispatch pattern in `MainActivity`, scoped to the resumed Activity. Subscribe to `tagStream` on the home screen and consume only while that route is current. Do not add a competing NFC library or an Android `TAG_DISCOVERED` manifest handler.
- Share tag-to-info conversion and payload decoding between the explicit poll and discovered-tag path. Streamed tags must not call `poll` or `finish`: the plugin already selected the tag technology and explicitly forbids `finish` in event mode.
- Keep `NfcService.runExclusive` as the operation owner. Drop foreground events during an active explicit operation and never navigate after the home route is covered or disposed.

## Risks / Trade-offs

- Plugin dispatch can deliver a tag before Flutter subscribes on a cold launch → only active foreground reading is promised; the explicit Read tag action remains available.
- Unsupported tags or removed tags can fail decoding → show the same unreadable result and UID lookup as a manually detected tag.
