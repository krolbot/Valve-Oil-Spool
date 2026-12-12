## Approach
Use the existing inventory query with an optional validated tag UID. The UI reads UID through ReadUidDialog, queries the currently connected Moonraker's inventory with allow_archived=true, and opens the existing spool detail by ID. Lookup does not assign a printer slot or change the NFC payload. Use GET lookup rather than POST scan: notifying other browsers/readers is not part of this request.

## Lifecycle
Disable duplicate lookup while busy. Cancel/back returns without an HTTP lookup. Reject late results if the page is disposed or the connection is replaced. UID dialogs are not barrier-dismissible because native finish can leave polling futures pending; use their existing explicit cancellation path. Return server/network errors distinctly from no match. Archived matches retain the existing assignment protection.

## Verification
Client tests assert exact Moonraker proxy GET query, archive inclusion and UID validation; widget tests exercise native method-channel UID → real page lookup → detail, no match, errors and cancellation. Publish source through existing main path. Physical tag tests remain excluded by the owner's explicit instruction.
