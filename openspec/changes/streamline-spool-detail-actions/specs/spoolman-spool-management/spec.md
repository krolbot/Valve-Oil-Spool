# Spec Delta

## Purpose

Let users manage an existing Spoolman spool's printer assignment and lifecycle without obscuring its current state or losing data by accident.

## ADDED Requirements

### Requirement: Show a spool's printer assignment without a slot grid
The spool detail SHALL show its current printer slot assignment and offer an explicit slot-selection action instead of showing every slot as an action on the detail page.

#### Scenario: Assigned spool
- **WHEN** a spool is assigned to one or more slots
- **THEN** the detail shows the actual assigned slot names and an action to change or remove an assignment

#### Scenario: Unassigned spool
- **WHEN** the spool is not assigned to a printer slot
- **THEN** the detail says it is unassigned and offers an action to choose a slot

#### Scenario: Printer state unavailable
- **WHEN** the printer assignment cannot be read
- **THEN** the detail says the assignment is unknown, offers a retry, and does not present an unverified assignment as current

### Requirement: Select and change printer slots deliberately
The slot chooser SHALL group Box slots by Box and include the external holder. Selecting a slot SHALL show its current occupant before replacing it and SHALL preserve confirmation and concurrent-change checks.

#### Scenario: Assign to an empty slot
- **WHEN** the user chooses an empty slot and confirms
- **THEN** the selected spool is assigned only after the printer confirms the operation

#### Scenario: Replace an occupant
- **WHEN** the user selects a slot assigned to another spool
- **THEN** confirmation identifies that occupant and the resulting replacement

#### Scenario: Remove an assignment
- **WHEN** the user chooses to clear an existing assignment and confirms
- **THEN** the printer clears that slot and the detail refreshes

#### Scenario: Changed or printing printer
- **WHEN** the slot assignment changes before the write or the printer is printing or paused
- **THEN** the existing conflict guard or printing warning prevents an unacknowledged change

### Requirement: Archive and restore a spool from its detail
The spool detail SHALL offer archive for active spools and restore for archived spools, with a confirmation before archiving and an updated inventory after a confirmed write.

#### Scenario: Archive an unassigned spool
- **WHEN** the user confirms archiving an unassigned spool
- **THEN** Spoolman records it as archived without deleting its inventory or NFC links

#### Scenario: Assigned or unknown slot state
- **WHEN** a spool is assigned to a printer slot or its assignment cannot be checked
- **THEN** archiving is refused without changing the printer or Spoolman; the user can first remove the assignment or retry the check

#### Scenario: Restore an archived spool
- **WHEN** the user chooses to restore and confirms
- **THEN** the spool becomes active again without automatically assigning a printer slot

### Requirement: Delete a spool only after explicit confirmation
The spool detail SHALL provide a separately labeled permanent-delete action. It SHALL not silently delete related filaments or vendors, and SHALL report uncertain or failed writes without claiming deletion.

#### Scenario: Confirmed unassigned deletion
- **WHEN** the user confirms deletion and the printer has no slot pointing to that spool
- **THEN** the spool is removed from Spoolman, its NFC links are no longer associated there, and the inventory refreshes

#### Scenario: Assigned or unknown slot state
- **WHEN** the printer has a slot pointing to the spool or the assignment cannot be checked
- **THEN** deletion is refused with guidance to clear the assignment or retry, leaving Spoolman unchanged

#### Scenario: Cancellation or concurrent change
- **WHEN** the user cancels or the spool changes before deletion is sent
- **THEN** the app does not send the delete request and asks the user to refresh when needed

#### Scenario: Server outcome unknown
- **WHEN** a delete request receives no definitive server response
- **THEN** the app checks whether the spool still exists, and never claims deletion unless absence is confirmed
