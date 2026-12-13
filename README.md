# VO Spool

Read and write filament tags with your phone's NFC: Valve Oil, OpenSpool and Snapmaker U1. Manage Spoolman inventory through Moonraker.

[Download APK](https://github.com/krolbot/Valve-Oil-Spool/releases/latest) · [Русский](README_ru.md)

<p align="center">
  <img src="fastlane/metadata/android/en-US/images/icon.png" alt="VO Spool" width="220">
</p>

## Features

- **Valve Oil:** material catalog, search by name and manufacturer, up to four colors per tag.
- **OpenSpool and Snapmaker U1:** NTAG215/216 read/write and Wi-Fi sending to U1.
- **Spoolman:** report phone NFC scans to paired readers, import tagged spools, find and edit inventory, and assign printer slots.
- **Saved tags:** rewrite, rename, import and export `.bin` files.
- **Legacy QIDI:** optional mode with CFG import, enabled in Settings.
- Russian and English interface; app updates from GitHub Releases.

## Compatibility

- Android phone with NFC. Valve Oil and legacy QIDI require **MIFARE Classic 1K** support, which varies by phone.
- The Valve Oil catalog requires Valve Oil printer firmware.
- OpenSpool and Snapmaker U1 use **NTAG215** or **NTAG216**. NTAG213 and official RSA-signed Snapmaker tags are not supported.
- Wi-Fi sending to Snapmaker U1 requires the phone and printer on the same network. The connection uses unauthenticated HTTP on port `7125` by default.

## Tags

With the home screen open, hold a tag against the phone to read it without tapping a button. **Read tag** also starts a timed scan. VO Spool detects the format; edit the decoded values and tap the same tag again to write, save the result, or find or add a spool in Spoolman without scanning again.

**Write tag** — choose the format, material and color, review the fields on the same screen, then tap **Write to tag**. Hold the tag in place until verification finishes.

**Save on phone** works without NFC. Open **Saved tags** to write another tag or import and export `.bin` files.

For Wi-Fi sending, set the address and port in **Settings → Snapmaker U1**. Send from the U1 form or a saved U1 record.

## Spoolman

Enter the printer's Moonraker address in **Spoolman**, for example `http://<printer-ip>:7125`. Moonraker must have its Spoolman integration configured.

When connected, each physical scan is reported to Spoolman with a stable reader ID shown on the result screen. To add an unlinked spool, select **Add spool to Spoolman**, review the tag's fields, select an existing filament or supply the required density and diameter for a new one, then confirm. The NFC tag itself is not rewritten.

[Connection, NFC lookup and spool assignment](docs/spoolman.md).

## Formats

- **Valve Oil:** MIFARE Classic 1K, blocks 4–6. A `QF` material ID, one to four RGB colors and a name up to 28 UTF-8 bytes. [Catalog and tag layout](docs/valve_oil_catalog.md).
- **Legacy QIDI:** block 4, `[material_id, color_id, manufacturer_id, 0, …]`. Writing clears blocks 5–6. [Enabling legacy mode and CFG](docs/legacy-qidi.md).
- **OpenSpool:** NDEF with MIME `application/json`, `protocol: "openspool"`, `version: "1.0"`. The U1 profile adds subtype, alpha, temperatures, weight, diameter and extra colors.
- **`.bin` dumps:** MIFARE Classic — 1024 bytes, NTAG215 — 540 bytes, NTAG216 — 924 bytes.

Records and settings are stored on the phone. Network connections serve Spoolman, Snapmaker U1 and app updates.

## Build

Flutter `3.50.3`, Java 17, Android SDK.

```sh
flutter pub get
flutter build apk --release
```

Release builds require signing credentials in `android/key.properties`. [APK builds and releases](docs/releases.md).

## Credits

- [NFC-Spool](https://github.com/kompumaster/NFC-Spool) — original application.
- [Valve Oil](https://github.com/thelegendtubaguy/Valve-Oil) — material catalog and tag format.
- [BoxRFID-Touch](https://github.com/TinkerBarn/BoxRFID-Touch) — QIDI and OpenSpool formats.
- [OpenSpool](https://github.com/spuder/openspool) and [U1-RFID](https://github.com/DnG-Crafts/U1-RFID) — tag specifications.
- [MIFARE Classic Tool](https://github.com/ikarus23/MifareClassicTool) and [NFC Tools](https://www.wakdev.com/) — NFC references.

## License

[GNU GPL v3.0](LICENSE).
