# BIS HUB Performance Refactor Report (Arabic / English)

Date: 2026-03-01  
Project: `bis_alazhar2` (`BIS HUB`)  
Scope: Flutter App + FastAPI Backend + Admin Dashboard compatibility

---

## 1) Executive Status | حالة التنفيذ

### Arabic
تم تنفيذ خطة تحسين الأداء بالكامل (الخطوات 1 إلى 7) بشكل تدريجي وآمن مع الحفاظ على منطق العمل وسلوك الواجهة.

### English
The full optimization plan (Steps 1 to 7) was completed incrementally and safely while preserving business logic and UI behavior.

---

## 2) Step-by-Step Implementation | التنفيذ خطوة بخطوة

## Step 1 — Backend Pagination

### 1. Explanation | شرح التغيير
تم إضافة pagination إلى endpoints الثقيلة:
- `/notes`
- `/notifications`
- `/admin/orders`
- `/admin/forum/posts`

تم اعتماد:
- `page` افتراضي `1`
- `page_size` افتراضي `20` وبحد أقصى `50`

### 2. Before | قبل
- بعض endpoints كانت تستخدم `.all()` بدون حدود.
- تحميل كامل البيانات في الذاكرة مع نمو الجداول.

### 3. After | بعد
- استعلامات paginated باستخدام `offset/limit`.
- إضافة metadata ثابتة:
```json
{
  "items": [],
  "page": 1,
  "page_size": 20,
  "total_count": 0
}
```
- إضافة فهارس أداء (indexes) لأعمدة الترتيب المستخدمة في pagination.
- الحفاظ على توافق الواجهة عبر تحديث Flutter APIs وAdmin APIs لقراءة الشكل الجديد مع fallback legacy.

### 4. Performance Impact | أثر الأداء
- تقليل حجم الاستجابة.
- تقليل ضغط DB والذاكرة.
- تحسين زمن الاستجابة مع نمو البيانات.

### 5. Risk | مستوى المخاطرة
`Medium-Low`  
السبب: تغييرات API حساسة، لكن تم الحفاظ على backward compatibility.

---

## Step 2 — Remove Aggressive Polling (Public Profile)

### 1. Explanation | شرح التغيير
تم إلغاء polling الثابت كل 20 ثانية في `PublicUserProfileScreen` واستبداله بـ:
- refresh عند `app resume`
- manual refresh
- نافذة stale لا تقل عن دقيقتين

### 2. Before | قبل
- `Timer.periodic` كل 20 ثانية.
- `setState` متكرر بدون حاجة دائمة.

### 3. After | بعد
- إزالة الـ timer الدوري.
- refresh ذكي مرتبط بحالة التطبيق أو طلب المستخدم.
- تقليل setState عبر guards لتغيير الحالة الفعلي فقط.
- الحفاظ على dispose/in-flight handling بشكل صحيح.

### 4. Performance Impact | أثر الأداء
- تقليل استهلاك الشبكة والبطارية.
- تقليل rebuilds غير الضرورية.

### 5. Risk | مستوى المخاطرة
`Low`

---

## Step 3 — Smart notifyListeners()

### 1. Explanation | شرح التغيير
تم تحسين controllers لتفعيل `notifyListeners()` فقط عند تغير حقيقي في الحالة.

Controllers المعدلة:
- `notes_controller.dart`
- `notifications_controller.dart`
- `profile_controller.dart`
- `forum_subs_controller.dart`

### 2. Before | قبل
- إشعارات listeners حتى أثناء cooldown windows بدون تغير فعلي في state/data.

### 3. After | بعد
- إضافة setters ذكية ترجع `bool` عند التغير الفعلي.
- استخدام `_notifyIfChanged(...)` بدل النداء العشوائي.
- منع notifications غير الضرورية داخل cooldown.

### 4. Performance Impact | أثر الأداء
- تقليل إعادة البناء غير المفيدة.
- تخفيف الضغط على شجرة الواجهة.

### 5. Risk | مستوى المخاطرة
`Low`

---

## Step 4 — Eliminate List Allocations

### 1. Explanation | شرح التغيير
تم إزالة نسخ الخرائط داخل `itemBuilder` في القوائم المعرضة للتمرير المتكرر.

### 2. Before | قبل
- استخدام `Map<String, dynamic>.from(...)` داخل rendering paths.

### 3. After | بعد
- تمرير map references مباشرة مع type guards.
- إلغاء object recreation لكل عنصر أثناء scroll.

الملفات المعدلة:
- `lib/core/features/notes/notes_list_screen.dart`
- `lib/core/features/notifications/notifications_screen.dart`
- `lib/core/features/forum/forum_posts_screen.dart`
- `lib/core/features/study/files_screen.dart`
- `lib/core/features/study/subjects_screen.dart`

### 4. Performance Impact | أثر الأداء
- تقليل allocations وGC pressure.
- تحسين سلاسة القوائم الطويلة.

### 5. Risk | مستوى المخاطرة
`Low`

---

## Step 5 — Reduce HomeScreen Rebuild Scope

### 1. Explanation | شرح التغيير
تم تضييق نطاق rebuild في `HomeScreen` بدون تغيير شكل الواجهة:
- نقل `ProfileApi` إلى instance ثابت خارج build.
- تحويل active page tracking إلى `ValueNotifier<int>`.
- استخراج dots widget مستقل (`_SchedulePageDots`) مع `ValueListenableBuilder`.
- إزالة `setState` الزائد في `PageView.onPageChanged` الخاص بالتبويبات.

### 2. Before | قبل
- rebuild واسع عند تغيير الصفحة.
- إنشاء service objects داخل build.

### 3. After | بعد
- updates موضعية لمؤشرات الصفحات فقط.
- تقليل churn في build tree.

### 4. Performance Impact | أثر الأداء
- تقليل rebuild frequency على الشاشة الرئيسية.
- تحسين responsiveness أثناء السحب بين بطاقات الجدول.

### 5. Risk | مستوى المخاطرة
`Low`

---

## Step 6 — Repository Hygiene

### 1. Explanation | شرح التغيير
تم تحديث `.gitignore` لإضافة:
- `admin-dashboard/node_modules/`

### 2. Before | قبل
- `node_modules` كان متتبع داخل Git (حوالي 3903 ملف).

### 3. After | بعد
- تجاهل dependencies محليًا.
- أوامر untrack آمنة موثقة:
```bash
git rm -r --cached admin-dashboard/node_modules
git commit -m "chore(git): stop tracking admin-dashboard/node_modules"
```

### 4. Performance Impact | أثر الأداء
- تسريع `git status` و`git diff`.
- تحسين indexing في IDE.

### 5. Risk | مستوى المخاطرة
`Low`

---

## Step 7 — Backend Route/App Cleanup

### 1. Explanation | شرح التغيير
تم تنظيف التكرارات داخل `backend/main.py`:
- توحيد `FastAPI` app initialization إلى تعريف واحد.
- إزالة تكرار decorator في `/admin/orders/export`.
- إزالة duplicate routes:
  - `/admin/forum/posts`
  - `/admin/forum/posts/{post_id}`
- إزالة duplicate إضافي مكتشف أثناء التنفيذ:
  - `POST /me/avatar`

### 2. Before | قبل
- أكثر من تعريف `app`.
- نفس method+path مسجل أكثر من مرة.

### 3. After | بعد
- route registration موحد بدون تكرارات method+path.
- نسخة canonical واحدة لكل endpoint.

### 4. Performance Impact | أثر الأداء
- منع override ambiguity.
- صيانة أسهل وسلوك routing أوضح.

### 5. Risk | مستوى المخاطرة
`Medium-Low`  
السبب: تغييرات في ترتيب/تكرار التسجيل، لكن تم الاحتفاظ بالنسخ canonical المستخدمة فعليًا.

---

## 3) Validation Snapshot | ملخص التحقق

### Arabic
- `dart analyze` تم تشغيله على ملفات Flutter المعدلة الرئيسية.
- `py -3 -m py_compile backend/main.py` نجح بعد تنظيف backend.
- تم التحقق من عدم وجود method+path duplicates في FastAPI routes.

### English
- `dart analyze` was run on the main modified Flutter files.
- `py -3 -m py_compile backend/main.py` passed after backend cleanup.
- FastAPI method+path duplicate checks were validated.

---

## 4) Final Outcome | النتيجة النهائية

### Arabic
تم تنفيذ التحسينات الأعلى عائدًا فعليًا: pagination + تقليل polling + تضييق rebuilds + تنظيف التكرارات.  
المنظومة أصبحت جاهزة بشكل أفضل للتوسع مع ضغط بيانات ومستخدمين أكبر.

### English
The highest-ROI optimizations were fully implemented: pagination, reduced polling, narrower rebuilds, and route/repo cleanup.  
The system is now better prepared for scale under higher data and user load.

