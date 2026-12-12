## ADDED Requirements
### Requirement: Coherent application states
Every reachable production screen SHALL distinguish the user task's applicable loading, ready, empty, unavailable, error and successful states without contradictory notices or stale success presentation.
#### Scenario: Secondary failure
- **WHEN** a secondary status or metadata request fails
- **THEN** the primary capability remains usable when its own prerequisites still hold
#### Scenario: Cancellation and return
- **WHEN** the user cancels or returns from an unfinished operation
- **THEN** pending results cannot replace the current task and permitted draft data remains available
#### Scenario: Operation completion
- **WHEN** a local preparation or save succeeds
- **THEN** the UI does not imply a physical NFC write or printer action completed
### Requirement: Complete screen audit
The change SHALL inventory every reachable route and material overlay and record the exercised transition, fix or explicit hardware boundary for each.
#### Scenario: Audit closure
- **WHEN** application-wide correction is reported complete
- **THEN** all audited domains are reconciled and every accepted finding is fixed and verified
