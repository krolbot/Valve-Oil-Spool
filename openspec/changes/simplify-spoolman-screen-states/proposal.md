## Why
The connected screen mixes setup, printer diagnostics and inventory. Empty inventory looks like a failed search and stale inventory can look current after a refresh error.
## What Changes
Separate setup from inventory, keep connection editing explicit, prioritize tag lookup and inventory, collapse printer details, and distinguish loading, empty, filtered-empty and failed refresh states. Preserve existing actions and credential isolation.
## Capabilities
### New Capabilities
- `spoolman-screen-states`: Task-oriented inventory presentation and truthful states.
### Modified Capabilities
None.
## Impact
Spoolman page, RU/EN strings and existing widget tests. No API, printer or tag mutations added.
