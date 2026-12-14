# Spec Delta

## Purpose

Defines how VO Spool supplies and validates filament density when a user creates a Spoolman filament from an NFC-import draft.

## ADDED Requirements

### Requirement: Density source precedence
When creating a new filament, VO Spool SHALL offer a positive finite density from a unique exact matching saved filament first, followed by a known-material preset if no exact density exists. The proposed density SHALL remain editable and its source SHALL be distinguishable from a verified product value.

#### Scenario: Unique matching filament
- **WHEN** exactly one positive density is found among filaments matching the draft's material, vendor, name, color, diameter, and weight
- **THEN** the new-filament form prefills that density and allows editing it

#### Scenario: Conflicting exact matches
- **WHEN** exact matching filaments have multiple distinct positive densities
- **THEN** the form leaves density empty and asks the user to decide rather than choosing a preset

#### Scenario: Common material without a matching filament
- **WHEN** the new filament's material exactly names a built-in common material such as PETG and no exact saved density exists
- **THEN** the form prefills the material's typical density (PETG: 1.27 g/cm³) as an editable approximation

#### Scenario: Unknown or modified material
- **WHEN** the new filament's material does not exactly match a supported common-material name
- **THEN** the form does not guess a density

### Requirement: Preserve entered and existing densities
The app SHALL NOT overwrite a density manually entered during creation, change an existing filament's density during spool creation, or change previously saved Spoolman data because a material preset exists.

#### Scenario: User overrides suggested value
- **WHEN** the user types a density and edits another filament property
- **THEN** the manually entered density remains unchanged

#### Scenario: Reuse an existing filament
- **WHEN** the user selects an existing Spoolman filament to create a spool
- **THEN** the app reuses its saved density without applying a preset or writing a changed filament

### Requirement: Reject invalid density before creation
A new filament SHALL require a positive finite density after prefill or user entry; a preset SHALL NOT bypass validation.

#### Scenario: No density available
- **WHEN** no density can be sourced and the user leaves the field empty
- **THEN** creation is blocked with an error attached to the density field and no partial Spoolman record is created
