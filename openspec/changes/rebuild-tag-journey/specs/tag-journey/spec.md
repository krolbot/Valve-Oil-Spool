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
The app SHALL show compatible hardware and payload before an explicit write from the editor or a saved record.

#### Scenario: Write an edited scan
- **WHEN** the user edits a decoded scan and confirms writing
- **THEN** the app requests the same tag UID again, refuses a different UID before any write, writes the edited payload and checks the result

#### Scenario: Review from inventory
- **WHEN** the user prepares a tag from a spool and dismisses write confirmation
- **THEN** the prepared values remain editable and no NFC session starts
