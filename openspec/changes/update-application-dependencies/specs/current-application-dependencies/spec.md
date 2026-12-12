## ADDED Requirements
### Requirement: Current supported packages
All directly declared application libraries SHALL resolve to current stable releases and transitive packages SHALL be updated within supported upstream constraints.
#### Scenario: Upstream constraint
- **WHEN** a newer transitive release is incompatible with its latest parent or supported SDK
- **THEN** retain the supported version and document the specific constraint without overriding it
### Requirement: Verified upgrade
Dependency updates SHALL preserve application contracts and pass locked installation, static analysis, regression tests and an application build before completion.
#### Scenario: Updated graph
- **WHEN** the updated dependency graph is published
- **THEN** verification evidence identifies the tested source and remaining platform boundaries
