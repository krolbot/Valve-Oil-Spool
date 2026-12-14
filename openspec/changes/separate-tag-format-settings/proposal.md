# Proposal

## Why

Tag settings currently combine OpenSpool and Snapmaker U1 into one switch, while enabling legacy QIDI writing requires opening another screen. These are three independent decisions and should be visible together.

## What Changes

- Replace the combined format switch with independent OpenSpool and Snapmaker U1 switches in Settings → Tags.
- Move the legacy QIDI write switch onto that same page and remove the legacy settings screen.
- Keep imported QIDI CFG management available from the legacy tag editor, where the material list is used.
- Preserve existing saved format preferences, imported CFG, saved records, and read/export paths across upgrades.

## Capabilities

### New Capabilities

None.

### Modified Capabilities

- `tag-format-availability`: Independent opt-ins and direct legacy QIDI control with preserved legacy configuration.

## Impact

Settings UI, tag-format selection, app preferences migration, saved-record navigation, legacy tag editor and localization. No NFC/Spoolman protocol changes, external dependencies or automatic release.
