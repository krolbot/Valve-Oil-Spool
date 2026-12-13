# Android releases

Application ID: `io.github.krolbot.vospool`. Version: `pubspec.yaml`.
Universal APK: `arm64-v8a`, `armeabi-v7a`, `x86_64`.

## Signing

Keep the same signing key for app updates. Certificate SHA-256:

```text
1f71687617118ec112b1570bf71d8dc39e78a9d2c9f4dd13f098678897ce2425
```

For a local release build, set `storeFile`, `storePassword`, `keyAlias` and
`keyPassword` in `android/key.properties`. `storeFile` is relative to
`android/app/` unless absolute. Keep the properties file and keystore out of Git.

GitHub Actions uses `ANDROID_KEYSTORE_BASE64` and `ANDROID_KEYSTORE_PASSWORD`.
The workflow removes temporary signing files after the build.

## Publish an APK

1. Update the version and build number in `pubspec.yaml`.
2. Run **Signed Android APK** on the release commit.
3. Download the artifact containing the APK, `SHA256SUMS` and `build-info.json`.
4. Publish those files in a new GitHub Release. Do not replace an existing version.

The workflow checks the package, version, ABIs, 16 KB alignment and signing
certificate. `build-info.json` links the APK hash to its source commit.

Use `candidate_run` only to recheck an APK from a failed verification run when
its application source is unchanged and its SHA-256 is known.

## Older installations

`io.github.kompumaster.nfcspool` and `io.github.krolbot.nfcspool` install separately
from VO Spool. Export saved tags before switching; Android does not transfer
their data to the new package.
