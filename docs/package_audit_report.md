# Package Audit Report

> Generated: Performance Audit — bis_alazhar v1.1.0+2

---

## 1. Dependencies Overview

**Source:** `pubspec.yaml`

**Total direct dependencies:** 24
**Total dev dependencies:** 4

---

## 2. Full Dependency Audit

| # | Package | Version | Purpose | Usage Verified? | Size Impact | Alternative | Action |
|---|---|---|---|---|---|---|---|
| 1 | `flutter` | SDK | Framework | ✅ Yes | — | — | Keep |
| 2 | `firebase_core` | ^3.12.0 | Firebase init | ✅ Yes | ~2 MB | — | Keep |
| 3 | `firebase_auth` | ^5.5.0 | Authentication | ✅ Yes | ~1.5 MB | — | Keep |
| 4 | `cloud_firestore` | ^5.6.5 | Database | ✅ Yes | ~2 MB | — | Keep |
| 5 | `firebase_storage` | ^12.4.0 | File storage | ✅ Yes | ~1 MB | — | Keep |
| 6 | `google_sign_in` | ^6.3.0 | Google login | ✅ Yes | ~1 MB | — | Keep |
| 7 | `provider` | ^6.1.5 | State management | ✅ Yes | ~100 KB | Riverpod, Bloc | Keep (good fit) |
| 8 | `hive` | ^2.2.3 | Local storage | ✅ Yes | ~500 KB | shared_preferences, sqflite | Keep |
| 9 | `hive_flutter` | ^1.1.0 | Hive Flutter init | ✅ Yes | ~100 KB | — | Keep |
| 10 | `dio` | ^5.7.0 | HTTP client | ✅ Yes (ProfileApi) | ~300 KB | `http` package | Keep |
| 11 | `image_picker` | ^1.1.2 | Camera/gallery | ✅ Yes | ~500 KB | — | Keep |
| 12 | `image_cropper` | ^8.1.0 | Image cropping | ✅ Yes (with picker) | ~300 KB | — | Keep |
| 13 | `url_launcher` | ^6.3.1 | Open external URLs | ✅ Yes | ~150 KB | — | Keep |
| 14 | `file_picker` | ^8.1.7 | File selection | ✅ Yes | ~400 KB | — | Keep |
| 15 | `flutter_markdown` | ^0.7.6 | Markdown rendering | ❓ Unconfirmed | ~200 KB | Custom widget | **Verify** |
| 16 | `syncfusion_flutter_pdf` | ^28.2.5 | PDF viewing | ❓ Unconfirmed | **~8 MB** | `flutter_pdfview`, `pdfx` | **Review — heavy** |
| 17 | `google_mlkit_text_recognition` | ^0.14.0 | OCR text scan | ❓ Unconfirmed | **~6 MB** (native) | `mlkit` or server-side | **Review — heavy** |
| 18 | `shared_preferences` | ^2.3.5 | Simple key-value store | ✅ Yes | ~100 KB | — | Keep |
| 19 | `google_fonts` | ^6.2.1 | Cairo font | ✅ Yes | ~200 KB (cached) | Local TTF | See font report |
| 20 | `connectivity_plus` | ^6.1.3 | Network status | ✅ Yes | ~200 KB | `dart:io` | Keep |
| 21 | `intl` | ^0.20.2 | i18n / formatting | ✅ Yes | ~300 KB | — | Keep |
| 22 | `flutter_localizations` | SDK | Localization | ✅ Yes | — | — | Keep |
| 23 | `cupertino_icons` | ^1.0.8 | iOS icons | ✅ Yes | ~50 KB | — | Keep |
| 24 | `path_provider` | ^2.1.5 | File paths | ✅ Yes | ~100 KB | — | Keep |

### Dev Dependencies

| # | Package | Version | Purpose | Usage Verified? | Action |
|---|---|---|---|---|---|
| 1 | `flutter_test` | SDK | Testing | ✅ Used | Keep |
| 2 | `flutter_lints` | ^5.0.0 | Linting | ✅ Used | Keep |
| 3 | `mockito` | ^5.4.4 | Mocking | ✅ Used | Keep |
| 4 | `build_runner` | ^2.4.14 | Code generation | ✅ Used (likely Hive) | Keep |

---

## 3. High-Impact Packages (Review Candidates)

### 3.1 `syncfusion_flutter_pdf` — ~8 MB native libraries
- **Current ~28.2.5** (latest major)
- Purpose: PDF rendering in-app
- **Verify:** Is there a PDF viewer screen? Is it actually used? If rarely used, consider lazy-loading or using platform PDF viewer.
- **Alternatives:**
  - `flutter_pdfview` (~2 MB) — lighter, uses platform PDF renderer
  - `pdfx` (~3 MB) — supports both local and network PDFs
  - Open PDF externally via `url_launcher` (0 MB)
- **Potential savings:** ~5–8 MB

### 3.2 `google_mlkit_text_recognition` — ~6 MB native libraries
- **Current ~0.14.0**
- Purpose: OCR / text recognition from camera images
- **Verify:** Is the `ocr_scanner/` feature dead? If so, this entire dependency is unused.
- **Alternatives:**
  - Server-side OCR (e.g., Google Cloud Vision API) — 0 MB app size
  - `google_mlkit_commons` alone (lighter) — if only barcode scanning is needed
- **Potential savings:** ~6 MB

### 3.3 `flutter_markdown` — ~200 KB
- **Verify:** Which screen renders Markdown? Possibly forum posts or privacy policy.
- If only used on one screen and could be replaced with a basic `Text` widget with formatting, remove.
- **Potential savings:** ~200 KB

---

## 4. Duplicate / Overlapping Packages

| Packages | Overlap | Recommendation |
|---|---|---|
| `hive` + `shared_preferences` | Both store local data | Hive is used for structured data; shared_preferences for simple flags. Acceptable. |
| `dio` + `http` (not present) | Dio used for ProfileApi; no http package | Clean — keep Dio |

---

## 5. Lighter Alternatives

| Current Package | Size | Lighter Alternative | Size | Savings |
|---|---|---|---|---|
| `syncfusion_flutter_pdf` | ~8 MB | `flutter_pdfview` or external viewer | ~0–2 MB | **~6–8 MB** |
| `google_mlkit_text_recognition` | ~6 MB | Server-side OCR or remove | 0 MB | **~6 MB** |
| `google_fonts` (with network) | ~200 KB cache | Local TTF files | ~60–120 KB | ~80–140 KB |
| `dio` | ~300 KB | `http` package | ~100 KB | ~200 KB |
| `provider` | ~100 KB | `state_notifier` or `ValueNotifier` | ~30 KB | ~70 KB |

---

## 6. Summary

| Priority | Package | Current Size | Potential Savings | Effort | Risk |
|---|---|---|---|---|---|
| 🔴 High | `syncfusion_flutter_pdf` | ~8 MB | **~6–8 MB** | Medium (refactor viewer) | Low if usage is minimal |
| 🔴 High | `google_mlkit_text_recognition` | ~6 MB | **~6 MB** | Low (if ocr_scanner is dead) | None if feature is dead |
| 🟡 Medium | `flutter_markdown` | ~200 KB | ~200 KB | Low | Low |
| 🟢 Low | `google_fonts` | ~200 KB cached | ~80–140 KB | Medium | Low |
| 🟢 Low | `dio` → `http` | ~300 KB | ~200 KB | Medium | Medium (API changes) |
| | **Total potential savings** | | **~12–14 MB** | | |

---

## 7. Security Notes

- No obvious vulnerable packages detected at current versions.
- `build_runner` is dev-only — not shipped to production.
- `upload-keystore.jks` committed in `android/app/` is a separate security concern.

---

*End of report.*
