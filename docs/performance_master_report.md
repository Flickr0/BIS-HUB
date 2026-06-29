# Performance Master Report

> Generated: Performance Audit — bis_alazhar v1.1.0+2
> Scope: lib/, assets/, android/, ios/, web/, pubspec.yaml

---

## Top 20 Ranked Improvements

Ranking methodology: **Impact × Reach ÷ Effort**. Higher rank = more urgent.

| Rank | Improvement | Category | Estimated Savings | Effort | Risk | Report Ref |
|---|---|---|---|---|---|---|
| **1** | 🔴 Remove unused screenshots (6 files, ~1.3 MB) | Assets | **~1.3 MB** | Trivial | None | image_report.md |
| **2** | 🔴 Add ABI splits in Android build | Android | **10–20 MB** per APK | Low | Low | android_report.md |
| **3** | 🔴 Review `syncfusion_flutter_pdf` (8 MB) dependency | Packages | **~6–8 MB** | Medium | Low | package_report.md |
| **4** | 🔴 Review `google_mlkit_text_recognition` (6 MB) dependency | Packages | **~6 MB** | Low (if feature dead) | None | package_report.md |
| **5** | 🔴 Enable `shrinkResources` + `minifyEnabled` in Android | Android | **~1–2 MB** | Low | Low | android_report.md |
| **6** | 🟡 Remove artifact files (test.txt 89 KB, .artifacts/) | Cleanup | **~89 KB** | Trivial | None | unused_report.md |
| **7** | 🟡 Remove empty `ocr_scanner/` directory | Cleanup | negligible | Trivial | None | unused_report.md |
| **8** | 🟡 Convert icon.png + splash_logo.png to WebP | Images | **~334–414 KB** | Low | Medium (iOS < 14) | image_report.md |
| **9** | 🟡 Bundle local Cairo font (remove network dependency) | Fonts | 1 network request/session | Medium | Low | font_report.md |
| **10** | 🟡 Preload Google Font Cairo on splash screen | Fonts | Reduced FOUT | Low | None | font_report.md |
| **11** | 🟡 Remove dead `app_responsive.dart` (duplicate of responsive.dart) | Code | ~100 lines dead code | Low | Low | unused_report.md |
| **12** | 🟡 Add `const` to theme tokens in `theme_tokens.dart` | Runtime | Reduced rebuild cost | Low | Low | runtime_report.md |
| **13** | 🟡 Ensure `dispose()` on all controllers | Runtime | Memory leak prevention | Medium | Low | runtime_report.md |
| **14** | 🟡 Ensure Firestore queries use pagination | Runtime | Reduced rebuilds | Low | Low | runtime_report.md |
| **15** | 🟡 Verify `flutter_markdown` is actually used | Packages | **~200 KB** | Low | Low | package_report.md |
| **16** | 🟢 Remove `lib/load-test.js` from source tree | Cleanup | negligible | Trivial | None | unused_report.md |
| **17** | 🟢 Move keystore out of repo (security) | Security | N/A | Medium | Low | android_report.md |
| **18** | 🟢 Audit Android permissions in manifest | Android | negligible | Low | Low | android_report.md |
| **19** | 🟢 Add CSP + `<base>` tag in web/index.html | Web | negligible | Low | Low | web_report.md |
| **20** | 🟢 Run ML Kit text recognition off main thread | Runtime | Smoother UI | Medium | Low | runtime_report.md |

---

## Quick Wins (Effort: Trivial–Low, Impact: High)

These can be done in under 30 minutes total:

1. **Remove 6 unused screenshots** from `assets/screenshots/` (~1.3 MB)
2. **Delete artifact files** (`test.txt`, `.artifacts/`, `load-test.js`)
3. **Remove empty `ocr_scanner/` directory**
4. **Add ABI splits** to `android/app/build.gradle.kts` (10–20 MB savings)
5. **Enable resource shrinking** (`shrinkResources = true`)
6. **Add `const` to theme tokens** (run `dart fix`)
7. **Remove dead `app_responsive.dart`** (verify unused first)

**Total quick-win savings:** ~12–22 MB APK size + cleaner codebase.

---

## High-Risk Changes (Proceed with Caution)

| Change | Risk | Mitigation |
|---|---|---|
| Replace `syncfusion_flutter_pdf` | Might lose PDF features | Ensure alternative viewer covers all use cases |
| Remove `google_mlkit_text_recognition` | OCR feature may be planned for revival | Confirm with product owner |
| Convert PNG → WebP | iOS < 14 doesn't support WebP | Keep PNG fallback or target iOS 14+ |
| Replace `google_fonts` with local fonts | Text rendering may differ slightly | Compare glyphs before/after |
| Remove `dio` → `http` package | API interface changes | Use `dio` (it's fine, keep it) |

---

## Estimated Total Size Reduction

| Category | Conservative | Aggressive |
|---|---|---|
| Unused assets (screenshots) | 1.3 MB | 1.3 MB |
| Android ABI splits | 10 MB | 20 MB |
| Overheavy packages | 0 MB (keep) | 14 MB (replace) |
| Resource shrinking | 1 MB | 2 MB |
| Asset optimization (WebP) | 334 KB | 414 KB |
| Dead code / cleanup | 89 KB | 89 KB |
| **Total** | **~12.7 MB** | **~37.8 MB** |

---

## Key Metrics

| Metric | Current State | Target |
|---|---|---|
| APK size (estimated) | ~40–60 MB | ~25–35 MB |
| Total asset size in bundle | ~1.6 MB | ~300–600 KB |
| Network requests on launch | 1+ (Google Fonts) | 0 |
| Dead Dart files | 1+ (app_responsive.dart) | 0 |
| Artifact files in source tree | 3 (test.txt, .artifacts, load-test.js) | 0 |
| Empty/stub directories | 1 (ocr_scanner/) | 0 |
| Keystore committed in repo | Yes | No |
| Number of dependencies | 24 | 22–24 (drop unused) |
| ABI splits | No | Yes |
| Resource shrinking | No | Yes |

---

## Conclusion

The app has a solid architecture with deferred imports and Provider-based state management. The **biggest wins** are in reducing APK size:

1. **Android build configuration** (ABI splits + shrinkResources) — could cut **12–22 MB**
2. **Unused assets + packages** — could cut another **7–14 MB**
3. **Code cleanup** — smaller gains but improves maintainability

Total potential reduction: **~13–38 MB** from ~50 MB APK. Quick wins alone could save **~12–22 MB** in under an hour.

The committed keystore (`upload-keystore.jks`) is the most critical **security** issue found, though not a performance concern.

---

*End of report. See individual reports for detailed analysis.*
