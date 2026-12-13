# In-app update verification

Historical evidence for the revisions below. The agent-written tests, fixtures, emulator driver and dedicated verification workflow have since been removed at the project owner's request. They are not part of the current verification setup; see `AGENTS.md` for the no-new-tests rule.

## Application source and artifact

Application source: `f733ef4491bf199481a6da7533d9a9eb1f50cd14`.
Native verification source: `3c753702f2a865bd7e50939c33bb74eeccdd0b74`.
The later changes are confined to tests and verification tooling; the application source, Android main source/build configuration and dependency files are unchanged from the signed artifact.

- `flutter analyze --no-pub`: no issues.
- `flutter test --no-pub --reporter expanded`: 193 passing tests, including catalog validation, lifecycle/retry/cancellation and all updater states in Russian/English at narrow width and enlarged text.
- `openspec validate add-in-app-updates --strict`: passed.
- The production Dart catalog reader fetched the real public GitHub release and validated `0.3.3+9`, size `56963528`, SHA-256 `b12587270beb315553b7fd980fb3abef61f15bb1851d8445339362a3f78b4e75`.
- [Linux and Windows CI](https://github.com/krolbot/Valve-Oil-Spool/actions/runs/49048534973): passed.
- [Signed APK workflow](https://github.com/krolbot/Valve-Oil-Spool/actions/runs/49048580589): passed, including package/version, universal ABIs, alignment, permanent signer and R8/JNI descriptor checks.

Candidate: `VO-Spool-0.3.4.apk`, package `io.github.krolbot.vospool`, native version `10`.

- Size: `56177545` bytes.
- SHA-256: `82b7a5bcc9726c26912339b731b29c106781e042fb60b44b4cd94b22c59a1ceb`.
- Signer SHA-256: `1f71687617118ec112b1570bf71d8dc39e78a9d2c9f4dd13f098678897ce2425`.
- Downloaded artifact bytes matched the manifest; ZIP integrity passed.

## Android runtime acceptance

The isolated Android 15 emulator uses debug-signed native versions 10 and 11. These fixtures are not public releases and do not replace the permanent release signer.

[Android runtime verification](https://github.com/krolbot/Valve-Oil-Spool/actions/runs/49052924447) passed: 17 native test invocations plus the external UI driver. [Linux and Windows CI for the verification source](https://github.com/krolbot/Valve-Oil-Spool/actions/runs/49052924693) also passed.

Exercised paths:

- Real GitHub APK download through DownloadManager, cancellation, and persisted download recovery across separate app processes.
- Rejection of incorrect hashes/native versions, a foreign package, a different signer and an archive tampered with after validation.
- Positive validation of the newer same-signer APK, restricted content URI and updater-only cancellation cleanup.
- Android unknown-source settings, return without permission and a retryable permission state.
- Normal application launch, the production Flutter update indicator/page/install control and the native MethodChannel handoff.
- Actual system installer cancellation, return to the ready state, a second explicit install attempt and system confirmation.
- PackageManager-confirmed native update `10 -> 11`, persistence of an app-private data marker and cleanup of the completed updater state.

Terminal runtime result: `Verified system update 10 -> 11, signer continuity, data preservation and cleanup`.

These are isolated-emulator results, not a claim that the release APK was installed on the user's physical device.

The signed APK is a CI candidate, not a newly published GitHub release. Physical-device acceptance is separate from the isolated emulator checks.
