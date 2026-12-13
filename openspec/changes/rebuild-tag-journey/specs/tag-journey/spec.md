## ADDED Requirements

### Requirement: Direct entry
The app SHALL offer scanning, writing, local records and Spoolman from launch without restoring a previous tab.

#### Scenario: NFC unavailable
- **WHEN** the phone cannot scan
- **THEN** the user can still prepare and save tags, browse records and open inventory or settings

### Requirement: One scan
The app SHALL read supported tags in one session without a format prompt and allow an explicit Spoolman lookup using the detected UID.

#### Scenario: Supported payload
- **WHEN** the scan succeeds
- **THEN** the result identifies the format and offers local saving and editing with the decoded values prefilled

#### Scenario: Unrecognized payload
- **WHEN** decoding fails after acquiring a UID
- **THEN** the user can retry or look up the spool without scanning again

#### Scenario: Cancellation
- **WHEN** the user cancels while waiting
- **THEN** no result opens and no data changes

### Requirement: Deliberate writes
The app SHALL show compatible hardware, business fields (editable in the editor), the target block where applicable and an overwrite warning on the write screen itself. A single explicit write action SHALL start the existing validated NFC write without a separate review or confirmation screen.

#### Scenario: Write an edited scan
- **WHEN** the user edits a decoded scan and presses Write on that editor
- **THEN** the app requests the same tag UID again, refuses a different UID before any write, writes the edited payload and checks the result

#### Scenario: Prepare from inventory
- **WHEN** the user prepares a tag from a spool and has not pressed Write
- **THEN** the material, color and format-specific values remain editable and no NFC session starts

#### Scenario: Write a saved record
- **WHEN** the user presses Write on a saved record with its data and overwrite warning visible
- **THEN** the app starts writing directly and retains the format-specific validation and result handling
