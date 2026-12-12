## Why
The owner reports confusing UI state throughout VO Spool, beyond the Spoolman screenshot. Existing test counts do not prove coherent user-visible transitions.
## What Changes
Audit every reachable screen and consequential overlay, map its state owner, and fix reproduced inconsistencies in loading, absence, errors, cancellation, navigation, persistence and recovery. Integrate the companion Spoolman screen-state correction. Preserve supported tag formats, stored records, credentials, signing and printer safeguards.
## Capabilities
### New Capabilities
- `application-ui-state-coherence`: Consistent actionable state across the application.
### Modified Capabilities
None.
## Impact
Navigation, NFC/read/write forms, records, settings, Spoolman and shared presentation owners as findings require. No new product features or external dependency repairs.
