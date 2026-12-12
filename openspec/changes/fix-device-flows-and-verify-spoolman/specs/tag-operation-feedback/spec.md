# Spec Delta

## Purpose
Keep tag preparation understandable and let a user stop waiting for an NFC tag without abandoning the application.

## ADDED Requirements

### Requirement: Saved names and color actions are clear
New Valve Oil records SHALL avoid duplicating a brand already present in the material name. Existing user names SHALL remain unchanged. Color controls SHALL use the selected language.

#### Scenario: Save a branded material
- **WHEN** a material named QIDI PLA Basic is saved
- **THEN** its default name contains QIDI once

#### Scenario: English colors
- **WHEN** English is selected
- **THEN** all color labels and add/remove/reorder actions appear in English

### Requirement: Waiting for NFC can be cancelled safely
The user SHALL be able to cancel NFC waiting with Back or an explicit action. Cancellation SHALL stop polling and prevent stale completion from changing the current screen or overlapping a new session. A physical write already underway SHALL not be interrupted in a way that risks a partially written tag.

#### Scenario: Cancel while waiting
- **WHEN** Back is pressed before a tag is detected
- **THEN** waiting ends without exiting the app and another NFC operation can begin

#### Scenario: Timeout without a tag
- **WHEN** no tag is detected before timeout
- **THEN** the app shows a localized retryable message without a raw platform exception or misleading format name
