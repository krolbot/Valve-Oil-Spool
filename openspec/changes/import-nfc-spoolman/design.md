# Design

## Context

See proposal.md. TagScan already decodes Classic Valve Oil/QIDI and NTAG OpenSpool/U1; SpoolmanClient proxies all requests through Moonraker. The existing UID lookup detects spool links only, whereas `/v1/tag/scan` resolves both spool and filament links and broadcasts to paired browser readers. Spoolman v0.27.1 only decodes/auto-creates from its own supported payloads (OpenPrintTag), not VO Spool's four existing formats.

## Goals / Non-Goals

**Goals:** Keep scanned data in the result route through connection setup; use a stable locally persisted reader ID for browser pairing. Separate passive read from the explicit create command. Preserve confirmed IDs on link failures.

**Non-Goals:** Modifying Spoolman or Moonraker, a server transaction spanning separate proxy requests, NFC writes, slot assignment, or creating inventory from undecodable tags.

## Decisions

- Report each physical read with `POST /v1/tag/scan` and `create:false`. Include UID, format, reader identity and reader name. Payload is optional; the server does not understand the app's formats. Use the response to detect spool and filament ownership. An explicit import route handles creation. Alternative: `create:true` would not import these formats and could unexpectedly mutate inventory on a passive read.
- Build material suggestions from the existing decoded model, not free-text OCR. Query all exact matching vendor/filament records, never use partial-search results as exact matches. Offer a choice for multiple matches. Ask for values still missing after sourced prefilling; optional nominal weight stays empty rather than assuming a full one-kilogram spool. Density follows `unify-single-spool-color`: unambiguous exact Spoolman first, otherwise the official TDS only for exact Elegoo PETG; conflicting densities require manual input. Reuse an existing vendor if the name matches exactly, otherwise create it.
- At confirmation, recheck UID and selected filament. Create vendor, filament, spool, then link physical UID through existing `linkPhysicalTag`. Journal confirmed intermediate IDs by UID and hashed Moonraker address in preferences before allowing the next write, and resume the link without creating another spool after route recreation. No rollback/delete of existing or newly created resources because users may have already observed or modified them.
- A timed-out POST is ambiguous; never replay it automatically. Explain uncertainty and let the user inspect Spoolman and rescan before deliberately trying again. A reader report failure leaves local scan and import available via explicit retry; it is not proof the inventory write failed.

## Risks / Trade-offs

- Concurrent imports from two phones can create a spool between separate UID check and link. A final link conflict prevents replacing the winning link but leaves an unlinked spool; show its ID for manual reconciliation. Eliminating this requires a server-side transaction for arbitrary tag formats, outside this app's scope.
- The tag does not contain density in the four formats and QIDI lacks diameter/weight. Missing values need an explicit source or manual input; exact existing filament selection avoids re-entering them.
- Some servers may not implement `/v1/tag/scan`. Surface a version/capability error and keep decoded local scan usable. No fabricated success or alternate silent creation path.

## Migration Plan

The new reader ID is initialized on first scan. No data migration. Existing saved tags, settings and UID links remain unchanged. Revert the source change to restore prior scan result and lookup paths; new inventory created by a user is never automatically deleted.
