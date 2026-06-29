# توثيق نظام الجدول الدراسي (Schedule System) — السلوك الحالي بالكامل

> آخر تحديث: 25 يونيو 2026  
> المشروع: bis_alazhar2 (BIS HUB)

---

## الفهرس

1. [نظرة عامة على المعمارية](#1-نظرة-عامة-على-المعمارية)
2. [الداتابيز — جدول schedules](#2-الداتابيز--جدول-schedules)
3. [الداتابيز — جدول schedule_group_settings](#3-الداتابيز--جدول-schedule_group_settings)
4. [الباك اند — API Endpoints](#4-الباك-اند--api-endpoints)
5. [Flutter — Schedule Screen (شاشة الجدول)](#5-flutter--schedule-screen-شاشة-الجدول)
6. [Flutter — طبقة التخزين المحلي (Hive Cache)](#6-flutter--طبقة-التخزين-المحلي-hive-cache)
7. [Flutter — Home Screen Snapshot](#7-flutter--home-screen-snapshot)
8. [Admin Dashboard — Schedule Page](#8-admin-dashboard--schedule-page)
9. [Admin Dashboard — Admin Schedule Groups API](#9-admin-dashboard--admin-schedule-groups-api)
10. [سير البيانات بالكامل (Data Flow)](#10-سير-البيانات-بالكامل-data-flow)
11. [المفاتيح والثوابت](#11-المفاتيح-والثوابت)

---

## 1. نظرة عامة على المعمارية

النظام مبني على 3 طبقات:

```
┌─────────────────────────────────────────────────────────┐
│                    Flutter App                           │
│  ┌─────────────┐  ┌──────────────────┐  ┌────────────┐  │
│  │ Home Screen  │  │  Schedule Screen │  │   Cache    │  │
│  │  (snapshot)  │  │  (day selector)  │  │(Hive box)  │  │
│  └──────┬───────┘  └────────┬─────────┘  └─────┬──────┘  │
│         │                  │                   │          │
│  ┌──────┴──────────────────┴───────────────────┴──────┐  │
│  │              ScheduleRepositoryImpl                 │  │
│  │    (LocalDataSource + RemoteDataSource)             │  │
│  └──────────────────────┬─────────────────────────────┘  │
│                         │ HTTP /schedule/*               │
└─────────────────────────┼───────────────────────────────┘
                          │
┌─────────────────────────┼───────────────────────────────┐
│                FastAPI Backend                           │
│  ┌──────────────────────┴─────────────────────────────┐  │
│  │              /schedule Endpoints                    │  │
│  │   GET /schedule  |  POST /schedule  |  DELETE      │  │
│  │   GET /schedule/groups                             │  │
│  │   GET|POST /admin/schedule/groups                  │  │
│  └──────────────────────┬─────────────────────────────┘  │
│                         │ SQLAlchemy                     │
│  ┌──────────────────────┴─────────────────────────────┐  │
│  │           PostgreSQL / SQLite Database              │  │
│  │   ┌─────────────────────┐  ┌───────────────────┐   │  │
│  │   │ schedules           │  │ schedule_group_    │   │  │
│  │   │ (جدول المحاضرات)    │  │ settings          │   │  │
│  │   └─────────────────────┘  └───────────────────┘   │  │
│  └────────────────────────────────────────────────────┘  │
└─────────────────────────────────────────────────────────┘
                          │
┌─────────────────────────┼───────────────────────────────┐
│              Admin Dashboard (React)                     │
│  - Schedule.jsx: عرض + إضافة + حذف عناصر الجدول         │
│  - تفعيل/تعطيل Groups لكل كلية                          │
└─────────────────────────────────────────────────────────┘
```

---

## 2. الداتابيز — جدول schedules

**مكان الإنشاء:** يتم إنشاؤه تلقائيًا عن طريق `Base.metadata.create_all()` في database.py (SQLAlchemy ORM).  
**الـ migration:** في `run_migrations.py` دالة `migrate_schedules()` بتضيف عمود `college` لو مش موجود.

| العمود | النوع | القيود | الوصف |
|--------|-------|--------|--------|
| `id` | INTEGER | PK, AUTOINCREMENT | المعرف الفريد |
| `university_id` | TEXT | | معرف المستخدم اللي أضاف العنصر (admin) |
| `day` | TEXT | NOT NULL | اليوم: `sat`, `sun`, `mon`, `tue`, `wed`, `thu`, `fri` |
| `group` | TEXT | NOT NULL | الشعبة: `A`, `B`, `C`, `D` |
| `college` | TEXT | DEFAULT 'bis_cairo_boys' | الكلية (تمت إضافتها في migration لاحق) |
| `subject` | TEXT | NOT NULL | اسم المادة |
| `subject_code` | TEXT | | كود المادة (اختياري) |
| `start_time` | TEXT | NOT NULL | وقت البداية (مثال: `9.AM` أو `09:00`) |
| `end_time` | TEXT | NOT NULL | وقت النهاية (مثال: `11.AM` أو `11:00`) |
| `place` | TEXT | NOT NULL | المكان/القاعة |
| `type` | TEXT | DEFAULT 'lecture' | النوع: `lecture`, `lab`, `workshop` |

**SQL لإنشاء الجدول (PostgreSQL):**
```sql
CREATE TABLE schedules (
    id SERIAL PRIMARY KEY,
    university_id TEXT,
    day TEXT NOT NULL,
    "group" TEXT NOT NULL,
    college TEXT DEFAULT 'bis_cairo_boys',
    subject TEXT NOT NULL,
    subject_code TEXT,
    start_time TEXT NOT NULL,
    end_time TEXT NOT NULL,
    place TEXT NOT NULL,
    type TEXT DEFAULT 'lecture'
);
```

**SQLite:**
```sql
CREATE TABLE schedules (
    id INTEGER PRIMARY KEY AUTOINCREMENT,
    university_id TEXT,
    day TEXT NOT NULL,
    "group" TEXT NOT NULL,
    college TEXT DEFAULT 'bis_cairo_boys',
    subject TEXT NOT NULL,
    subject_code TEXT,
    start_time TEXT NOT NULL,
    end_time TEXT NOT NULL,
    place TEXT NOT NULL,
    type TEXT DEFAULT 'lecture'
);
```

---

## 3. الداتابيز — جدول schedule_group_settings

**الغرض:** التحكم في المجموعات (Groups) المفعلة لكل كلية — عشان الـ Admin يقدر يقرر مثلاً إن كلية القاهرة بنين يشتغل فيها Group A و B بس.

| العمود | النوع | القيود | الوصف |
|--------|-------|--------|--------|
| `id` | INTEGER | PK, AUTOINCREMENT | المعرف الفريد |
| `college` | TEXT | NOT NULL, UNIQUE(college, group) | الكلية |
| `group` | TEXT | NOT NULL, UNIQUE(college, group) | الشعبة (A/B/C/D) |
| `is_enabled` | BOOLEAN/INTEGER | NOT NULL DEFAULT FALSE | مفعلة ولا لأ |

**seed behavior (في `_seed_schedule_groups_for_college`):**
لما يتم استدعاء `get_enabled_schedule_groups()` لأول مرة لكلية معينة، والسيستم بيلاحظ إن مفيش سجلات في `schedule_group_settings` للكلية دي، بيعمل auto-seed لـ كل المجموعات الأربعة A, B, C, D كـ enabled.

**SQL (PostgreSQL):**
```sql
CREATE TABLE schedule_group_settings (
    id SERIAL PRIMARY KEY,
    college TEXT NOT NULL,
    "group" TEXT NOT NULL,
    is_enabled BOOLEAN NOT NULL DEFAULT FALSE,
    UNIQUE (college, "group")
);
CREATE INDEX idx_schedule_group_settings_college_group
    ON schedule_group_settings (college, "group");
```

---

## 4. الباك اند — API Endpoints

### 4.1. `GET /schedule`

جلب محاضرات جدول معين.

**Parameters:**
| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `day` | Query | ✅ | اليوم: sat/sun/mon/tue/wed/thu/fri |
| `group` | Query | ✅ | الشعبة: A/B/C/D |
| `college` | Query | ❌ | الكلية (اختياري، لو محددش يستخدم كلية المستخدم) |

**Auth:** مطلوب token (JWT Bearer)

**المنطق:**
1. `normalize_schedule_day(day)` — يتأكد إن اليوم صح
2. `normalize_schedule_group(group)` — يتأكد إن المجموعة صح
3. يحدد `college_key`:
   - لو المستخدم Owner أو Admin: يقدر يختار أي كلية (من الـ query)
   - لو مستخدم عادي: بيستخدم كلية المستخدم (`viewer_college`)
4. `get_enabled_schedule_groups()` — يتأكد إن المجموعة مفعلة للكلية دي
5. Query SQL:
```sql
SELECT id, day, "group", college, subject, subject_code, start_time, end_time, place, type
FROM schedules
WHERE LOWER(TRIM(day)) = :day
  AND UPPER(TRIM(COALESCE(NULLIF("group", ''), 'A'))) = :group
  AND LOWER(COALESCE(NULLIF(TRIM(college), ''), :college)) = :college
ORDER BY start_time
```
6. لو مفيش نتائج والـ user هو Admin/Owner و college محدد، بيعمل fallback search بدون فلتر college (للتغلب على الداتا القديمة)

**Response:**
```json
{
  "items": [
    {
      "id": 1,
      "day": "sat",
      "group": "A",
      "college": "bis_cairo_boys",
      "subject": "Database",
      "subject_code": "DB301",
      "start_time": "9.AM",
      "end_time": "11.AM",
      "place": "Hall 1",
      "type": "lecture"
    }
  ]
}
```

---

### 4.2. `GET /schedule/groups`

جلب المجموعات المفعلة للكلية.

**Parameters:**
| Parameter | Type | Required | Description |
|-----------|------|----------|-------------|
| `college` | Query | ❌ | الكلية (اختياري) |

**Auth:** مطلوب token

**المنطق:**
1. Owner/Admin: لو college محدد يستخدمه، لو لا يستخدم كلية المستخدم
2. مستخدم عادي: دايمًا كلية المستخدم

**Response:**
```json
{
  "college": "bis_cairo_boys",
  "college_label": "bis القاهرة بنين",
  "groups": ["A", "B", "C"],
  "all_groups": ["A", "B", "C", "D"]
}
```

---

### 4.3. `POST /schedule`

إضافة عنصر جدول جديد.

**Auth:** مطلوب Admin
**Body:**
```json
{
  "college": "bis_cairo_boys",
  "day": "sat",
  "group": "A",
  "subject": "Database",
  "subject_code": "DB301",
  "start_time": "9.AM",
  "end_time": "11.AM",
  "place": "Hall 1",
  "type": "lecture"
}
```

تالإضافة بتاخد `university_id` بتاع الـ admin كمُعرِّف لمن أضاف العنصر.

---

### 4.4. `DELETE /schedule/{id}`

حذف عنصر جدول.

**Auth:** مطلوب Admin

---

### 4.5. `GET /admin/schedule/groups`

جلب إعدادات المجموعات لكلية معينة (لوحة التحكم).

**Auth:** مطلوب Admin

---

### 4.6. `POST /admin/schedule/groups`

تحديث المجموعات المفعلة لكلية.

**Auth:** مطلوب Admin
**Body:**
```json
{
  "college": "bis_cairo_boys",
  "enabled_groups": ["A", "B"]
}
```

---

### 4.7. `GET /admin/schedule/stats`

إحصائيات الجدول (عدد العناصر لكل كلية/يوم/مجموعة).

**Auth:** مطلوب Admin

---

## 5. Flutter — Schedule Screen (شاشة الجدول)

**الملف:** `lib/core/features/study/schedule_screen.dart` (1263 سطر)

### 5.1. UI Components

**شريط اختيار الأيام (Day Selector):**
- Scroll أفقي بـ 7 أيام: sat → fri
- أيقونة دائرية تحت اليوم المحدد
- اللون يتغير للأساسي (accent) عند الاختيار

**شريط اختيار المجموعة (Group Selector):**
- Scroll أفقي يعرض المجموعات المتاحة فقط
- كل كارت بيعرض "Group" و الحرف (A/B/C/D)
- لون مميز للمجموعة المختارة
- بيجيب المجموعات من API `/schedule/groups`

**قائمة المحاضرات (Schedule List):**
- بطاقة لكل محاضرة تحتوي:
  - **كود المادة** أو **اسم المادة** (بحسب المتاح)
  - **نوع المحاضرة** (محاضرة / معمل / ورشة) مع أيقونة ولون مختلف
  - **الوقت** (من - إلى) بخط monospace LTR
  - **المكان** (chip مع أيقونة location)
- شريط زمني (timeline) على اليمين مع دائرة ملونة
- دائرة خضراء متوهجة إذا كانت المحاضرة **حالية (active)**
- RefreshIndicator للسحب للتحديث
- LinearProgressIndicator أثناء التحميل من API

**الفرق بين أنواع المحاضرات (Colors & Icons):**
| النوع | اللون | الأيقونة |
|-------|-------|----------|
| `lecture` | Cyan (`#2AD9FF`) | `account_balance_rounded` |
| `lab` | Purple (`#7B5CFF`) | `science_rounded` |
| `workshop` | Orange (`#FF8A3D`) | `handyman_rounded` |

### 5.2. تدفق العمل (State Flow)

```
initState()
    │
    ▼
_initScopeAndLoad()
    │
    ├── TokenStorage.getUniversityId() → _cacheScope
    │
    ├── _hydrateGroupsFromCache()
    │   ├── TokenStorage.getScheduleGroups(scope)
    │   └── TokenStorage.getScheduleGroup(scope)
    │
    ├── _load()
    │   ├── getCachedSchedule(scope, day, group) [Hive]
    │   ├── لو في cache → عرض فوري
    │   └── syncSchedule(token, scope, day, group) [API → Hive]
    │
    └── _refreshGroupsFromApi() (بعد الـ load)
        └── StudyApi.getScheduleGroups(token)
```

### 5.3. استراتيجية الـ Caching

1. **أول حاجة** تشوف الـ cache (Hive) وتعرضه فورًا
2. **في الخلفية** بتجيب البيانات من API
3. لو فيه تغيير بين الـ cache والـ API، تحدث الـ cache وعرض البيانات الجديدة
4. **TTL:** 6 ساعات (`ScheduleRepositoryImpl.cacheTtl`)

### 5.4. مفتاح الـ Cache

مفاتيح Hive معرفة في `ScheduleLocalDataSource`:
```
schedule:{scope}:{day}:{group}       → cache يوم معين
schedule_full:{scope}:{group}        → cache كامل الأسبوع
schedule_home_snapshot:{scope}:{group} → snapshot للـ Home
```

الـ `scope` بيكون:
- `guest` لو مفيش university_id
- قيمة `university_id` للمستخدم

---

## 6. Flutter — طبقة التخزين المحلي (Hive Cache)

### 6.1. ScheduleLocalDataSource

**الملف:** `lib/core/features/study/data_sources/schedule_local_data_source.dart`

- يستخدم Hive box: `schedule_cache_box`
- 3 أنواع من الـ cache:
  1. **Day schedule** — `schedule:{scope}:{day}:{group}`
  2. **Full week schedule** — `schedule_full:{scope}:{group}` (كل أيام الأسبوع)
  3. **Home snapshot** — `schedule_home_snapshot:{scope}:{group}` (ملخص الـ home)

### 6.2. ScheduleCacheEntry

**الملف:** `lib/core/features/study/models/schedule_cache_entry.dart`
```
{
  "updated_at": timestamp_ms,
  "items": [ScheduleItemModel, ...]
}
```

### 6.3. ScheduleItemModel

**الملف:** `lib/core/features/study/models/schedule_item_model.dart`

مجرد wrapper حول `Map<String, dynamic>` — بيمرر `raw` JSON زي ما هو بدون تحويل.

### 6.4. HomeScheduleSnapshotModel

**الملف:** `lib/core/features/study/models/home_schedule_snapshot_model.dart`
```
{
  "current_active_class": {محاضرة جارية},
  "next_upcoming_class": {المحاضرة القادمة},
  "remaining_today_classes": [باقي محاضرات اليوم]
}
```

### 6.5. ScheduleRepositoryImpl

**الملف:** `lib/core/features/study/repositories/schedule_repository_impl.dart` (877 سطر)

**المميزات:**
- **Diff-based sync:** بيعمل diff بين الـ cache القديم والـ API الجديد — بيعرف العناصر الـ (added/removed/updated)
- **Cache-before-network:** دايمًا يعرض cache أولًا
- **Home snapshot rebuild:** بيبني الـ `HomeScheduleSnapshotModel` تلقائيًا من الـ full schedule cache
- **Watch stream:** `watchHomeSnapshot()` — Stream يمكن الـ Home من الاستماع لأي تغيير في الـ snapshot

---

## 7. Flutter — Home Screen Snapshot

**الملف:** `lib/core/features/home/home_screen.dart`

الـ Home screen بيعرض **ملخص الجدول** (snapshot) بشكل منفصل:

1. في `initState()` بيستدعي `_loadHomeData()`
2. بينادي `_loadEnabledGroupsFromCache()` → يجيب المجموعات المتاحة من الـ SharedPreferences
3. بينادي `_refreshEnabledGroupsFromApi()` → يحدث المجموعات من الـ API
4. بعد كده بيستخدم `ScheduleRepositoryImpl` لـ:
   - `readHomeSnapshot()` — يقرأ snapshot من الـ cache
   - `syncHomeSnapshotIfNeeded()` — يحدث الـ snapshot لو قديم

**محتوى الـ Snapshot المعروض:**
- المحاضرة الحالية (current active class) — إن وجدت
- المحاضرة القادمة (next upcoming class)
- باقي محاضرات اليوم

---

## 8. Admin Dashboard — Schedule Page

**الملف:** `admin-dashboard/src/pages/Schedule.jsx`

### 8.1. Functionality

1. **اختيار الكلية** من dropdown (4 كليات)
2. **اختيار اليوم** من dropdown (7 أيام)
3. **اختيار المجموعة** من dropdown (A/B/C/D — فقط المجموعات المفعلة)
4. **جدول يعرض المحاضرات** للكلية/اليوم/المجموعة المختارة
5. **إضافة محاضرة جديدة** عبر فورم الـ inputs
6. **حذف محاضرة** بزر Delete لكل عنصر
7. **تفعيل/تعطيل المجموعات** لكل كلية:

```
[Group A ON] [Group B ON] [Group C OFF] [Group D OFF] [Save Activation]
```

### 8.2. تدفق العمل

```
useEffect → loadGroupSettings(college)  ← بتتغير الكلية
  ↓
getScheduleGroups(college) → setEnabledGroups + setGroupFlags
  ↓
useEffect → loadSchedule()  ← بتتغير day/group/college/groupsLoading
  ↓
getSchedule(day, group, college) → عرض النتائج في جدول
```

### 8.3. الـ API calls من الداش بورد:

| الدالة | الـ API |
|--------|---------|
| `getSchedule(day, group, college)` | `GET /schedule?day=...&group=...&college=...` |
| `addSchedule(data)` | `POST /schedule` |
| `deleteSchedule(id)` | `DELETE /schedule/{id}` |
| `getScheduleGroups(college)` | `GET /admin/schedule/groups?college=...` |
| `updateScheduleGroups({college, enabled_groups})` | `POST /admin/schedule/groups` |

---

## 9. Admin Dashboard — Admin Schedule Groups API

### `GET /admin/schedule/groups`

جلب المجموعات المفعلة لكلية (للـ Admin).

**Response:**
```json
{
  "college": "bis_cairo_boys",
  "college_label": "bis القاهرة بنين",
  "groups": ["A", "B", "C"],
  "all_groups": ["A", "B", "C", "D"]
}
```

### `POST /admin/schedule/groups`

تحديث المجموعات المفعلة لكلية (للـ Admin).

المنطق:
1. يأخذ `college` و `enabled_groups` (list)
2. يمر على كل المجموعات الأربعة A,B,C,D
3. يشغل `_set_schedule_group_enabled()` لكل منهم (enabled أو disabled)
4. لو المجموعة مش موجودة في `schedule_group_settings`، بيعملها INSERT
5. لو موجودة، يعملها UPDATE

---

## 10. سير البيانات بالكامل (Data Flow)

### 10.1. مستخدم بيفتح شاشة الجدول

```
1. ScheduleScreen.initState()
2.   └─ _initScopeAndLoad()
3.        ├─ TokenStorage.getUniversityId() → scope
4.        ├─ _hydrateGroupsFromCache()
5.        │    ├─ TokenStorage.getScheduleGroups(scope) → ["A","B","C"]
6.        │    └─ TokenStorage.getScheduleGroup(scope) → "A"
7.        │
8.        ├─ _load()
9.        │    ├─ ScheduleRepositoryImpl.getCachedSchedule(scope, "sat", "A")
10.       │    │    └─ ScheduleLocalDataSource.getDaySchedule()
11.       │    │         └─ Hive box.get("schedule:{scope}:sat:A")
12.       │    │
13.       │    ├─ [CACHE موجود] → عرض فوري للبيانات
14.       │    │
15.       │    ├─ ScheduleRepositoryImpl.syncSchedule(token, scope, "sat", "A")
16.       │    │    ├─ ScheduleRemoteDataSource.fetchDaySchedule(token, "sat", "A")
17.       │    │    │    └─ StudyApi.getSchedule(token, day:"sat", group:"A")
18.       │    │    │         └─ HTTP GET /schedule?day=sat&group=A
19.       │    │    │              └─ FastAPI: query → PostgreSQL/SQLite
20.       │    │    │
21.       │    │    ├─ _buildDiff(cachedItems, remoteItems)
22.       │    │    │    └─ يقارن العناصر: added/removed/updated
23.       │    │    │
24.       │    │    └─ لو فيه تغيير → scheduleLocalDataSource.saveDaySchedule()
25.       │    │         └─ Hive box.put("schedule:{scope}:sat:A", ...)
26.       │    │
27.       │    └─ [DATA جديدة] → تحديث العرض
28.       │
29.       └─ _refreshGroupsFromApi() [async]
30.            └─ StudyApi.getScheduleGroups(token)
31.                 └─ HTTP GET /schedule/groups
32.                      └─ get_enabled_schedule_groups(db, college_key)
33.                           └─ SELECT ... FROM schedule_group_settings
```

### 10.2. الـ Admin بيضيف محاضرة

```
1. Admin Dashboard → يملأ الفورم (college, day, group, subject, time, place, type)
2.   └─ addSchedule(payload)
3.        └─ HTTP POST /schedule
4.             └─ FastAPI:
5.                  ├─ normalize_schedule_day(day)
6.                  ├─ normalize_schedule_group(group)
7.                  ├─ normalize_college(college)
8.                  ├─ normalize_required_text(subject)
9.                  ├─ normalize_required_text(start_time)
10.                 ├─ normalize_required_text(end_time)
11.                 ├─ normalize_required_text(place)
12.                 ├─ SCHEDULE_TYPES check
13.                 ├─ get_enabled_schedule_groups(db, college) ✅
14.                 │
15.                 └─ INSERT INTO schedules (uid, day, group, college, subject, ...)
16.                      VALUES (:uid, :day, :group, :college, :subject, ...)
```

### 10.3. الـ Home Screen بيحسب Snapshot

```
1. HomeScreen.initState()
2.   └─ _loadHomeData()
3.        ├─ _loadSavedGroupForScope(scope)
4.        │    └─ TokenStorage.getScheduleGroup(scope) → "A"
5.        │
6.        ├─ _loadEnabledGroupsFromCache(scope)
7.        │    └─ TokenStorage.getScheduleGroups(scope) → ["A","B","C"]
8.        │
9.        ├─ ScheduleRepositoryImpl.readHomeSnapshot(scope, group)
10.       │    ├─ ScheduleLocalDataSource.getFullSchedule(scope, group)
11.       │    │    └─ Hive box.get("schedule_full:{scope}:A")
12.       │    │
13.       │    ├─ لو full schedule موجود → _buildHomeSnapshot()
14.       │    │    ├─ يفلتر محاضرات اليوم الحالي
15.       │    │    ├─ يحسب الـ active class (اللي بيدرسها دلوقتي)
16.       │    │    ├─ يحسب الـ next upcoming class
17.       │    │    └─ يحسب الـ remaining today classes
18.       │    │
19.       │    └─ لو مش موجود → يجرب الـ day cache بتاع النهارده
20.       │
21.       └─ ScheduleRepositoryImpl.syncHomeSnapshotIfNeeded(scope, group)
22.            └─ يعمل sync للـ full schedule لو قديم
```

---

## 11. المفاتيح والثوابت

### 11.1. الثوابت في الباك اند (`main.py`)

| الثابت | القيمة |
|--------|--------|
| `SCHEDULE_DAYS` | `{"sat", "sun", "mon", "tue", "wed", "thu", "fri"}` |
| `SCHEDULE_GROUPS` | `{"A", "B", "C", "D"}` |
| `SCHEDULE_GROUP_ORDER` | `["A", "B", "C", "D"]` |
| `SCHEDULE_TYPES` | `{"lecture", "lab", "workshop"}` |

### 11.2. أيام الأسبوع (الداتا سورس) في Flutter

```dart
const List<_DayOption> _kDayOptions = [
  _DayOption(key: "sat", label: "السبت"),
  _DayOption(key: "sun", label: "الأحد"),
  _DayOption(key: "mon", label: "الاثنين"),
  _DayOption(key: "tue", label: "الثلاثاء"),
  _DayOption(key: "wed", label: "الأربعاء"),
  _DayOption(key: "thu", label: "الخميس"),
  _DayOption(key: "fri", label: "الجمعة"),
];
```

### 11.3. ترتيب المجموعات في Flutter

```dart
const List<String> _kGroupOrder = ["A", "B", "C", "D"];
```

### 11.4. تصنيفات المحاضرات (type resolution)

في `schedule_screen.dart` (دالة `_resolveType`):

| القيمة الأصلية | الناتج |
|----------------|--------|
| تحتوي على "lab", "معمل", "مختبر" | `lab` |
| تحتوي على "workshop", "ورشة", "تدريب", "practice" | `workshop` |
| أي حاجة تانية | `lecture` |

### 11.5. مفاتيح الـ Cache في TokenStorage

| المفتاح | الاستخدام |
|---------|-----------|
| `schedule_group:{scope}` | آخر group اختاره المستخدم |
| `schedule_groups:{scope}` | المجموعات المتاحة (من API) |

### 11.6. مفاتيح Hive

| المفتاح في Hive | الوصف |
|-----------------|-------|
| `schedule:{scope}:{day}:{group}` | محاضرات يوم معين |
| `schedule_full:{scope}:{group}` | كل محاضرات الأسبوع |
| `schedule_home_snapshot:{scope}:{group}` | Snapshot للـ Home screen |

---

## 12. ملاحظات مهمة للـ Development المستقبلي

1. **مفيش ربط بين `study_year` (الفرقة) والجدول حاليًا** — الجدول بيفلتر بـ `college` و `day` و `group` بس
2. **مفيش ربط بين `study_subjects.year` والـ `schedule`** — الجدول مش بيستخدم subject.year
3. **الـ ScheduleRepositoryImpl معقد** — عنده 4 طرق مختلفة للـ sync (day/full/homeSnapshot) مع logic كتير للـ cache-before-network
4. **الـ Home screen عنده نسخة منفصلة من group logic** — عشان يحافظ على snapshot مستقل
5. **الوقت مخزّن كنص** (مثال: "9.AM" أو "09:00") — مش timestamp، و Flutter عنده logic معقد لقراءة صيغ الوقت المختلفة من الـ JSON
6. **كلية المستخدم (college)** بتتحط تلقائيًا في query الجدول لو المستخدم مش Admin — مفيش حاجة دلوقتي تخليه يغير الكلية من شاشة الجدول
