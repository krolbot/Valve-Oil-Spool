## Why
VO Spool currently requires users to find and install each GitHub APK manually. Implement a complete user-confirmed Android update flow without a new backend or distribution channel.
## What Changes
- Check the existing public stable GitHub release and build-info.json automatically and on demand.
- Show release version/notes, download progress, cancellation, errors and retry; keep updates independent of NFC and app startup.
- Use Android DownloadManager for persistent background downloads, verify size/hash/package/native version/signer/OS compatibility, then hand off to the system installer after explicit consent and unknown-source permission.
- Verify parsing, async lifecycle, UI and native build contracts, and exercise an isolated Android update on CI where available.
## Capabilities
### New Capabilities
- `application-updates`: Stable GitHub APK update discovery, download and installation handoff.
### Modified Capabilities
None.
## Impact
Application provider, settings and a nonblocking home update action; Android updater bridge, restricted FileProvider and install permission; regression tests and CI verification. No backend, Play distribution, silent install, release publication or physical printer/NFC action.
