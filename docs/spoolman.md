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

Open a spool and select a Box slot or the external holder. Select an assigned
slot again to clear it. Archived spools cannot be assigned. Changes during a
print or pause require confirmation.

For Valve Oil's RFID association, let the **Box read the tag in the slot first**,
then assign the spool. This is separate from linking the tag in Spoolman.

## Link and find NFC tags

Choose **Link NFC tag**, scan the tag and confirm the spool. This uses the physical
UID without rewriting the tag. A UID already linked to another spool must be
unlinked there first.

**Find by tag** opens the linked spool, including archived spools. It searches
spool links, not filament links. Back or Cancel stops waiting for a tag.

## API

Requests go through Moonraker's `/server/spoolman/proxy` to Spoolman `/v1/*`.

- UID lookup: `GET /v1/spool?tag=<uid>&allow_archived=true`.
- UID link: `POST /v1/spool/{id}/tag`.
- Gross weight: `PUT /v1/spool/{id}/measure`.
- Slot assignment: `VO_SPOOLMAN_SLOT SLOT=0..16 SPOOL=<positive ID or 0>`, followed by a `vo_spoolman` status read.

- [Spoolman API models](https://github.com/Donkie/Spoolman/tree/ff8efd517b76a4b2783f29c89e9b9fbcd8cd167b/spoolman/api/v1)
- [Valve Oil slot association](https://github.com/thelegendtubaguy/Valve-Oil/blob/9ea63df9679431e5aa717a3b032ca28de27a7c21/installer/klipper/extras/spoolman.py)
- [Moonraker integration API](https://moonraker.readthedocs.io/en/latest/external_api/integrations/)
