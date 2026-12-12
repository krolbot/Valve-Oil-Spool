## ADDED Requirements

### Requirement: Find a spool by an NFC tag
The connected Spoolman page SHALL offer an NFC lookup action when NFC is available. It SHALL read only the UID, query the connected Moonraker's Spoolman inventory using the tag filter, include archived spools, and open the existing detail view for exactly one match. It SHALL NOT change tag contents, inventory links or slot assignments.

#### Scenario: Known UID
- **WHEN** a user scans a UID linked to a spool
- **THEN** the linked spool detail opens, even if the spool is archived or outside the current text filter/page

#### Scenario: No spool match
- **WHEN** the UID has no spool link, including a UID linked only to a filament
- **THEN** a localized no-linked-spool message appears without creating any records

#### Scenario: Server failure
- **WHEN** the lookup fails due to authentication or transport failure
- **THEN** the existing localized connection error appears instead of a not-found message

#### Scenario: Cancelled or stale request
- **WHEN** the user cancels NFC waiting, leaves the page or replaces the connection
- **THEN** no cancelled or stale lookup opens a spool detail and another lookup remains possible after cleanup
