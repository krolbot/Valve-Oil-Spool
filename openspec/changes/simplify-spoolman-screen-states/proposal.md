## Why
The connected screen mixes setup, printer diagnostics and inventory. Empty inventory looks like a failed search and stale inventory can look current after a refresh error. A linked spool still offers the same unlabeled NFC-link action, which can ask to link its existing UID again.
## What Changes
Separate setup from inventory, keep connection editing explicit, prioritize tag lookup and inventory, collapse printer details, and distinguish loading, empty, filtered-empty and failed refresh states. Show linked UIDs next to the NFC action, identify that a linked spool can add another tag, and reject an already-owned UID before confirmation. Preserve existing actions and credential isolation.
## Capabilities
### New Capabilities
- `spoolman-screen-states`: Task-oriented inventory presentation and truthful states.
### Modified Capabilities
None.
## Impact
Spoolman page and RU/EN strings. Use the existing UID owner lookup; no new API, printer or tag mutation.
