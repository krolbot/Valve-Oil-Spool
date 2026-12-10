# Valve Oil QIDI catalog

NFC/Spool embeds a source-only catalog for the **Valve Oil QIDI v1** tag
layout. It contains the de-duplicated union of the QIDI firmware stock list
(QIDI, Generic, and its listed third-party brands) and Valve Oil's generated
Anycubic, Bambu, Creality, Elegoo, and Polymaker entries.

The current generated list contains **202** material records. A record has a
printer-supported `QF<letter><two digits>` ID, brand, name, material type, and
nozzle range. The brand comes from the catalog record; it is not encoded as a
legacy QIDI manufacturer byte.

## Tag layout

- Block 4: ASCII ID letter, numeric suffix, `0x10 | color_count`, then one to
  four RGB triples.
- Blocks 5–6: `VO 01`, UTF-8 name length, and the exact material name,
  zero-padded to 32 bytes.
- Names must fit in 28 UTF-8 bytes. The app does not truncate names; a tag that
  cannot carry a valid name is not written.

The saved name overrides a catalog name for the same ID when a tag is read.
Legacy QIDI tags remain a separate write mode. Rewriting a legacy tag clears
blocks 5–6 so an old Valve Oil name cannot survive.

## Source and regeneration

Catalog data is derived from the pinned Valve Oil source commit
`fbe867bd1d13855b8e28330de2d2e8ac8de022b8`, under GPL-3.0-or-later:

- `installer/runtime/fluidd_box_filaments.py` (`QIDI_FILAMENTS`)
- `installer/klipper/extras/filament_catalog.py` (`_FILAMENTS`)

Regenerate the checked-in Dart table from that exact source checkout:

```sh
python3 scripts/generate_valve_oil_catalog.py \
  --valve-oil-root /path/to/valve-oil-performance-base
```

The generator rejects conflicting IDs rather than silently choosing one.
