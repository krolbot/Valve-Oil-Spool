# Spoolman

## Connect

Configure Spoolman in Moonraker, then enter the printer's **Moonraker URL** in
VO Spool, for example `http://<printer-ip>:7125`. Include the path prefix if using
a reverse proxy. Use HTTPS outside a trusted local network.

Enter a Moonraker API key if required. The key is stored in platform secure
storage for that URL; enter the new printer's key when changing addresses.

## Prepare a tag

1. Find a spool and open **Prepare tag**.
2. Select Valve Oil, OpenSpool or Snapmaker U1.
3. For Valve Oil, choose a compatible material profile from the catalog.
4. Review the fields and write or save the tag.

Valve Oil supports one to four RGB colors and a name of 1–28 UTF-8 bytes.
Transparent colors require the U1 format. U1 also receives nominal filament
weight, diameter and available nozzle/bed temperatures.

## Edit inventory

Spools, filaments and vendors have separate editors. Custom fields support
text, numbers, ranges, dates, booleans and choices, with units from the server.
Changes to a shared filament or vendor affect every spool using that record.

For **Weigh spool**, enter the gross weight, including the empty spool.
If a save fails or another client changes the same field, refresh before retrying.

## Assign printer slots

Open a spool to see its current assignment. Use **Assign to a slot** or
**Choose another slot** to open the chooser. Only boxes confirmed online by
Moonraker are offered, with positions A–D (for example 1A–1D), plus the
external holder (slot 16). The chooser shows Spoolman assignments and physical
insertion separately: an unassigned position may still contain a spool.
Assigned positions show the spool ID; assignments in offline boxes remain
visible and can be cleared, but those boxes cannot receive new assignments.
Confirm before assigning or replacing a spool. Use **Clear assignment** beside
each assigned position to remove it. Archived spools cannot be assigned.
Changes during a print or pause require an explicit warning and confirmation.
If the printer's slot status or box topology is unavailable, refresh it before
changing an assignment or removing a spool.

For Valve Oil's RFID association, let the **Box read the tag in the slot first**,
then assign the spool. This is separate from linking the tag in Spoolman.

## Archive or delete a spool

In spool details, choose **Archive** to hide an unassigned spool from the
active list without removing its Spoolman inventory or NFC links. Choose
**Restore from archive** to show it again; restoring does not assign a slot.
The **Include archived** filter shows archived spools in the inventory.

**Delete spool** permanently removes only the spool record from Spoolman and
unlinks its NFC tags there. It does not erase the physical tag or delete its
filament or vendor. Both archive and delete require confirmation and a verified
printer state with no slot pointing to the spool. Clear any assignments
explicitly first; the app never unloads a physical spool for you. If the
server's deletion outcome cannot be verified, inspect Spoolman before retrying.

## Link and find NFC tags

Choose **Link NFC tag**, scan the tag and confirm the spool. This uses the physical
UID without rewriting the tag. A UID already linked to another spool must be
unlinked there first.

**Find by tag** opens the linked spool, including archived spools. It searches
spool links, not filament links. Back or Cancel stops waiting for a tag.

## Use the phone as a reader and import a spool

With Spoolman connected, read a physical tag from the home screen (or tap
**Read tag**). VO Spool sends its UID, format, stable reader ID and the name
**VO Spool** to `POST /v1/tag/scan` with `create: false`. The reader ID shown
on the scan result is the one to select in a paired Spoolman browser. A
passive scan never creates inventory or writes the tag. A failed network
report does not discard the decoded result.

For an unlinked Valve Oil, QIDI, OpenSpool or U1 tag, choose **Add spool to
Spoolman** from the scan result. Alternatively, start with **Add spool via NFC**
on the Spoolman screen to read the full tag first. Check the decoded
material, vendor and colors. Select an exact existing filament if appropriate;
otherwise enter Spoolman's required density and any missing diameter.
Nominal weight is optional when absent from the tag. Confirm to create the
vendor/filament if needed, the spool, and the physical UID link. A UID already linked to a spool or filament is
not reassigned. If linking fails after creation, keep the shown spool ID
and retry the link instead of creating another spool. If a create response
is lost, inspect Spoolman before clearing the pending operation and trying
again. The app does not change any printer slot or NFC data during import.

## API

Requests go through Moonraker's `/server/spoolman/proxy` to Spoolman `/v1/*`.

- UID lookup: `GET /v1/spool?tag=<uid>&allow_archived=true`.
- Reader report: `POST /v1/tag/scan` (`create: false`).
- Import: `POST /v1/vendor`, `POST /v1/filament`, `POST /v1/spool` as needed, then UID link.
- UID link: `POST /v1/spool/{id}/tag`.
- Gross weight: `PUT /v1/spool/{id}/measure`.
- Archive/restore: `PATCH /v1/spool/{id}` with `archived`.
- Permanent deletion: `DELETE /v1/spool/{id}`, then `GET /v1/spool/{id}` to confirm absence.
- Slot assignment: `VO_SPOOLMAN_SLOT SLOT=0..16 SPOOL=<positive ID or 0>`, followed by a `vo_spoolman` status read.

- [Spoolman API models](https://github.com/Donkie/Spoolman/tree/ff8efd517b76a4b2783f29c89e9b9fbcd8cd167b/spoolman/api/v1)
- [Valve Oil slot association](https://github.com/thelegendtubaguy/Valve-Oil/blob/9ea63df9679431e5aa717a3b032ca28de27a7c21/installer/klipper/extras/spoolman.py)
- [Moonraker integration API](https://moonraker.readthedocs.io/en/latest/external_api/integrations/)
