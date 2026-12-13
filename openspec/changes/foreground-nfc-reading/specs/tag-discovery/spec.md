# Spec Delta

## Purpose

Lets an open VO Spool read a nearby NFC tag immediately and present the same useful result as a manually requested read, without starting an unintended write.

## ADDED Requirements

### Requirement: Foreground tag reading
While the home screen is foregrounded, the app SHALL read a detected NFC tag without requiring the user to start a scan manually.

#### Scenario: Supported tag presented
- **WHEN** a supported tag is brought to the phone while the home screen is foregrounded
- **THEN** the app shows the decoded tag in the existing scan result with its normal actions

#### Scenario: Unknown payload
- **WHEN** a tag is detected but its payload cannot be decoded
- **THEN** the app shows the UID, if available, and offers the existing retry and Spoolman lookup actions

### Requirement: NFC operations remain deliberate
Automatic discovery SHALL NOT initiate a tag write, interrupt an active NFC operation or navigate away from another app screen.

#### Scenario: Writing requires confirmation
- **WHEN** the user presents a tag without starting a write
- **THEN** no data on the tag is changed

#### Scenario: Another NFC operation is active
- **WHEN** a tag is detected during an explicit read or write
- **THEN** the active operation retains ownership of the tag

#### Scenario: Home screen is not current
- **WHEN** the user is viewing settings, a draft or another app screen
- **THEN** the app does not open a new scan result over it
