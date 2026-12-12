# tag-format-availability Specification

## Purpose

Let users work with Valve Oil by default while explicitly enabling old QIDI formats when they need them, without losing previously saved tags.

## Requirements

### Requirement: Legacy QIDI is opt-in
The application SHALL expose a persistent Settings switch for legacy QIDI, disabled when no explicit preference exists. Valve Oil SHALL remain available independently of this switch.

#### Scenario: First launch or upgrade without preference
- **WHEN** settings load without a saved legacy opt-in, even with a formerly selected legacy format
- **THEN** legacy authoring and configuration are hidden and Valve Oil is selected instead

#### Scenario: Explicit opt-in persists
- **WHEN** the user enables legacy QIDI and restarts the application
- **THEN** the switch remains enabled and legacy authoring/configuration are available

#### Scenario: Disable the selected legacy format
- **WHEN** the user disables legacy QIDI while that format is selected
- **THEN** the active write format becomes Valve Oil without deleting legacy selections, imported configuration or saved records

### Requirement: Existing legacy data remains recoverable
The application SHALL retain and display existing/imported legacy records and permit their export. Reading a legacy tag SHALL identify its format; writing a legacy payload SHALL require the switch to be enabled, including from saved records.

#### Scenario: Saved legacy record while disabled
- **WHEN** the user opens a legacy record with legacy support disabled
- **THEN** the data and export remain available, writing is disabled, and the screen directs the user to the Settings switch

#### Scenario: Legacy payload detected by NFC
- **WHEN** a legacy tag is read while the switch is disabled
- **THEN** its data can be viewed or saved without silently enabling legacy writing

### Requirement: Formats have consistent names
The application SHALL name the normal QIDI-family format Valve Oil and reserve the legacy QIDI name for the old format. User-facing instructions and actions SHALL be localized and usable at narrow widths and enlarged text.

#### Scenario: Default authoring screen
- **WHEN** legacy support is disabled
- **THEN** the normal format is named Valve Oil and no redundant Valve Oil versus legacy selector is shown
