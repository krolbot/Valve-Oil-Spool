## Why
The owner requested all VO Spool libraries updated to current stable releases.
## What Changes
Refresh direct and transitive application packages through Pub, migrate callers only if required, and reconcile SDK pins if needed. Keep dependency constraints valid without forced overrides; record upstream holdbacks.
## Capabilities
### New Capabilities
- `current-application-dependencies`: Verified current stable dependency graph.
### Modified Capabilities
None.
## Impact
Pub manifests/lockfile, version-coupled SDK/CI configuration and affected callers. No application version bump, credential or signing change.
