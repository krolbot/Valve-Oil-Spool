# Tag actions

## Context

The previous format and tab outlive the task. Hidden pages also start printer requests at launch.

## Goals / Non-Goals

Local work needs neither a printer nor a format preference. Keep existing codecs, files, legacy permissions and connection settings.

## Decisions

Use Flutter routes for editors, inventory, results and settings. Select the reader from the open transport and the profile from the payload. Pass the decoded payload to the existing editor directly from the scan result. Show the material, color, profile or format-specific fields, target block and overwrite warning on the write screen itself. Invoke the existing NFC write operation directly from its button, with no intermediate review sheet. Preserve the scanned UID through the write and reject a different tag before mutation; unrelated writes from saved records remain unrestricted. Pass the scanned UID to Spoolman only on request. Keep validation, read-back verification and local-record handling in their existing write paths.

## Risks / Trade-offs

A UID can identify a spool even if the payload is unreadable. Keep lookup independent of decoding. Reject late scans after cancellation.
