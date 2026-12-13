# Spec Delta

## Purpose

Lets an NFC-enabled phone report scans to Spoolman and create a tagged spool from readable NFC contents without manually re-entering properties already present on the tag.

## ADDED Requirements

### Requirement: Report physical scans
VO Spool SHALL report a physical NFC read to the configured Spoolman reader endpoint with a stable reader identity. A scan alone MUST NOT create or modify any inventory record.

#### Scenario: Phone is configured as a reader
- **WHEN** a tag is read while Moonraker/Spoolman is configured
- **THEN** the scan is reported with the UID, tag format and stable reader identity, and the user can see the decoded result independently of network success

#### Scenario: Start from Spoolman
- **WHEN** the user chooses to add a spool by NFC in the Spoolman screen
- **THEN** the app reads the tag contents and enters the same review-and-import flow as a home-screen read

#### Scenario: Read without server connection
- **WHEN** a tag is read without a configured connection
- **THEN** the local decoded result remains usable and a connection setup action is available without losing the scan

### Requirement: Identify existing tag before import
An import SHALL not create an inventory record when the physical UID is already linked to a spool or filament. An unreadable payload SHALL NOT be treated as sufficient data for new spool creation.

#### Scenario: Existing spool
- **WHEN** a scanned UID belongs to a spool, including an archived spool
- **THEN** the app shows that spool and does not offer a duplicate creation

#### Scenario: Existing filament link
- **WHEN** a scanned UID identifies a filament
- **THEN** the app leaves that link intact and does not bind it to a new spool

#### Scenario: Unknown payload
- **WHEN** the payload cannot be decoded into supported material properties
- **THEN** the app offers lookup but not import

### Requirement: Review creation from supported payload
For a decoded and unlinked Valve Oil, QIDI, OpenSpool or U1 tag, the app SHALL present the material properties known from the tag and request only missing Spoolman-required values before an explicit create action.

#### Scenario: Required values absent
- **WHEN** a suitable filament is not in Spoolman and the tag lacks density or diameter
- **THEN** the app requires values still missing after sourced prefilling, does not invent them, and preserves the scanned properties on correction or connection setup

#### Scenario: Explicit density source
- **WHEN** density can be sourced from an unambiguous exact matching Spoolman filament or a verified product specification
- **THEN** the app offers an editable value; exact Spoolman density takes priority, conflicting positive finite server densities require manual input, and only exact Elegoo + PETG with an empty, PETG or Elegoo PETG name gets 1.27 g/cm³ from the official TDS linked in `unify-single-spool-color`; other products get no guessed default

#### Scenario: Existing material in inventory
- **WHEN** exact matching filaments exist
- **THEN** the user can choose the right filament rather than creating a duplicate filament; ambiguous matches are not silently selected

#### Scenario: Confirmed new spool
- **WHEN** a user reviews the decoded properties, selects or creates a filament and explicitly confirms creation
- **THEN** the app creates a spool and associates its physical UID, without writing the NFC tag or assigning any printer slot

### Requirement: Avoid duplicate and partial writes
The app SHALL recheck the UID before committing a new spool and SHALL distinguish a confirmed success from a partial or uncertain server write. It MUST NOT repeat non-idempotent creates automatically after an uncertain response.

#### Scenario: UID linked meanwhile
- **WHEN** another reader links the UID before creation
- **THEN** import stops and shows the existing target rather than silently creating a duplicate

#### Scenario: Spool created but tag link fails
- **WHEN** the spool create succeeds but linking the UID fails
- **THEN** the app shows the new spool ID and a link-retry action without creating another spool

#### Scenario: Unknown create outcome
- **WHEN** the response to a create operation is lost
- **THEN** the app does not automatically retry creation and explains how to inspect Spoolman before another attempt
