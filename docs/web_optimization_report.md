# Web Optimization Report

> Generated: Performance Audit — bis_alazhar v1.1.0+2

---

## 1. Web Entry Point

**File:** `web/index.html`

### Current Configuration
- Flutter service worker loader (`flutter.js`)
- Google Fonts CSS preconnect + preload (Cairo)
- **cropperjs** CDN stylesheet preload (for `image_cropper` web support)

### Observations
- No `base` tag — deployment path may vary
- No `canonical` URL for SEO
- No `defer` or `async` on any external scripts
- No `Content-Security-Policy` meta tag

### Recommendations
| Item | Severity | Description |
|---|---|---|
| Add `<base href="/">` | Medium | Ensures assets load correctly in subdirectory deployments |
| Add `Content-Security-Policy` | Medium | Security hardening for production |
| Add canonical link | Low | SEO improvement |
| Inline critical CSS | Low | Reduce render-blocking requests |

---

## 2. CanvastKit (CanvasKit / Skia Web)

- The app does **not** override `CanvasKitVariant` in `web/index.html`.
- When using Google Fonts on Web, CanvasKit renderer is sometimes preferable for text rendering consistency.
- **Action:** Evaluate whether to force `CanvasKitVariant.default` or `CanvasKitVariant.auto` based on text rendering quality in Cairo Arabic glyphs.

**Severity:** Low (visual quality, not performance)

---

## 3. Deferred Imports (Code Splitting)

The app **already uses deferred imports** in `main.dart` for:
- Login, Home, Assistant, Forum, Notifications, GPA Calculator, Files, Profile, Schedule, Subjects, Years, Register, Privacy, Onboarding screens.

```
deferred as login_deferred;
deferred as home_deferred;
deferred as assistant_deferred;
...
```

This is **good practice** and reduces initial download size on web. However, some deferred chunks may still be large.

**Recommendation:**
- Verify each deferred library is loaded lazily (only on navigation).
- Consider code-splitting heavy packages (e.g., `syncfusion_flutter_pdf`, `google_mlkit_text_recognition`) so they load only when the relevant screen is visited.

---

## 4. Heavy Asset Loading (Screenshots)

| File | Size | Impact on Web |
|---|---|---|
| `assets/screenshots/screen4.png` | **464 KB** | Largest single asset — blocks page load if precached |

**Action:** Remove unused screenshots from assets/ (see `unused_resources_report.md`).
**Savings:** ~1.3 MB transferred on every page load.

---

## 5. Google Fonts Network Loading

- Google Fonts Cairo is loaded from `fonts.googleapis.com` at runtime.
- On Web, this means an extra **network round-trip** before text renders (FOUT — flash of unstyled text).
- **Recommendation:** Bundle Cairo as local TTF/WOFF2 files to eliminate network dependency (see `font_optimization_report.md`).

**Severity:** Medium (visible text flash, slower Time-to-Interactive)

---

## 6. JavaScript Interop

- `lib/load-test.js` exists but is not referenced by any Dart code.
- **Action:** Remove or move to project root.

---

## 7. Summary

| Issue | Impact | Effort |
|---|---|---|
| No CSP/security headers | Medium | Low |
| Unused screenshots in assets | High (1.3 MB) | Trivial |
| Google Fonts network round-trip | Medium | Medium (see font report) |
| Cropper.js CDN dependency | Low | Low |
| CanvasKit not explicitly configured | Low | Low |
| Load-test.js inside lib/ | Low | Trivial |

---

*End of report.*
