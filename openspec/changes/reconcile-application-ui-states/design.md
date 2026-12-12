## Method
Inventory routes, dialogs and shared state producers first. Separate device availability from operation progress, server availability from printer state, selected draft from read results and durable records, and successful local preparation from a physical write. Fix each demonstrated problem at its owner and callers. Preserve guards for writing, credentials and printer assignments.

## Verification
Use a screen/state matrix with code evidence, real Flutter interaction checks and rendered screenshots in RU/EN, narrow width and enlarged text. Trace return/cancel and persistence. Physical NFC remains excluded by the owner; do not touch the phone while conflicting automation owns it. A physical-device gap is recorded separately, never replaced with a mock claim. Existing focused tests and full suite verify regressions after fixes. Existing companion Spoolman change remains its bounded implementation/spec owner.
