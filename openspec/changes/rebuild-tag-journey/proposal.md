# Tag actions

## Why

Reading a spool requires knowing its format before scanning it. Launch also restores an unrelated tab from the last session.

## What Changes

- Start with read and write actions, saved tags and Spoolman.
- Detect the format in one scan. Choose a format only for new data.
- Edit a decoded tag from its scan result with its values prefilled, then write to the same UID after review.
- Review the payload before writing, including from saved tags and inventory.

## Capabilities

### New Capabilities
- `tag-journey`: entry, scan results, preparation and write confirmation.

## Impact

Flutter routes, NFC session handling and navigation preferences. Record and tag formats stay unchanged.
