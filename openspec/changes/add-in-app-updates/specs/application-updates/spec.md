## ADDED Requirements
### Requirement: Trusted stable update discovery
The application SHALL check only its existing public stable release stream, automatically without blocking startup and manually from settings, and SHALL offer only a strictly newer native version with consistent validated metadata.
#### Scenario: Up to date or unavailable catalog
- **WHEN** the installed build is current or the catalog fails
- **THEN** show the corresponding truthful state and allow retry without blocking NFC or saved records
#### Scenario: Untrusted or incomplete release
- **WHEN** metadata has invalid URLs, identity, version, digest or size
- **THEN** reject it before download
### Requirement: Durable cancellable download
Downloads SHALL survive navigation and process recreation using Android DownloadManager, expose progress and waiting/error states, and permit explicit cancellation and retry.
#### Scenario: Restart during download
- **WHEN** the process is recreated
- **THEN** restore the same download rather than enqueueing a duplicate
#### Scenario: Cancel download
- **WHEN** the user cancels
- **THEN** remove only that updater-owned download and invalidate late results
### Requirement: Verified user-confirmed installation
The application SHALL validate actual APK size, SHA-256, package, native version, signer continuity and OS compatibility before handing a read-only content URI to the system installer. Installation SHALL require user action and platform permission.
#### Scenario: Corrupt or foreign APK
- **WHEN** any artifact check fails
- **THEN** refuse installation and allow a fresh download
#### Scenario: Permission or installer cancellation
- **WHEN** permission is denied or installation is canceled
- **THEN** preserve a retryable state without claiming success or reopening the installer automatically
#### Scenario: Successful update
- **WHEN** the app starts at the target version or newer
- **THEN** remove stale updater files and retain application settings and saved records
