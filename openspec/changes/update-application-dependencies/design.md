## Approach
Inventory the direct manifests and Android build pins. Query official registries and Pub resolution. Prefer supported stable releases; do not override parent or Flutter constraints. Apply the smallest necessary caller changes and preserve signing, NFC and storage contracts.
## Compatibility decisions
Use Flutter 3.50.3 / Dart 3.14.3 and the official material_ui package; replace every deprecated Material import consistently, including tests. Preload design fonts in setUpAll, matching the existing render suite, before widget trees can subscribe to font-change notifications.

Use Kotlin 2.5.0 with AGP 9.4.1 and Gradle 9.8.1, the newest versions in its fully supported compatibility matrix. Newer AGP 9.5.3 and Gradle 9.9.4 exist but exceed that matrix; do not force them. Preserve Java 17 and release signing. The historical F-Droid recipe targets the upstream v0.1.2 tag, not this application revision, and remains unchanged.

## Verification
Require locked dependency restoration, analyze, existing full tests and a real application build. Record exact outdated-package holdbacks and execution boundaries.
