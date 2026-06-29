# Font Optimization Report

> Generated: Performance Audit — bis_alazhar v1.1.0+2

---

## 1. Current Font Strategy

The app uses **Google Fonts Cairo** via the `google_fonts` package.

**Code pattern observed:**
```dart
GoogleFonts.cairo(
  textStyle: TextStyle(...),
)
```

or:
```dart
GoogleFonts.getFont('Cairo')
```

**No local font files** exist in the project (`*.ttf`, `*.otf`, `*.woff`, `*.woff2` not found).

---

## 2. Impact of Google Fonts Network Loading

### Pros
- No font files in repo
- Automatic updates when Google updates the font
- Simple setup

### Cons
- **Network round-trip** on first launch (or on every launch if not cached)
- **FOUT (Flash of Unstyled Text)** — text renders in system font until Cairo loads
- **Offline failure** — app will use fallback font (usually sans-serif) if network is unavailable
- **GDPR/privacy** — `fonts.googleapis.com` is a third-party request

### Measured Impact
| Platform | Impact |
|---|---|
| **Web** | Extra DNS + TCP + TLS + HTTP request before any text appears |
| **Android** | Network request blocks text rendering (though `google_fonts` caches after first load) |
| **iOS** | Same as Android |

---

## 3. Recommendations

### 3.1 Bundle Local Font Files (Recommended)

Download Cairo TTF/WOFF/WOFF2 and bundle in `assets/fonts/`.

**Steps:**
1. Download Cairo static TTF files from [Google Fonts](https://fonts.google.com/specimen/Cairo) or [github.com/google/fonts](https://github.com/google/fonts/tree/main/ofl/cairo)
2. Place in `assets/fonts/` (only the weights used: Regular, Bold, possibly Medium/SemiBold)
3. Declare in `pubspec.yaml`:
```yaml
flutter:
  fonts:
    - family: Cairo
      fonts:
        - asset: assets/fonts/Cairo-Regular.ttf
        - asset: assets/fonts/Cairo-Bold.ttf
          weight: 700
```
4. Replace `GoogleFonts.cairo(...)` with `const TextStyle(fontFamily: 'Cairo', ...)` throughout the app.
5. Remove `google_fonts` from dependencies (optional, see note).

**Estimated size of local fonts:** ~60–120 KB (2–3 weight variants)

**Network request eliminated:** Yes

**Note:** If `google_fonts` package is used elsewhere (e.g., other Google Fonts), keep the dependency but remove Cairo from network loading by declaring it locally.

### 3.2 Preload + Cache (Minimal Change)

If network loading is preferred, at least preload the font:

```dart
// In main.dart or splash screen
await GoogleFonts.prefetchFonts([GoogleFonts.cairo()]);
```

This triggers the font download early, reducing FOUT on subsequent screens.

### 3.3 Fallback Font Optimization

The system fallback for Arabic text on Android is "Noto Naskh Arabic". Ensure it's an acceptable fallback during network loading.

---

## 4. Comparative Analysis

| Approach | Bundle Size Impact | Network Requests | Offline Support | FOUS/FOUT |
|---|---|---|---|---|
| **Current** (Google Fonts network) | 0 KB added | 1 per app launch | No | Yes (FOUT) |
| **Local fonts** | +60–120 KB | 0 | Yes | None |
| **Preload + cache** | 0 KB added | 1 (preloaded) | Cached after 1st load | Reduced |

---

## 5. `google_fonts` Package Size

- Package adds minimal Dart code (~50 KB compiled).
- Main cost is the network dependency, not the package itself.

---

## 6. Summary

| Action | Benefit | Effort | Savings |
|---|---|---|---|
| Bundle local Cairo TTF | Eliminate network round-trip, offline support | Medium | ~1 network request per session |
| Preload Cairo on splash | Reduce FOUT | Low | None (still network) |
| Remove google_fonts (optional) | Cleaner deps | Low | ~50 KB code |

**Recommended:** Bundle 2–3 local TTF variants (~60–120 KB total). This is a one-time cost that eliminates the network request permanently.

---

*End of report.*
