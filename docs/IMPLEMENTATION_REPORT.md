# Final Implementation Report — Study Year & Study Group Feature

## Summary
- **Feature**: Add `study_year` (1-4) and `study_group` (A-D) to user profiles, schedules, and subjects
- **Backward Compatibility**: ✅ 100% — existing users default to year=1, group=A
- **Database Changes**: 2 new columns in `users` + 1 new column in `schedules`

## Modified Files

### Backend (Python/FastAPI)
| File | Change |
|------|--------|
| `backend/models.py` | Added `User.study_year`, `User.study_group` columns. Updated `UpdateProfileRequest` with `study_year`, `study_group`. Updated `AddScheduleItemRequest` with `study_year`. |
| `backend/run_migrations.py` | Added migration for `users.study_year`, `users.study_group`, `schedules.study_year` |
| `backend/main.py` | Updated RegisterRequest, GoogleRegisterRequest, PublicProfileUpdateRequest. Updated register(), register_google(), login(), /me, check_google_user() responses. Updated GET /schedule and POST /schedule. Updated serialize_public_profile(). |

### Database Changes
| Table | Column | Type | Default |
|-------|--------|------|---------|
| `users` | `study_year` | INTEGER | 1 |
| `users` | `study_group` | TEXT | 'A' |
| `schedules` | `study_year` | INTEGER | 1 |

### Flutter (Dart)
| File | Change |
|------|--------|
| `lib/core/storage/token_storage.dart` | Added `saveStudyYear()`, `getStudyYear()`, `saveStudyGroup()`, `getStudyGroup()` |
| `lib/core/features/auth/auth_api.dart` | Added `studyYear`, `studyGroup` params to `register()` and `registerGoogle()` |
| `lib/core/features/study/study_api.dart` | Added `studyYear` param to `getSchedule()` |
| `lib/core/features/study/data_sources/schedule_remote_data_source.dart` | Added `studyYear` param to `fetchDaySchedule()`, `fetchFullSchedule()` |
| `lib/core/features/study/data_sources/schedule_local_data_source.dart` | Updated all cache keys to include `studyYear` |
| `lib/core/features/profile/profile_api.dart` | Added `studyYear`, `studyGroup` params to `updatePublicProfile()` |
| `lib/core/features/auth/login_screen.dart` | Save `study_year`/`study_group` from login + Google login responses |
| `lib/core/features/auth/onboarding_screen.dart` | Added `_studyYear`, `_studyGroup` state + dropdowns + save after registration |
| `lib/core/features/study/repositories/schedule_repository.dart` | Added `studyYear` param to all abstract methods |
| `lib/core/features/study/repositories/schedule_repository_impl.dart` | Added `studyYear` through all sync/cache methods |
| `lib/core/features/study/schedule_screen.dart` | Load stored studyGroup + studyYear, pass to repository |
| `lib/core/features/home/home_screen.dart` | Load stored studyGroup + studyYear for snapshot |
| `lib/core/features/auth/register_screen.dart` | Added study year + study group dropdowns |
| `lib/core/features/profile/profile_screen.dart` | Display study year + study group |
| `lib/core/features/profile/edit_profile_screen.dart` | Allow editing study year + study group |

### Admin Dashboard (React)
| File | Change |
|------|--------|
| `admin-dashboard/src/pages/Schedule.jsx` | Added study_year dropdown, year column in table, study_year in submit payload, study_year filter |
| `admin-dashboard/src/pages/Users.jsx` | Display college, study_year, and study_group columns in users table |
| `admin-dashboard/src/api/schedule.js` | Updated getSchedule() to accept and pass study_year param |

## API Changes
| Endpoint | Change |
|----------|--------|
| `POST /auth/register` | Accepts `study_year` (int), `study_group` (string) |
| `POST /auth/register-google` | Accepts `study_year` (int), `study_group` (string) |
| `POST /auth/login` | Response includes `study_year`, `study_group` in user object |
| `GET /auth/me` | Response includes `study_year`, `study_group` |
| `POST /auth/check-google-user` | Response includes `study_year`, `study_group` in user |
| `PATCH /me/public-profile` | Accepts `study_year`, `study_group` |
| `GET /schedule` | Accepts `study_year` query param, filters by it |
| `POST /schedule` | Accepts `study_year` in body, stores it |
| `GET /study/subjects` | No change needed (already filters by year) |

## Assumptions Made
1. **StudySubject.year** is the existing equivalent of `study_year` — no new column needed on subjects table
2. **StudySubject does not have a `college` column** — subjects are not college-filtered (out of scope per spec)
3. **Schedules table uses raw SQL** (not SQLAlchemy ORM) — changes made via raw SQL in main.py
4. **Existing users** get `study_year=1, study_group='A'` after migration
5. **Existing schedules** get `study_year=1` after migration
6. **Temporary group switch on schedule screen** uses existing `schedule_group:{scope}` key (not `study_group` key), preserving the original stored value
