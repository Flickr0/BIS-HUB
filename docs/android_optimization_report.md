# Android Optimization Report

> Generated: Performance Audit — bis_alazhar v1.1.0+2

---

## 1. APK / AAB Build Configuration

**File:** `android/app/build.gradle.kts`

### 1.1 No ABI Splits Configured

Currently, the build script does **not** define ABI splits or `android.bundle` configuration:

```kotlin
android {
    // no splits block
}
```

Without ABI splits, the APK includes native libraries for **all** architectures (armeabi-v7a, arm64-v8a, x86_64), inflating the APK unnecessarily.

**Recommendation:** Add ABI split configuration:

```kotlin
splits {
    abi {
        isUniversalApk = false
        isEnable = true
        reset()
        include("armeabi-v7a", "arm64-v8a")
    }
}
```

Or for AAB (recommended), add to `gradle.properties`:
```
android.bundle.enableUncompressedNativeLibs=false
```

**Estimated savings:** ~10–20 MB per APK variant.

### 1.2 No Resource Shrinking

`shrinkResources` and `minifyEnabled` are not explicitly set. If they default to `false`, unused resources (including the ~1.3 MB of screenshots) are bundled.

**Recommendation:**
```kotlin
buildTypes {
    release {
        isMinifyEnabled = true
        isShrinkResources = true
        proguardFiles(
            getDefaultProguardFile("proguard-android-optimize.txt"),
            "proguard-rules.pro"
        )
    }
}
```

**Estimated savings:** ~1–2 MB (from unused drawables/assets).

### 1.3 minSdk Not Explicitly Set

```kotlin
minSdk = flutter.minSdkVersion
```

Flutter's default `flutter.minSdkVersion` is 21 (Android 5.0). If actual usage allows a higher minSdk (e.g., 23), it reduces the number of supported devices but also reduces APK size slightly (fewer compatibility libraries).

**Action:** Keep as-is unless you want to drop pre-Android 6.0 support.

---

## 2. Native Libraries

- `com.google.gms.google-services` plugin is applied (Firebase).
- Firebase brings multiple native libraries (Firebase Crashlytics, Analytics, Auth, Firestore).
- **Action:** Ensure only needed Firebase products are included (check `firebase_options.dart`).
    - If using only Auth + Firestore, exclude Analytics if not needed:
      ```kotlin
      implementation(platform("com.google.firebase:firebase-bom:32.7.0")) {
          exclude("com.google.firebase", "firebase-analytics")
      }
      ```

**Estimated savings:** ~1–2 MB.

---

## 3. Android Permissions

Check for unnecessary permissions in `android/app/src/main/AndroidManifest.xml`:

- `INTERNET` — required
- `CAMERA` — if `image_picker` + `google_mlkit_text_recognition` use it
- `READ_EXTERNAL_STORAGE` / `WRITE_EXTERNAL_STORAGE` — potentially removable on API 30+
- `READ_MEDIA_IMAGES` — if targeting API 33+

**Action:** Audit manifest permissions and remove those not strictly required.

---

## 4. ProGuard / R8 Rules

If ProGuard/R8 is enabled (not currently):
- Firebase and Google Play Services require specific keep rules.
- **Action:** Add `proguard-rules.pro` with necessary keep rules if minification is enabled.

---

## 5. Keystore Security

**File:** `android/app/upload-keystore.jks` — **committed to the repository!**

This is a **security risk**. The keystore should be:
1. Added to `.gitignore`
2. Stored securely (e.g., encrypted CI secret)
3. Referenced via environment variable in `build.gradle.kts`

**Severity:** **High** (security, not performance)

---

## 6. Summary

| Issue | Impact | Effort | Estimated Size Savings |
|---|---|---|---|
| No ABI splits | High (10–20 MB) | Low | **10–20 MB** |
| Resource shrinking disabled | Medium | Low | 1–2 MB |
| Keystore committed (security) | Critical | Medium | N/A (security fix) |
| Firebase Analytics possibly unused | Medium | Low | 1–2 MB |
| minSdk at Flutter default | Low | Low | minimal |

---

*End of report.*
