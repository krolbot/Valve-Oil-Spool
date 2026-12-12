# Spoolman integration

Open **Spoolman** in VO Spool and enter the printer's **Moonraker URL**, including a reverse-proxy path prefix if needed. Moonraker must already have its Spoolman integration configured. The optional Moonraker API key is stored using the platform's secure storage, associated with that exact URL. Editing an address preserves typed input. On connection, an unchanged saved key is reused only for the same normalized printer URL; switching printers requires an explicitly entered key; keys are not stored in ordinary preferences, URLs, records or tag files. Android automatic backup is disabled so encrypted credentials cannot be restored without their device key.

All inventory requests use the same printer's proxy:

```text
VO Spool -> Moonraker /server/spoolman/proxy -> configured Spoolman /v1/*
```

This deliberately avoids selecting a spool from a different inventory than the printer uses. The app does not configure Spoolman, restart services, or connect to a second independent inventory. Use HTTPS for connections outside a trusted local network.

## Connection guidance

Find the printer IP in its network settings and use `http://<printer-ip>:7125` for a direct Moonraker connection. A trusted local client normally needs no API key. If the printer responds but Moonraker has no Spoolman component, the app reports the missing setup instead of displaying inventory controls. Configure Spoolman on the printer before retrying; entering a Spoolman server URL in the Moonraker field is not a substitute.

## Choose a spool and prepare a tag

1. Search by filament name, refresh or page through the inventory. Archived spools can be included explicitly.
2. Open a spool and choose **Prepare tag**.
3. For **Valve Oil**, explicitly choose the compatible printer material profile. The app copies all supported colors and the filament name into the write form. The QF profile ID is never guessed from a Spoolman ID. Review the name and colors, then use the existing NFC write/save controls.
4. **OpenSpool** and **Snapmaker U1** use the existing format-specific write forms. U1 receives material, brand, subtype/name, colors, alpha, nominal filament weight, diameter and available nozzle/bed temperature settings. Remaining weight is not substituted for nominal weight. Diameter is converted by the existing U1 encoder.

Valve Oil stores only its QF profile ID, **one to four ordered RGB colors**, and a name of **1–28 UTF-8 bytes**. Names can be edited; oversized names block writing rather than being silently truncated. Colors can be added, edited, removed and reordered. Existing single-color preferences migrate to the ordered list. Saved records show all their colors.

More than four colors, unsupported transparency, missing color/material information and incompatible OpenSpool profiles produce an explicit error. Weights, temperatures, spool IDs, comments and custom data are not stuffed into unused Valve Oil tag bytes.

## Inventory fields

The detail view includes complete spool, filament, vendor and tag objects, including read-only identifiers, registration timestamps and calculated lengths. The editors expose all writable standard fields of the pinned Spoolman `SpoolParameters`, `FilamentParameters` and `VendorParameters` contracts.

Custom-field editors load the server's definitions separately for each entity. They support text, integer, float, integer/float ranges, datetime, boolean, single choice and multiple choice, including units, unset values, `false` and zero. Values are encoded as the JSON strings required by Spoolman. Unknown or untouched custom values are left on the server; only changed keys are patched. Clearing a custom value sends an explicit `null`.

Shared filament/vendor edits require confirmation because other spools can use those records. A fresh comparison rejects a changed field that was concurrently modified on the server. Patches contain only the fields edited by the user, and the exact target is read back after writing. Correcting a weighed spool uses the official `PUT /v1/spool/{id}/measure` operation with gross weight, including the empty spool. Do not retry a write with an unknown outcome without refreshing.

## Assign a spool to the printer

The detail screen shows Box slots and the external spool. Selecting a slot opens a confirmation with its current and proposed spool. Selecting a slot already assigned to this spool clears that assignment after confirmation.

The app checks that the spool exists and is not archived, reads fresh printer status, and sends only:

```text
VO_SPOOLMAN_SLOT SLOT=0..16 SPOOL=<positive ID or 0>
```

It then reads `vo_spoolman` again and checks the exact slot. A newly started print, an offline Spoolman connection or a changed assignment stops an unconfirmed operation. Changes while printing or paused require an explicit warning/confirmation. No arbitrary G-code, movement, heating, extrusion, restart or direct `SAVE_VARIABLE` command is sent.

To let Valve Oil remember the spool by its NFC identity, let the **Box read the tag in that slot first**, then assign the spool. Valve Oil maintains that association on the printer. Phone-side UID linking is a different operation.

The status card distinguishes **Spoolman connectivity**, **saved slot assignments**, **loaded slot**, **Moonraker's active accounting spool**, and **pending consumption reports**. Assignment is not proof of actual filament consumption. Use Refresh to obtain current state.

## Find a spool by its NFC tag

After connecting, choose **Find by tag** and hold a linked tag against the phone. VO Spool reads only its hardware UID and queries `GET /v1/spool?tag=<uid>&allow_archived=true` through the same Moonraker proxy. A match opens the existing spool detail, independently of the current text filter or page. Archived spools can be found but remain protected from new printer assignments.

An unknown UID, or a UID linked only to a filament, reports that no spool is linked. Cancel or Back stops waiting without a lookup. Finding a spool does not rewrite the tag, change its links, assign a printer slot or broadcast a scan to other browsers.

## Link a physical NFC UID in Spoolman

Choose **Link NFC tag**, hold the physical tag against the phone, and confirm the displayed UID and spool. This reads only the NFC UID, closes the NFC session and calls `POST /v1/spool/{id}/tag`; it does not rewrite tag contents or use a fabricated UID from a `.bin` file. NFC operations share the existing exclusive lock and support cancellation. A 409 conflict is shown without taking the tag away from another spool. Older servers without this endpoint report an unsupported/missing operation. The exact spool is read back to verify the link.

This link does **not** substitute for Valve Oil's Box/slot association.

## Contract and verification

- [Spoolman models and API, pinned source](https://github.com/Donkie/Spoolman/tree/ff8efd517b76a4b2783f29c89e9b9fbcd8cd167b/spoolman/api/v1)
- [Valve Oil printer association, pinned source](https://github.com/thelegendtubaguy/Valve-Oil/blob/9ea63df9679431e5aa717a3b032ca28de27a7c21/installer/klipper/extras/spoolman.py)
- [Moonraker integration API](https://moonraker.readthedocs.io/en/latest/external_api/integrations/)

`test/fixtures/spoolman-fields.json` records the pinned upstream field inventory. Tests compare it with the editor fields and labels, exercise proxy and mutation contracts with synthetic HTTP responses, and render the actual Flutter widgets in Russian and English at narrow widths and enlarged text sizes. These checks do not claim a physical NFC write, printer assignment or real consumption report was performed.
