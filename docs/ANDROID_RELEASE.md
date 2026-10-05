# Android support and release signing

CampusKart currently targets Android phones and tablets with Android 7.0 (API 24) or newer. API 24 is the minimum in `android/app/build.gradle.kts`. This is a working technical baseline; the college still needs to approve supported device sizes, OS versions, and ownership of application ID `edu.kkwagh.campus_kart`.

Release builds require a college-owned signing key. The project no longer signs release builds with the Android debug key. Copy `android/key.properties.example` to the ignored `android/key.properties`, set the four values there, and keep the keystore outside this repository. Use an absolute `storeFile` path. Alternatively set all four `CAMPUSKART_SIGNING_STORE_FILE`, `CAMPUSKART_SIGNING_STORE_PASSWORD`, `CAMPUSKART_SIGNING_KEY_ALIAS`, and `CAMPUSKART_SIGNING_KEY_PASSWORD` environment variables in the release environment. Environment values take precedence over the local file.

Create and retain the production key under the college's release owner. Document where it is backed up and who may use it; do not store it or its passwords in source control, CI artifacts, or chat. A temporary development key can verify the build process but must never be distributed as the production signing identity.

Run `tool/build_release.ps1` with the approved API URL and build version. It checks signing configuration before invoking Flutter. Verify the resulting APK certificate using `apksigner verify --print-certs build/app/outputs/flutter-apk/app-release.apk` and compare its SHA-256 certificate digest with the college-owned release certificate. A compiled release APK is not ready for distribution until signing identity, package ownership, versioning, target devices, and college distribution are approved.

Proposed device test matrix: one small phone, one larger phone, and one tablet on the lowest approved Android version and a current Android version; include sign-in, checkout, poor connectivity, app restart, text scaling, and screen-reader checks. Record the exact devices and outcomes before closing the Android support TODO.
