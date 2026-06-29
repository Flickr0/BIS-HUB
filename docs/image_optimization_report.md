# Image Optimization Report

> Generated: Performance Audit — bis_alazhar v1.1.0+2

---

## 1. Asset Inventory

All PNG images found in `assets/`:

| File | Size | Dimensions (estimated) | Location |
|---|---|---|---|
| `assets/images/logo.png` | 2.4 KB | Small icon | Used in UI |
| `assets/images/icon.png` | **290 KB** | Large icon | App icon / splash |
| `assets/images/splash_logo.png` | **284 KB** | Splash image | Splash screen |
| `assets/screenshots/screen1.png` | varies | Full-screen | Unused in code |
| `assets/screenshots/screen2.png` | varies | Full-screen | Unused in code |
| `assets/screenshots/screen3.png` | varies | Full-screen | Unused in code |
| `assets/screenshots/screen4.png` | **464 KB** | Full-screen | Unused in code |
| `assets/screenshots/screen5.png` | varies | Full-screen | Unused in code |
| `assets/screenshots/screen6.png` | varies | Full-screen | Unused in code |

**Total size of all assets:** ~1.6 MB
**Screenshots subtotal:** ~1.3 MB

---

## 2. Image Optimization Opportunities

### 2.1 Convert PNG to WebP

All non-screenshot images are good candidates for WebP conversion:

| Image | PNG Size | Estimated WebP Size (lossy 90%) | Savings |
|---|---|---|---|
| `icon.png` | 290 KB | ~80–120 KB | **~170–210 KB** |
| `splash_logo.png` | 284 KB | ~80–120 KB | **~164–204 KB** |
| `logo.png` | 2.4 KB | ~1–2 KB | negligible |

**WebP conversion tools:**
```bash
# using cwebp (Google)
cwebp -q 90 assets/images/icon.png -o assets/images/icon.webp

# using Flutter's built-in asset handling
# Add webp asset declarations in pubspec.yaml
```

**Note:** WebP has excellent support on Android (API 18+) and Web (Chrome, Firefox). iOS fully supports WebP since iOS 14. If targeting iOS < 14, keep PNG fallback.

### 2.2 Remove Unused Screenshots

The 6 screenshots in `assets/screenshots/` (~1.3 MB total) are **not referenced** in any Dart code. They should be:

1. Removed from `assets/` in `pubspec.yaml`
2. Optionally kept as reference in a non-bundled location (e.g., `docs/screenshots/`)

**Estimated savings:** ~1,300 KB from APK/IPA bundle

### 2.3 PNG Compression (if staying with PNG)

If WebP conversion is not viable, apply lossless PNG compression:

| Tool | Typical Savings |
|---|---|
| `optipng -o7` | 10–25% |
| `pngcrush` | 5–15% |
| `zopflipng` | 5–10% (slower) |

Running on the 574 KB of actual used images (icon + splash_logo + logo) could save **~50–140 KB**.

### 2.4 Image Decoding Performance

- Large images (icon.png at 290 KB, splash_logo.png at 284 KB) decoded on the main thread contribute to startup latency.
- **Action:** Use `FlutterLogo` or a simpler vector asset (SVG/Lottie) for splash and app icon.
- **Action:** If raster images are required, use `precacheImage()` during splash screen.

---

## 3. Vector Asset Alternative

Consider replacing raster images with vector formats:

| Raster | Vector Alternative | Benefit |
|---|---|---|
| icon.png (290 KB) | SVG or FlutterIcon | ~2–10 KB, resolution-independent |
| splash_logo.png (284 KB) | SVG or Lottie | ~5–20 KB, can animate |
| logo.png (2.4 KB) | SVG or IconData | negligible |

Flutter packages for vector assets:
- `flutter_svg` (adds ~300 KB dependency)
- `lottie` (adds ~500 KB dependency)

**Net effect:** Replacing 574 KB of raster with ~50 KB of vector + 300 KB package = net **~224 KB savings**, plus resolution independence.

---

## 4. Summary

| Action | Savings | Effort | Risk |
|---|---|---|---|
| Remove unused screenshots | **~1,300 KB** | Trivial | None |
| Convert icon + splash_logo to WebP | **~334–414 KB** | Low | Medium (iOS < 14 support) |
| Compress remaining PNGs | ~50–140 KB | Low | None |
| Replace with vector/FlutterIcon | ~224 KB net | Medium | New dependency |
| **Total potential savings** | **~1.7–1.85 MB** | | |

---

*End of report.*
