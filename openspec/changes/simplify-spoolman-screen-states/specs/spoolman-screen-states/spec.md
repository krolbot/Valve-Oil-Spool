## ADDED Requirements
### Requirement: Present inventory separately from setup
The screen SHALL hide connection fields after configuration and expose explicit connection editing without discarding the active connection on cancellation.
#### Scenario: Connected inventory
- **WHEN** inventory loads
- **THEN** inventory and tag lookup are primary, while setup instructions and raw printer diagnostic indices are absent
### Requirement: Show truthful independent states
The screen SHALL distinguish initial loading, no active inventory, no search matches, inventory failure and printer-status failure.
#### Scenario: Empty inventory
- **WHEN** an unfiltered request succeeds with no spools
- **THEN** show an empty-inventory message, not a failed-search message or redundant zero counter
#### Scenario: Refresh failure
- **WHEN** a refresh fails after a successful load
- **THEN** stale results are not presented as current and a retry is offered
#### Scenario: Printer-only failure
- **WHEN** inventory succeeds but printer status fails
- **THEN** inventory stays usable and printer status is explicitly unavailable

### Requirement: Show the physical NFC link in spool details
The spool detail SHALL show its linked UIDs beside the NFC action and SHALL not offer to link a UID already owned by a spool or filament. Linking a different free tag to the same spool SHALL remain available.
#### Scenario: Linked spool
- **WHEN** a spool has one or more physical NFC tags
- **THEN** their UIDs are visible near the link action, which indicates that it adds another tag
#### Scenario: Previously linked UID is scanned
- **WHEN** the user scans a UID already linked to this or another record
- **THEN** the app shows its existing owner without a redundant confirmation or link request
#### Scenario: Unlinked UID is scanned
- **WHEN** the user scans an unlinked UID for an existing spool
- **THEN** the app confirms and saves the link using the existing path
