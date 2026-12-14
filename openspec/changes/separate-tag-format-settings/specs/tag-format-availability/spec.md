# Spec Delta

## MODIFIED Requirements

### Requirement: Legacy QIDI is opt-in
The application SHALL expose a persistent legacy QIDI writing switch directly in Settings → Tags, disabled when no explicit preference exists. Valve Oil SHALL remain available independently. Legacy CFG management SHALL remain available in the legacy tag editor rather than a separate settings screen.

#### Scenario: First launch or upgrade without preference
- **WHEN** settings load without a saved legacy opt-in, even with a formerly selected legacy format
- **THEN** legacy authoring and configuration are hidden and Valve Oil is selected instead

#### Scenario: Explicit opt-in persists
- **WHEN** the user enables legacy QIDI and restarts the application
- **THEN** the switch remains enabled and legacy authoring/configuration are available

#### Scenario: Disable the selected legacy format
- **WHEN** the user disables legacy QIDI while that format is selected
- **THEN** the active write format becomes Valve Oil without deleting legacy selections, imported configuration or saved records

#### Scenario: Configure legacy materials
- **WHEN** legacy QIDI writing is enabled and its tag editor is opened
- **THEN** users can import, replace or reset the QIDI CFG there, with the imported material list retained when the switch is disabled

## ADDED Requirements

### Requirement: Independent optional tag formats
Settings → Tags SHALL show exactly three top-level format switches: OpenSpool, Snapmaker U1 and legacy QIDI. The first two SHALL independently control whether their corresponding formats appear when starting a new tag write; existing tags SHALL remain readable and editable by their detected format.

#### Scenario: New installation
- **WHEN** the application is installed without any tag-format preferences
- **THEN** all three optional formats are disabled and new writing defaults to Valve Oil

#### Scenario: Independent selection
- **WHEN** the user enables only OpenSpool or only Snapmaker U1
- **THEN** only that enabled format appears alongside Valve Oil when starting a new tag write; toggling either switch does not change the other two

#### Scenario: Upgrade from a combined preference
- **WHEN** an earlier installation has a saved combined OpenSpool/Snapmaker preference and no individual preferences
- **THEN** both new switches retain the saved value until changed independently, without changing legacy QIDI or any saved tag data

#### Scenario: Saved setting fails
- **WHEN** saving one format preference fails
- **THEN** its visible switch retains the last persisted value and the other formats remain unchanged
