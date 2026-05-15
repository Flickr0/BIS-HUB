# PROJECT_CONTEXT

## Project Identity
- Name: `bis_alazhar` (App title: `BIS HUB`)
- Type: Flutter mobile/web app for student services
- Primary language: Dart
- Backend integration: REST API (FastAPI backend exists in `backend/`)
- Base API URL: `https://youssef3254-flicker-api.hf.space`

## Product Scope
- Student authentication and profile management
- Study materials browsing by year/term/subject
- Notes browsing and ordering
- Forum system (subs/groups, posts, comments, likes, members, admin actions)
- Notifications inbox
- AI assistant chat for academic help

## Tech Stack
- Flutter (Material, dark theme)
- State management: `provider`
- Networking: `dio`
- Local storage/cache: `hive`, `hive_flutter`
- Token/session storage: `shared_preferences`
- Rich text rendering in assistant: `flutter_markdown`
- Extra UI/UX packages: `font_awesome_flutter`, `google_fonts`, `url_launcher`
- Media upload helpers: `image_picker`, `image_cropper`

## Runtime Bootstrap
- Entry point: `lib/main.dart`
- Initializes Hive and opens boxes:
- `schedule_cache_box`
- `forum_cache_box`
- `notifications_cache_box`
- `notes_cache_box`
- `profile_cache_box`
- Preloads providers/controllers:
- `ForumSubsController`
- `NotificationsController`
- `NotesController`
- `ProfileController`
- App bootstrap route logic:
- If token exists -> `HomeScreen`
- Else -> `LoginScreen`

## High-Level Architecture
- `app/`: cross-cutting UI theme, shared widgets, responsive utilities
- `core/api/`: API client + endpoint constants
- `core/storage/`: local token and small persistent app state
- `core/features/*`: feature-driven modules (screens + controllers + repositories)
- `core/utils/`: shared input validation/util helpers

## Directory Map (Feature-Oriented)
- `lib/app/utils`: responsive/layout helpers
- `lib/app/widgets`: reusable visual components
- `lib/core/api`: `api_client.dart`, `endpoints.dart`
- `lib/core/features/assistant`: assistant UI + AI service
- `lib/core/features/auth`: login/register/auth API
- `lib/core/features/forum`: forum UI, controllers, repositories, caches
- `lib/core/features/home`: dashboard/home navigation
- `lib/core/features/notes`: notes listing/order + controller
- `lib/core/features/notifications`: inbox + controller
- `lib/core/features/profile`: profile/public profile/edit profile + controller
- `lib/core/features/study`: schedule/years/terms/subjects/files + repositories
- `lib/core/storage`: token/local user state
- `lib/core/utils`: validators and utility functions

## API Layer
- Endpoints are centralized in `lib/core/api/endpoints.dart`
- Dio client is centralized in `lib/core/api/api_client.dart`
- Auth header injection:
- Reads cached token first (`TokenStorage.peekToken()`)
- Falls back to async token read (`TokenStorage.getToken()`)
- Core endpoint groups:
- Auth: `/auth/register`, `/auth/login`, `/auth/me`
- Study: `/study/subjects`, `/study/files`
- Notes: `/notes`, `/notes/order`
- Forum: `/forum/subs`, `/forum/posts`, `/forum/comments`, `/forum/upvote`, `/forum/join`, `/forum/leave`, `/forum/members`
- Notifications: `/notifications`, `/notifications/read`

## Feature Details

### Assistant
- UI: `lib/core/features/assistant/assistant_chat_screen.dart`
- Service: `lib/core/features/assistant/services/assistant_api_service.dart`
- Provider model: local stateful chat + in-memory session cache
- Response mode: streaming tokens + markdown rendering
- AI backend: HuggingFace Router (`/v1/chat/completions`)
- Model constant: `Qwen/Qwen2.5-7B-Instruct:together`
- Prompt policy is centralized in `Endpoints.hfSystemPrompt`

### Auth
- API wrapper: `lib/core/features/auth/auth_api.dart`
- Screens: `login_screen.dart`, `register_screen.dart`
- Stores token/university id in `TokenStorage`
- Auto-redirect to `HomeScreen` on valid token

### Home
- Main shell: `lib/core/features/home/home_screen.dart`
- Quick access cards to study, assistant, forum
- Loads schedule snapshots + user meta + unread notifications

### Forum
- Subs screen: `forum_subs_screen.dart`
- Posts screen: `forum_posts_screen.dart`
- Post details/comments: `post_details_screen.dart`
- API wrapper: `forum_api.dart`
- State layer: `controllers/forum_subs_controller.dart`
- Persistence layer:
- `repositories/forum_subs_repository_impl.dart`
- `repositories/forum_posts_repository_impl.dart`
- `repositories/forum_post_details_cache_repository.dart`
- Cache keys (Hive `forum_cache_box`):
- `forum_subs:list`
- `forum_posts:first:<sub_id>`
- `forum_post_details:<post_id>`

### Study
- Navigation flow:
- `years_screen.dart` -> `terms_screen.dart` -> `subjects_screen.dart` -> `files_screen.dart`
- Schedule screen: `schedule_screen.dart`
- Data/repository split:
- `data_sources/schedule_local_data_source.dart`
- `data_sources/schedule_remote_data_source.dart`
- `repositories/schedule_repository_impl.dart`

### Profile
- My profile: `profile_screen.dart`
- Edit profile: `edit_profile_screen.dart`
- Public profile: `public_user_profile_screen.dart`
- API wrapper: `profile_api.dart`
- Controller: `controllers/profile_controller.dart`

### Notes
- List/details/order flow:
- `notes_list_screen.dart`
- `note_details_screen.dart`
- `order_note_screen.dart`
- Controller: `controllers/notes_controller.dart`

### Notifications
- Screen: `notifications_screen.dart`
- API wrapper: `notifications_api.dart`
- Controller: `controllers/notifications_controller.dart`

## Caching and Offline Strategy
- Hive-first hydration for major feature lists
- Background sync pattern in controllers/repositories
- Manual refresh support in key screens
- Token cached in memory + persisted in `shared_preferences`

## Navigation and UX Patterns
- Material dark theme (`AppTheme.dark()`)
- Home acts as central hub with bottom docking
- Feature screens are mostly independent routes from Home
- Forum and assistant are optimized with preload/cache hooks

## Important Operational Notes
- Assistant token is currently read from `--dart-define=HF_TOKEN` with fallback default in code
- Endpoint constants and AI prompt are hardcoded in `endpoints.dart`
- Backend repository is present in `backend/` and tightly coupled to current endpoint contract

## Local Development Commands
- Install deps: `flutter pub get`
- Run app: `flutter run`
- Run on specific device: `flutter run -d <device_id>`
- Analyze: `dart analyze`
- Tests: `flutter test`

## Current Test Surface
- Existing test file: `test/widget_test.dart`
- No broad integration/API test suite yet

## Context for Future AI Agents
- Prefer feature-local changes under `lib/core/features/<feature>`
- Keep endpoint changes synchronized between `endpoints.dart`, API wrappers, and backend
- Preserve cache contracts when altering forum/study/profile flows
- Avoid breaking token injection behavior in `ApiClient`

