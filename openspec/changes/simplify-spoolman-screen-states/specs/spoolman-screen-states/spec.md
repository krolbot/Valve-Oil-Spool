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
