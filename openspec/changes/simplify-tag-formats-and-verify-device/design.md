# Design

## Context

See proposal.md. AppState already persists the QIDI format, UI preference and imported lists. QidiPage handles both payloads; records can write independently. The current Android release was installed on the authorized MI 9 through ADB. Read-only /server/info on the user's printer succeeded and does not list a Spoolman component. No printer configuration changes are authorized by this app task.

## Goals / Non-Goals

**Goals:** centralize the opt-in in existing AppState, remove unnecessary default controls, preserve data, and verify actual Android behavior plus reported printer setup errors.

**Non-Goals:** removing codecs, new transports/dependencies, automatic printer discovery, printer configuration/firmware changes, or physical print/consumption/NFC-write experiments.

## Decisions

- Use one shared_preferences boolean, false when absent. Normalize a persisted legacy write selection when disabled. Guard the format setter and saved-record write action, not merely the segmented control. Keep record import/read/export for recovery rather than hiding or deleting historical data.
- Reuse the current Valve Oil widgets and theme. Hide only legacy CFG/list controls, name normal tag selection Valve Oil, and make unsupported saved-record actions explain their prerequisite.
- Keep Moonraker proxy transport. Confirm endpoint support with Moonraker's existing server information when a missing endpoint needs classification; do not treat every HTTP 404 as no inventory. Keep HTTP/authentication errors distinct and show primary feedback before inventory controls.
- Have the named designer profile inspect actual five-tab screenshots and relevant source read-only; parent applies concrete recommendations. Final screenshots from the changed signed APK are reviewed again.
- Test upgrade/restart preferences and all safe app paths on the device. Fixture-backed tests cover mutation guards and successful Spoolman states because the live printer has no configured Spoolman. Do not configure production merely to make a positive test pass.

## Risks / Trade-offs

- Hiding legacy UI can strand old records → preserve read/import/export and give an explicit enablement hint on blocked writes.
- A stale async request can overwrite UI → retain existing revision checks and serialize connection submission.
- Runtime setup differs from fixture coverage → identify actual live prerequisite separately and test contract errors with fixtures.
- A designer report can describe unobserved screens → require actual screenshot inspection and file-specific findings.

## Migration Plan

Upgrade in place with unchanged package/signature and a monotonically increasing Android version code. No record migrations. Publish through the existing GitHub APK workflow and verify artifact metadata and signer. Rollback uses the prior source/release; do not clear application data.
