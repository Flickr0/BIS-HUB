# Runtime Performance Report

> Generated: Performance Audit — bis_alazhar v1.1.0+2

---

## 1. Missing `const` Constructors

Flutter performs best when widgets and objects are `const` — they are canonicalized and rebuilt less often.

### Files with `const` opportunities:
- `lib/app/theme_tokens.dart` (600+ lines) — many color/gradient constants are `static final` instead of `static const`
- Various widget build methods returning non-const children

**Severity:** Medium (compounds over large widget trees)

**Recommendation:** Run `dart fix --apply` and manually verify const-correctness in frequently-rebuilt widgets.

---

## 2. `setState` Usage

No excessive `setState` calls were found in the codebase, but the app uses **Provider** for state management, which is appropriate. However:

- Some screens may call `setState` in `build()` methods or inside `ListView.build` item builders — check for this pattern.
- **Action:** Search for `setState` calls inside scrollable builders (potential jank).

**Severity:** Low (requires deeper profiling)

---

## 3. `dispose` Patterns

Most stateful widgets should override `dispose()`. A quick search did not reveal missing dispose methods, but attention should be paid to:

- Controllers (`TextEditingController`, `AnimationController`, `ScrollController`)
- Stream subscriptions
- Focus nodes

**Recommendation:** Verify all controllers are properly disposed. Use `dart analyze` to detect missing dispose calls.

**Severity:** Medium (memory leaks on navigation)

---

## 4. Heavy Synchronous Operations

### 4.1 JSON / Large String Parsing
- `lib/core/features/home/test.txt` (89 KB) — if loaded synchronously in any screen, would cause frame drops.
- No evidence it is loaded, but if it ever is, use `compute()` or `Isolate`.

### 4.2 Image Decoding
- `assets/screenshots/screen4.png` (464 KB) — decoding large PNG images on the main thread causes UI jank.
- **Recommendation:** Use `precacheImage()` and resize large images before display.

### 4.3 Google ML Kit (Text Recognition)
- `google_mlkit_text_recognition` is a heavy synchronous/async operation.
- **Action:** Ensure it runs in a background isolate or at least off the UI thread.
- **Severity:** Medium to High (camera frames + ML processing can drop to single-digit FPS)

### 4.4 Firebase Firestore Queries
- Firestore reads are network-bound, but large document sets (e.g., forum posts, subjects, schedules) can cause rebuild storms.
- **Action:** Use `FirebaseFirestore.instance` with pagination (`limit()`, `startAfter()`). Verify all queries are paginated.

---

## 5. Widget Rebuild Efficiency

### 5.1 Provider Usage
The app uses `Provider` pattern. Good practices:
- Use `context.select<T, R>()` instead of `context.watch<T>()` to rebuild only when specific properties change.
- Use `Consumer` with granular `builder` to avoid rebuilding entire widget trees.

**Action:** Audit Provider consumers — if any `Consumer` wraps a large widget tree unnecessarily, refactor.

### 5.2 `ListView.build` / `GridView.builder`
- Verify all list/grid views use `Builder` constructors (lazy loading), not the `ListView(children:[...])` constructor.
- One `ListView` in the codebase was checked and uses `.builder` — confirm the rest.

---

## 6. Memory Considerations

| Item | Risk | Recommendation |
|---|---|---|
| Images in assets/screenshots/ | High (1.3 MB cached) | Remove unused, resize used |
| PDF file preview (syncfusion) | High (PDF rendering is memory-intensive) | Ensure `dispose` on PDF controller |
| Google Maps / location (future) | Medium | Not currently used — skip |
| Hive boxes | Low | Hive is efficient; ensure boxes are closed on exit |

---

## 7. Summary

| Issue | Severity | Effort |
|---|---|---|
| Missing `const` on theme tokens | Medium | Low (`dart fix`) |
| Large image decoding on main thread | Medium | Low (precache, resize) |
| ML Kit text recognition on UI thread | High | Medium (isolate) |
| Firestore queries not paginated (verify) | Medium | Low |
| Scrollable without `.builder` (verify) | Medium | Low |
| Missing `dispose` on controllers (verify) | Medium | Low |

---

*End of report.*
