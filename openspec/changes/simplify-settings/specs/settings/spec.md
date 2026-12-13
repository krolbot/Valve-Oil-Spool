## Purpose

Let people change one setting without starting an unrelated device operation.

## ADDED Requirements

### Requirement: Focused settings
Settings SHALL show the selected language, update entry on supported devices, app information, connections and legacy write permission without network requests or inline device forms.

#### Scenario: Legacy writing disabled
- **WHEN** a user turns off legacy writing
- **THEN** the imported CFG and saved records remain available for reuse and Valve Oil is unaffected

### Requirement: Connection changes
The app SHALL check a proposed connection before replacing a saved one and keep API keys scoped to the normalized Moonraker URL.

#### Scenario: Failed or cancelled check
- **WHEN** a check fails or the user leaves before it succeeds
- **THEN** the previous connection is retained

#### Scenario: Returning to a task
- **WHEN** setup succeeds from a tag or inventory task
- **THEN** that task retains its data and sending still requires explicit selection of a toolhead
