# خطة إضافة الفرقة والشعبة عند التسجيل + ربطها بالجدول

## 1. ملخص المشكلة

حاليا:
- المستخدم بيسجل بـ: username, college, name, password, email, phone فقط
- مفيش حقل **الفرقة (study_year)** — السنة الدراسية (1/2/3/4)
- مفيش حقل **الشعبة (study_group)** — A/B/C/D
- الجدول الدراسي: المستخدم بيدخل يختار اليوم وGROUP يدوي كل مرة
- المواد الدراسية (subjects/files): مش متفلترة بالكلية ولا بالسنة

المطلوب:
- المستخدم يختار الفرقة والشعبة أثناء التسجيل
- البيانات تتحفظ في الداتابيز
- الجدول يظهر تلقائي بناءً على الفرقة والشعبة المخزنة للمستخدم
- الداش بورد يقدر يدير الحجات دي

---

## 2. التغييرات المطلوبة — تفصيلًا

### 2.1. الداتابيز (Backend — models.py)

**أضف عمودين لجدول `users`:**

```python
# في models.py — داخل class User
study_year = Column(Integer, nullable=True, default=1)   # 1, 2, 3, 4
study_group = Column(String, nullable=True, default="A")  # A, B, C, D
```

**كود SQL للـ migration (لـ PostgreSQL و SQLite):**

تشغيل `python run_migrations.py` بعد إضافة الـ columns.

او يدويًا:

**PostgreSQL:**
```sql
ALTER TABLE users ADD COLUMN IF NOT EXISTS study_year INTEGER DEFAULT 1;
ALTER TABLE users ADD COLUMN IF NOT EXISTS study_group TEXT DEFAULT 'A';
```

**SQLite:**
```sql
ALTER TABLE users ADD COLUMN study_year INTEGER DEFAULT 1;
ALTER TABLE users ADD COLUMN study_group TEXT DEFAULT 'A';
```

### 2.2. تعديل `RegisterRequest` و `GoogleRegisterRequest` (main.py)

إضافة `study_year` و `study_group` كـ حقول اختيارية (أثناء إنشاء الحساب):

```python
class RegisterRequest(BaseModel):
    university_id: str = Field(..., min_length=3)
    college: str = Field(..., min_length=2)
    study_year: int = Field(1, ge=1, le=4)     # 🆕
    study_group: str = Field("A", pattern="^[A-D]$")  # 🆕
    name: str = Field(..., min_length=2)
    avatar: str = Field("male", pattern="^(male|female)$")
    password: str = Field(..., min_length=6)
    email: Optional[str] = None
    phone: Optional[str] = None
    hide_private_info: Optional[bool] = None
```

نفس الشيء لـ `GoogleRegisterRequest`:
```python
class GoogleRegisterRequest(BaseModel):
    id_token: str
    university_id: str
    college: str
    study_year: int = Field(1, ge=1, le=4)     # 🆕
    study_group: str = Field("A", pattern="^[A-D]$")  # 🆕
    name: str
    avatar: str = "male"
    phone: Optional[str] = None
    hide_private_info: Optional[bool] = None
```

### 2.3. تعديل route `/auth/register` في main.py

عند إنشاء الـ User، ضيف الحقلين الجديدين:

```python
user = User(
    university_id=university_id,
    college=college,
    study_year=req.study_year,       # 🆕
    study_group=req.study_group.upper(),  # 🆕
    name=full_name,
    avatar=req.avatar,
    hashed_password=hashed,
    is_admin=False,
    email=email,
    phone=phone,
    hide_private_info=hide_private_info,
)
```

نفس الشيء في route `/auth/register-google`:
```python
user = User(
    university_id=university_id,
    college=normalize_college(req.college),
    study_year=req.study_year,              # 🆕
    study_group=req.study_group.upper(),    # 🆕
    name=normalize_full_name(req.name),
    avatar=req.avatar,
    email=email,
    phone=normalize_phone_optional(req.phone),
    hide_private_info=bool(req.hide_private_info),
    hashed_password="GOOGLE_AUTH",
    is_admin=False,
)
```

### 2.4. تعديل `/auth/me` و `/auth/login` لترجع study_year و study_group

في `/auth/login` (السطر ~1966):
```python
resp = JSONResponse(content={
    "access_token": token,
    "user": {
        "id": user.id,
        "university_id": user.university_id,
        "college": user_college,
        "college_label": COLLEGE_OPTIONS.get(...),
        "study_year": user.study_year,      # 🆕
        "study_group": user.study_group,    # 🆕
        "name": user.name,
        "avatar": user.avatar,
        "is_admin": user.is_admin,
        "is_owner": is_owner_user(user),
    }
})
```

نفس الشيء في `/auth/me` (~1998) و `/auth/check-google-user` (~1848).

### 2.5. إضافة API endpoint جديد: تحديث study_year و study_group من البروفايل

```python
# في main.py
class UpdateProfileRequest(BaseModel):
    full_name: Optional[str] = None
    phone: Optional[str] = None
    email: Optional[EmailStr] = None
    study_year: Optional[int] = Field(None, ge=1, le=4)      # 🆕
    study_group: Optional[str] = Field(None, pattern="^[A-D]$") # 🆕
    ...
```

### 2.6. Flutter — تعديل شاشة التسجيل (register_screen.dart)

**المطلوب إضافته في الفورم بعد اختيار الكلية وقبل الإيميل:**

```
1. Dropdown "الفرقة الدراسية" — values: 1, 2, 3, 4
2. Dropdown "الشعبة (Group)" — values: A, B, C, D
```

**المتغيرات الجديدة في `_RegisterScreenState`:**
```dart
int _studyYear = 1;
String _studyGroup = "A";
```

**فوق Dropdown الكلية (~السطر 536):**
```dart
const SizedBox(height: 12),
// --- 🆕 الفرقة ---
DropdownButtonFormField<int>(
  value: _studyYear,
  decoration: _inputDecoration("الفرقة الدراسية", icon: Icons.class_outlined),
  dropdownColor: colorScheme.surface,
  style: TextStyle(color: colorScheme.onSurface),
  items: [1, 2, 3, 4].map((year) => DropdownMenuItem<int>(
    value: year,
    child: Text("الفرقة $year"),
  )).toList(),
  onChanged: (v) => setState(() => _studyYear = v!),
  validator: (v) => v == null ? "اختر الفرقة" : null,
),
const SizedBox(height: 12),
// --- 🆕 الشعبة ---
DropdownButtonFormField<String>(
  value: _studyGroup,
  decoration: _inputDecoration("الشعبة (Group)", icon: Icons.group_outlined),
  dropdownColor: colorScheme.surface,
  style: TextStyle(color: colorScheme.onSurface),
  items: ["A", "B", "C", "D"].map((g) => DropdownMenuItem<String>(
    value: g,
    child: Text("Group $g"),
  )).toList(),
  onChanged: (v) => setState(() => _studyGroup = v!),
  validator: (v) => v == null ? "اختر الشعبة" : null,
),
```

**في دالة `_registerSafe()` (~السطر 300):**
```dart
await AuthApi.register(
  universityId: _usernameC.text.trim(),
  college: _college!,
  studyYear: _studyYear,      // 🆕
  studyGroup: _studyGroup,    // 🆕
  name: _nameC.text.trim(),
  avatar: _avatar,
  password: _passC.text,
  email: _emailC.text.trim(),
  phone: _mobileC.text.trim(),
  hidePrivateInfo: _hidePrivateInfo,
);
```

### 2.7. Flutter — تعديل `AuthApi.register()` و `AuthApi.registerGoogle()`

في `auth_api.dart`:

```dart
static Future<Map<String, dynamic>> register({
  required String universityId,
  required String college,
  required int studyYear,       // 🆕
  required String studyGroup,   // 🆕
  required String name,
  required String avatar,
  required String password,
  String? email,
  String? phone,
  bool? hidePrivateInfo,
}) async {
  final data = <String, dynamic>{
    "university_id": universityId,
    "college": college,
    "study_year": studyYear,      // 🆕
    "study_group": studyGroup,    // 🆕
    "name": name,
    "avatar": avatar,
    "password": password,
  };
  // ... باقي الكود زي ما هو
```

ونفس الشيء لـ `registerGoogle`:
```dart
static Future<Map<String, dynamic>> registerGoogle({
  required String idToken,
  required String universityId,
  required String college,
  required int studyYear,       // 🆕
  required String studyGroup,   // 🆕
  required String name,
  String? phone,
  bool? hidePrivateInfo,
  String avatar = "male",
}) async {
  final data = <String, dynamic>{
    "id_token": idToken,
    "university_id": universityId,
    "college": college,
    "study_year": studyYear,      // 🆕
    "study_group": studyGroup,    // 🆕
    "name": name,
    "avatar": avatar,
  };
```

### 2.8. Flutter — تعديل شاشة Onboarding (onboarding_screen.dart)

نفس إضافة 2 dropdowns (الفرقة + الشعبة) بعد اختيار الكلية.

```dart
// متغيرات جديدة
int _studyYear = 1;
String _studyGroup = "A";
```

### 2.9. Flutter — تعديل جدول المحاضرات (schedule_screen.dart)

**تغيير أساسي:** بدل ما المستخدم يختار GROUP يدوي، نجيب group من الـ Profile/TokenStorage.

**فكرة العمل:**
1. بعد تسجيل الدخول، نخزن `study_year` و `study_group` في `TokenStorage`
2. في `ScheduleScreen._initScopeAndLoad()`:
   - نجيب `study_group` من `TokenStorage`
   - نستخدمه كـ selected group بدل أول واحد في الـ list
   - لسه بنسمح للمستخدم يغير group لو عايز (زي ما هو دلوقتي)

**إضافة لـ TokenStorage:**
```dart
static const _studyGroupKey = "study_group";
static const _studyYearKey = "study_year";

static Future<void> saveStudyGroup(String group) async { ... }
static Future<String?> getStudyGroup() async { ... }
static Future<void> saveStudyYear(int year) async { ... }
static Future<int?> getStudyYear() async { ... }
```

**في ScheduleScreen (`_initScopeAndLoad`):**
بعد ما نجيب الـ availableGroups من الـ cache، نشوف لو المستخدم عنده `study_group` محفوظ، ولو هي موجودة في `_availableGroups`، نختارها تلقائي.

### 2.10. Flutter — تعديل البروفايل لعرض الفرقة والشعبة

في `profile_screen.dart`:
- بعد bio وقبل الهاتف، نضيف كارد يعرض:
  - "الفرقة الدراسية: 2"
  - "الشعبة: B"

في `edit_profile_screen.dart`:
- نضيف dropdowns لتعديل الفرقة والشعبة (اختياري — المستخدم يقدر يغيرهم)

### 2.11. Admin Dashboard — عرض study_year و study_group في صفحة Users

في `admin-dashboard/src/pages/Users.jsx`:
- إضافة عمودين: "Year" و "Group"
- في صفحة إضافة مستخدم يدوي، نضيف dropdowns للسنة والمجموعة

### 2.12. Admin Dashboard — تعديل Schedule page

في `admin-dashboard/src/pages/Schedule.jsx`:
- التأكد إن filtered schedule بياخد `college` في الاعتبار (الموجود فعلا)
- إضافة سنة دراسية لكل عنصر جدول (فكرة مستقبلية)

### 2.13. Subjects/files — إضافة فلتر بالكلية

حاليا الـ `StudyApi.getSubjects()` مبيفلترش بالكلية. نحتاج نضيف:
```dart
static Future<List<dynamic>> getSubjects({
  required int year,
  required int term,
  String? college,      // 🆕
}) async {
  final res = await ApiClient.dio.get(
    Endpoints.studySubjects,
    queryParameters: {
      "year": year,
      "term": term,
      if (college != null) "college": college,
    },
  );
```

وفي الباك اند، `/study/subjects` يضيف فلتر college اختياري.

---

## 3. ترتيب التنفيذ

### المرحلة 1 — الداتابيز + الباك اند (ضروري الأول)
1. إضافة `study_year` و `study_group` لجدول `users` في `models.py`
2. إضافة الحقول لـ `RegisterRequest` و `GoogleRegisterRequest`
3. تعديل route `/auth/register` و `/auth/register-google`
4. تعديل `/auth/me` و `/auth/login` و `/auth/check-google-user` لترجع الحقول الجديدة
5. تشغيل migration script أو SQL

### المرحلة 2 — Flutter: التسجيل والأونبوردنج
1. إضافة الـ 2 dropdowns في `register_screen.dart`
2. إضافة الـ 2 dropdowns في `onboarding_screen.dart`
3. تعديل `AuthApi.register()` و `AuthApi.registerGoogle()`
4. إضافة `saveStudyGroup()` و `saveStudyYear()` في `TokenStorage`

### المرحلة 3 — Flutter: الجدول والبروفايل
1. تعديل `schedule_screen.dart` لاستخدام group من `TokenStorage`
2. تعديل `profile_screen.dart` لعرض الفرقة والشعبة
3. تعديل `edit_profile_screen.dart` لتعديل الفرقة والشعبة

### المرحلة 4 — Flutter: المواد + Admin Dashboard
1. تعديل `StudyApi.getSubjects()` لفلتر بالكلية
2. تعديل صفحة Users في الداش بورد
3. اختبار شامل

---

## 4. ملاحظات مهمة

- **الـ study_year** يختلف عن year في جدول `study_subjects` — study_year هو سنة الطالب، study_subjects.year هو سنة المادة. المفروض الفلترة تكون: subjects.year == student.study_year
- **الـ study_group** (A/B/C/D) هو نفسه group الموجود في جدول `schedules` — فبالتالي الجدول هيتفلتر自动 بـ `schedule.group == student.study_group`
- **درع أمان:** لو المستخدم غير group من على شاشة الجدول، متحفظش التغيير في الـ TokenStorage تحت مفتاح `study_group` عشان لا تعمل override للقيمة الأصلية (خلينا القيمة الأصلية من البروفايل والاختيار المؤقت في الـ schedule group key المنفصل)
- **متوافق مع الإصدارات القديمة:** كل الحقول `nullable` — المستخدمين اللي لسه مسجلين من قبل مش هيتأثروا
