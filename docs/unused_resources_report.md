# Unused Resources Report

> Generated: Performance Audit — bis_alazhar v1.1.0+2

---

## 1. Empty / Stub Directories

| Directory | Status | Action | Size Impact |
|---|---|---|---|
| `lib/core/features/ocr_scanner/` | Empty — no files exist | Remove directory | ~negligible |

The `ocr_scanner/` directory appears to be a planned (but never implemented) feature stub. No Dart files reference it.

---

## 2. Artifact / Residual Files

### 2.1 `lib/core/features/home/test.txt`
- **Size:** 89 KB
- **Content:** Unknown (binary/text artifact)
- **Referenced by any Dart code?** No
- **Action:** Remove file
- **Estimated savings:** ~89 KB

### 2.2 `lib/core/features/home/home_screen.dart.artifacts/`
- A build artifact directory inside the source tree
- **Referenced by any Dart code?** No
- **Action:** Remove entire directory
- **Estimated savings:** unknown (likely small)

### 2.3 `lib/load-test.js`
- **Location:** `lib/load-test.js` — a JavaScript file inside a Dart lib/ directory
- **Purpose:** Load testing script (not imported by any Dart code, not served by web/)
- **Action:** Move to project root or remove
- **Estimated savings:** ~small (JS file)

---

## 3. Potentially Dead Dart Code

### 3.1 Duplicate Responsive Utilities

| File | Lines | Purpose |
|---|---|---|
| `lib/core/utils/app_responsive.dart` | ~100+ | Screen size breakpoints, `ScreenSize` enum, helper getters |
| `lib/core/utils/responsive.dart` | ~100+ | Similar responsive layout utilities |

Both files provide similar responsive breakpoint logic. Grep shows:
- `app_responsive.dart` is imported in 0 files (dead)
- `responsive.dart` is imported in multiple screens (live)

**Action:** Remove `app_responsive.dart` if confirmed unused (verify with `dart analyze`).
**Estimated savings:** ~100+ lines of dead code.

### 3.2 Redundant Theme Tokens

| File | Lines | Notes |
|---|---|---|
| `lib/app/theme_tokens.dart` | 600+ | Defines colors, gradients, shadows, text styles |

Cross-reference shows most tokens are referenced. However, some gradient/color definitions may be unused. Requires per-token grep to verify each constant. Marked for **further investigation**.

### 3.3 Unused Screenshots (Asset Files)

| File | Size | Likely Usage |
|---|---|---|
| `assets/screenshots/screen1.png` | varies | Not referenced in code |
| `assets/screenshots/screen2.png` | varies | Not referenced in code |
| `assets/screenshots/screen3.png` | varies | Not referenced in code |
| `assets/screenshots/screen4.png` | **464 KB** | Not referenced in code |
| `assets/screenshots/screen5.png` | varies | Not referenced in code |
| `assets/screenshots/screen6.png` | varies | Not referenced in code |

**Total screenshot size:** ~1.3 MB
**Action:** Remove or move out of `assets/` (store in repo as reference, but exclude from app bundle).
**Estimated savings:** ~1,300 KB from APK/IPA bundle.

---

## 4. Unused / Residual Dependencies

See full analysis in `package_audit_report.md`.

Likely candidates:
- `syncfusion_flutter_pdf` (heavy ~8 MB) — verify it is actually used in profile/PDF viewing screens
- `google_mlkit_text_recognition` — verify actual usage (potentially tied to the dead `ocr_scanner/` stub)
- `flutter_markdown` — verify it is rendered on any screen

---

## 5. Summary of Savings

| Category | Estimated Savings | Effort |
|---|---|---|
| Artifact files (test.txt, .artifacts/) | ~89 KB + small | Trivial |
| Unused screenshots | ~1,300 KB | Trivial |
| Empty directory (ocr_scanner/) | negligible | Trivial |
| Dead Dart code (app_responsive.dart) | ~100 lines | Low (verify + remove) |
| Unused/overheavy packages | ~8–16 MB APK | Medium (see package report) |
| **Total estimated bundle reduction** | **~1.4 MB + dead code** | |

---

*End of report.*
