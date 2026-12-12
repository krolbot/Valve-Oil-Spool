# printer-connection Specification

## Purpose

Help users connect to the printer's Moonraker inventory and distinguish a setup requirement from an unreachable printer or authentication failure.

## Requirements

### Requirement: Connection setup is actionable
The application SHALL explain where to obtain the printer address, accept an optional API key, and show all connection controls and feedback in the selected language without duplicate empty-state instructions.

#### Scenario: No configured connection
- **WHEN** a user opens Spoolman without a saved address
- **THEN** the form identifies the address as the printer's Moonraker URL, explains that the IP is available in printer network settings, and does not imply an API key must be created

### Requirement: Missing integration is distinct from network failure
The application SHALL distinguish a reachable Moonraker with no Spoolman component from connection, authentication and disconnected-Spoolman failures. A missing component SHALL offer actionable printer-side setup guidance and SHALL NOT present an empty inventory as a successful connection.

#### Scenario: Printer without Spoolman configured
- **WHEN** the printer responds successfully but its Spoolman endpoints do not exist
- **THEN** the screen reports that Spoolman is not configured in Moonraker and directs the user to the printer's Spoolman setup rather than suggesting an empty inventory

#### Scenario: Authentication required
- **WHEN** Moonraker rejects an unauthenticated request
- **THEN** the application reports the authorization failure without leaking the API key

### Requirement: Connection editing preserves working credentials
The application SHALL bind stored API keys to their normalized printer URL and SHALL keep existing credentials when reconnecting unchanged unless the user explicitly edits them. Connection controls SHALL not allow overlapping submissions while a connection is being established.

#### Scenario: Resume or retry
- **WHEN** an existing connection is restored and retried
- **THEN** the same printer-scoped credentials are used and stale request results do not replace newer connection state
