# Android Release Signing

The Android release build uses these local files:

- `android/key.properties`
- `android/app/upload-keystore.jks`

Both files are ignored by Git on purpose. Keep a private backup of them and copy them to any new machine before building release APKs or app bundles.

Build commands:

```sh
flutter build apk --release
flutter build appbundle --release
```

To install a new version over an old installed version, Android requires:

1. The same `applicationId`: `com.example.bis_alazhar`
2. The same signing key: `android/app/upload-keystore.jks`
3. A higher build number in `pubspec.yaml`, for example `version: 1.1.1+3`

If a previously installed APK was signed with a different key, Android will not update it in place. Uninstall that old APK once, then install builds signed with this release key going forward.
