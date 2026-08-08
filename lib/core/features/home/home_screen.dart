import "dart:async";
import "dart:ui";
import "package:bis_alazhar/app/theme_tokens.dart";
import "package:bis_alazhar/core/constants/app_strings.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/user_avatar.dart";
import "package:bis_alazhar/app/widgets/appearance_sheet.dart";
import "package:bis_alazhar/core/api/api_client.dart";
import "package:bis_alazhar/core/features/notifications/controllers/notifications_controller.dart";
import "package:bis_alazhar/core/features/notes/controllers/notes_controller.dart";
import "package:bis_alazhar/core/features/profile/controllers/profile_controller.dart";
import "package:bis_alazhar/core/storage/token_storage.dart";
import "package:dio/dio.dart";
import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:google_sign_in/google_sign_in.dart";
import "package:provider/provider.dart";
import "../auth/auth_api.dart";
import "../auth/login_screen.dart";
import "../forum/forum_api.dart";
import "../forum/controllers/forum_subs_controller.dart";
import "../profile/profile_api.dart";
import "../../api/endpoints.dart";
import "../study/repositories/schedule_repository_impl.dart";
import "../study/study_api.dart";
import "../admin/admin_dashboard_screen.dart" deferred as admin_dashboard;
import "../assistant/assistant_chat_screen.dart" deferred as assistant;
import "../forum/forum_subs_screen.dart" deferred as forum_subs;
import "../gpa_calculator/gpa_calc.dart" deferred as gpa;
import "../notifications/notifications_screen.dart" deferred as notifications;
import "../profile/profile_screen.dart" deferred as profile_screen;
import "../study/schedule_screen.dart" deferred as schedule;
import "../study/years_screen.dart" deferred as years;
import 'widgets/premium_bottom_nav.dart';
import 'widgets/action_card.dart';
import 'widgets/deferred_page.dart';
import 'widgets/schedule_card.dart';
import 'widgets/schedule_page_dots.dart';
import 'widgets/home_helpers.dart';
import 'widgets/animated_theme_button.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScheduleViewState {
  const _HomeScheduleViewState({
    this.cards = const [],
    this.loading = true,
    this.error,
  });

  final List<Map<String, dynamic>> cards;
  final bool loading;
  final String? error;

  _HomeScheduleViewState copyWith({
    List<Map<String, dynamic>>? cards,
    bool? loading,
    String? error,
    bool keepError = false,
  }) {
    return _HomeScheduleViewState(
      cards: cards ?? this.cards,
      loading: loading ?? this.loading,
      error: keepError ? this.error : error,
    );
  }
}

class _CachedScheduleState {
  const _CachedScheduleState({required this.cards, required this.hasCache});

  final List<Map<String, dynamic>> cards;
  final bool hasCache;
}

class _HomeScreenState extends State<HomeScreen> {
  int _bottomIndex = 0;
  static const List<String> _groupOrder = ["A", "B", "C", "D"];

  final PageController _pageController = PageController(viewportFraction: 0.9);
  final ScheduleRepositoryImpl _scheduleRepository = ScheduleRepositoryImpl();
  final ProfileApi _profileApi = ProfileApi(ApiClient.dio);
  final ValueNotifier<_HomeScheduleViewState> _scheduleState = ValueNotifier(
    const _HomeScheduleViewState(loading: true),
  );
  final ValueNotifier<int> _activePage = ValueNotifier(0);
  bool _loading = true;
  String? _token;
  String _scheduleScope = "guest";
  Map<String, dynamic>? _me;
  int _unreadCount = 0;
  List<String> _availableGroups = const ["A"];
  String _selectedGroup = "A";
  int _studyYear = 1;

  List<Map<String, dynamic>> get _scheduleItems => _scheduleState.value.cards;

  void _setActivePage(int nextPage) {
    if (_activePage.value == nextPage) return;
    _activePage.value = nextPage;
  }

  void _updateScheduleState({
    List<Map<String, dynamic>>? cards,
    bool? loading,
    String? error,
    bool keepError = false,
  }) {
    _scheduleState.value = _scheduleState.value.copyWith(
      cards: cards,
      loading: loading,
      error: error,
      keepError: keepError,
    );
  }

  String _normalizeGroup(String? raw) {
    final normalized = (raw ?? "").trim().toUpperCase();
    if (_availableGroups.contains(normalized)) return normalized;
    if (_availableGroups.isNotEmpty) return _availableGroups.first;
    return "A";
  }

  List<String> _normalizeGroupsFromApi(List<String> rawGroups) {
    final seen = <String>{};
    final ordered = <String>[];
    for (final group in _groupOrder) {
      if (rawGroups.contains(group) && seen.add(group)) {
        ordered.add(group);
      }
    }
    if (ordered.isEmpty) return const ["A"];
    return ordered;
  }

  Future<void> _loadEnabledGroupsFromCache(String scope) async {
    final cached = await TokenStorage.getScheduleGroups(scope: scope);
    if (cached == null || cached.isEmpty) return;
    final normalized = _normalizeGroupsFromApi(cached);
    if (!mounted) return;
    setState(() {
      _availableGroups = normalized;
      _selectedGroup = _normalizeGroup(_selectedGroup);
    });
  }

  Future<bool> _refreshEnabledGroupsFromApi({
    required String token,
    required String scope,
  }) async {
    try {
      final groups = await StudyApi.getScheduleGroups(token);
      final normalized = _normalizeGroupsFromApi(groups);
      final currentGroup = _selectedGroup;
      final groupStillValid = normalized.contains(currentGroup);
      if (!mounted) return false;
      setState(() {
        _availableGroups = normalized;
        if (!groupStillValid) {
          _selectedGroup = normalized.first;
        }
      });
      await TokenStorage.saveScheduleGroups(scope: scope, groups: normalized);
      if (!groupStillValid) {
        await TokenStorage.saveScheduleGroup(scope: scope, group: normalized.first);
      }
      return !groupStillValid;
    } catch (_) {
      return false;
    }
  }

  Future<void> _loadSavedGroupForScope(String scope) async {
    final stored = await TokenStorage.getScheduleGroup(scope: scope);
    if (stored != null) {
      _selectedGroup = _normalizeGroup(stored);
    } else {
      // First launch — use the user's registered group from login
      final userGroup = await TokenStorage.getStudyGroup();
      if (userGroup != null) {
        _selectedGroup = _normalizeGroup(userGroup);
      } else {
        _selectedGroup = _normalizeGroup(null);
      }
    }
  }

  @override
  void initState() {
    super.initState();
    _loadHomeData();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<ForumSubsController>().ensureLoaded());
    });
    // Preload the frequently-opened screen libraries in the background so
    // the first navigation to them opens instantly (prefetch pattern).
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(notifications.loadLibrary());
      unawaited(schedule.loadLibrary());
      unawaited(profile_screen.loadLibrary());
      unawaited(forum_subs.loadLibrary());
      unawaited(assistant.loadLibrary());
      unawaited(years.loadLibrary());
    });
    // RESPONSIVE DEBUG — prints once when HomeScreen opens
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final size = MediaQuery.sizeOf(context);
      final pad = MediaQuery.paddingOf(context);
      final viewPad = MediaQuery.viewPaddingOf(context);
      final dpr = MediaQuery.devicePixelRatioOf(context);
      final textScale = MediaQuery.textScalerOf(context).scale(1.0);

      debugPrint("");
      debugPrint("=== RESPONSIVE DEBUG ===");
      debugPrint("platform: ${defaultTargetPlatform}");
      debugPrint("screen logical width: ${size.width}");
      debugPrint("screen logical height: ${size.height}");
      debugPrint("devicePixelRatio: $dpr");
      debugPrint("text scale: $textScale");
      debugPrint("padding top: ${pad.top}");
      debugPrint("padding bottom: ${pad.bottom}");
      debugPrint("viewPadding top: ${viewPad.top}");
      debugPrint("viewPadding bottom: ${viewPad.bottom}");
      debugPrint("shortestSide: ${size.shortestSide}");

      debugPrint("active AppResponsive file: lib/core/utils/app_responsive.dart");

      final rawScale = size.width / 390.0;
      debugPrint("raw width scale: $rawScale");

      // Check kIsWeb path vs mobile path
      debugPrint("kIsWeb: $kIsWeb");
      if (kIsWeb) {
        final webScale = size.width > 600 ? 0.82 : rawScale.clamp(0.82, 1.0);
        debugPrint("final global scale (web): $webScale");
      } else {
        final mobScale = rawScale.clamp(0.82, 1.0);
        debugPrint("final global scale (mobile): $mobScale");
      }

      // font() deviceScale
      final ss = size.shortestSide;
      double deviceScale;
      if (kIsWeb) {
        deviceScale = ss <= 320 ? 0.88 : ss <= 360 ? 0.92 : ss <= 390 ? 0.96 : 1.0;
      } else {
        deviceScale = ss <= 320 ? 0.82 : ss <= 360 ? 0.86 : ss <= 390 ? 0.90 : 0.92;
      }
      debugPrint("font() deviceScale (shortestSide=$ss): $deviceScale");

      debugPrint("");
      debugPrint("rs(8)  = ${context.rs(8)}");
      debugPrint("rs(16) = ${context.rs(16)}");
      debugPrint("rs(20) = ${context.rs(20)}");
      debugPrint("rs(70) = ${context.rs(70)}");
      debugPrint("sp(12) = ${context.sp(12)}");
      debugPrint("sp(16) = ${context.sp(16)}");

      debugPrint("");
      debugPrint("=== RESPONSIVE DEBUG END ===");
      debugPrint("");
    });
  }

  @override
  void dispose() {
    _activePage.dispose();
    _scheduleState.dispose();
    _pageController.dispose();
    super.dispose();
  }

  Future<void> _loadHomeData() async {
    final savedYear = await TokenStorage.getStudyYear();
    if (savedYear != null) {
      _studyYear = savedYear;
    }

    if (!mounted) return;

    // === Phase 1: Show cached data IMMEDIATELY ===
    // Resolve scope using cached data only — no network
    var scope = _scheduleScope.isNotEmpty ? _scheduleScope : "guest";
    await _loadEnabledGroupsFromCache(scope);
    await _loadSavedGroupForScope(scope);

    List<Map<String, dynamic>> cachedCards = const [];
    bool hasCachedSnapshot = false;
    try {
      final cachedState = await _readTodayScheduleFromCache(
        scope: scope,
        group: _selectedGroup,
      );
      cachedCards = cachedState.cards;
      hasCachedSnapshot = cachedState.hasCache;
    } catch (_) {}

    if (!mounted) return;
    setState(() {
      _loading = false;
    });
    _updateScheduleState(
      cards: cachedCards,
      loading: false,
      error: null,
    );

    // === Phase 2: Network sync in background ===
    final token = await _resolveBackendToken();
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      return;
    }

    Map<String, dynamic>? me;
    int unread = 0;
    scope = await _resolveScheduleScope(token: token, me: null);
    await _loadEnabledGroupsFromCache(scope);
    await _loadSavedGroupForScope(scope);

    try {
      me = await ProfileApi(ApiClient.dio).getMe(token: token);
      // Use the user's actual group from their profile if available
      if (me != null && me["study_group"] is String) {
        final profileGroup = (me["study_group"] as String).trim().toUpperCase();
        if (_availableGroups.contains(profileGroup) && profileGroup != _selectedGroup) {
          _selectedGroup = profileGroup;
          unawaited(TokenStorage.saveScheduleGroup(scope: scope, group: profileGroup));
          // Reload schedule cards with the correct group
          unawaited(_loadScheduleForGroupDay(showErrorIfEmpty: false));
        }
      }
    } catch (_) {}
    try {
      final resolvedWithUser = await _resolveScheduleScope(
        token: token,
        me: me,
      );
      if (resolvedWithUser != scope) {
        scope = resolvedWithUser;
        await _loadEnabledGroupsFromCache(scope);
        await _loadSavedGroupForScope(scope);
        final secondCachedState = await _readTodayScheduleFromCache(
          scope: scope,
          group: _selectedGroup,
        );
        if (secondCachedState.hasCache) {
          if (!mounted) return;
          cachedCards = secondCachedState.cards;
          hasCachedSnapshot = true;
          _updateScheduleState(
            cards: cachedCards,
            loading: false,
            error: null,
          );
        }
      }
    } catch (_) {}

    if (!mounted) return;
    unread = context.read<NotificationsController>().unreadCount;
    unawaited(context.read<NotificationsController>().ensureLoaded());

    if (!mounted) return;
    setState(() {
      _token = token;
      _me = me;
      _scheduleScope = scope;
      _unreadCount = unread;
      if (_activePage.value >= cachedCards.length) {
        _setActivePage(0);
      }
    });
    unawaited(
      TokenStorage.saveScheduleGroup(scope: scope, group: _selectedGroup),
    );
    unawaited(
      _refreshEnabledGroupsFromApi(token: token, scope: scope).then((changed) async {
        if (!hasCachedSnapshot) {
          if (changed) {
            await _loadScheduleForGroupDay(showErrorIfEmpty: false);
          } else {
            const forceRefresh = false;
            try {
              final syncResult = await _scheduleRepository.syncHomeSnapshotIfNeeded(
                token: token,
                scope: _scheduleScope,
                studyYear: _studyYear,
                group: _selectedGroup,
                forceRefresh: forceRefresh,
              );
              if (!mounted) return;
              final syncCards = syncResult.snapshot.cards;
              if (syncCards.isNotEmpty) {
                _updateScheduleState(cards: syncCards, loading: false, error: null);
              } else {
                await _loadScheduleForGroupDay(showErrorIfEmpty: false);
              }
            } catch (_) {
              if (!mounted) return;
              _updateScheduleState(loading: false);
              await _loadScheduleForGroupDay(showErrorIfEmpty: false);
            }
          }
        } else {
          if (changed) {
            unawaited(_loadScheduleForGroupDay(showErrorIfEmpty: false));
          } else {
            unawaited(
              _syncScheduleCardInBackground(
                token: token,
                scope: scope,
                group: _selectedGroup,
                showErrorIfEmpty: false,
              ),
            );
          }
        }
      }).catchError((_) {
        if (!mounted) return;
        _updateScheduleState(loading: false);
        _loadScheduleForGroupDay(showErrorIfEmpty: false);
      }),
    );
  }

  Future<String?> _resolveBackendToken({bool forceRefresh = false}) async {
    final storedToken = forceRefresh ? null : await TokenStorage.getToken();
    if (storedToken != null && storedToken.isNotEmpty) {
      return storedToken;
    }

    final firebaseUser = FirebaseAuth.instance.currentUser;
    if (firebaseUser == null) return null;

    try {
      final firebaseIdToken = await firebaseUser.getIdToken(forceRefresh);
      if (firebaseIdToken == null || firebaseIdToken.isEmpty) return null;

      final result = await AuthApi.checkGoogleUser(idToken: firebaseIdToken);
      final backendToken = (result["access_token"] ?? "").toString();
      if (backendToken.isEmpty) return null;

      await TokenStorage.saveToken(backendToken);
      final user = result["user"];
      if (user is Map && user["university_id"] != null) {
        await TokenStorage.saveUniversityId(user["university_id"].toString());
      }
      return backendToken;
    } catch (e) {
      debugPrint("Backend token refresh failed: $e");
      return null;
    }
  }

  Future<void> _loadScheduleForGroupDay({bool showErrorIfEmpty = true}) async {
    final token = _token ?? await _resolveBackendToken();
    if (token == null || token.isEmpty) return;

    final scope = _scheduleScope.isEmpty ? "guest" : _scheduleScope;
    unawaited(
      TokenStorage.saveScheduleGroup(scope: scope, group: _selectedGroup),
    );
    var hasCachedSnapshot = false;

    try {
      final cachedState = await _readTodayScheduleFromCache(
        scope: scope,
        group: _selectedGroup,
      );
      final cachedCards = cachedState.cards;
      hasCachedSnapshot = cachedState.hasCache;
      if (!mounted) return;
      if (_pageController.hasClients) _pageController.jumpToPage(0);
      _setActivePage(0);
      _updateScheduleState(
        cards: cachedCards,
        loading: false,
        error: null,
      );
    } catch (_) {}

    if (!mounted) return;

    unawaited(
      _syncScheduleCardInBackground(
        token: token,
        scope: scope,
        group: _selectedGroup,
        showErrorIfEmpty: showErrorIfEmpty && !hasCachedSnapshot,
      ),
    );
  }

  Future<String> _resolveScheduleScope({
    required String token,
    Map<String, dynamic>? me,
  }) async {
    final localUniversityId =
        (await TokenStorage.getUniversityId())?.trim() ?? "";
    if (localUniversityId.isNotEmpty) return localUniversityId;

    final backendUniversityId = (me?["university_id"] ?? "").toString().trim();
    if (backendUniversityId.isNotEmpty) return backendUniversityId;

    final backendUserId = (me?["id"] ?? "").toString().trim();
    if (backendUserId.isNotEmpty) return backendUserId;

    return token.hashCode.toString();
  }

  String _todayDayKey() {
    switch (DateTime.now().weekday) {
      case DateTime.saturday:
        return "sat";
      case DateTime.sunday:
        return "sun";
      case DateTime.monday:
        return "mon";
      case DateTime.tuesday:
        return "tue";
      case DateTime.wednesday:
        return "wed";
      case DateTime.thursday:
        return "thu";
      case DateTime.friday:
        return "fri";
      default:
        return "sat";
    }
  }

  Future<_CachedScheduleState> _readTodayScheduleFromCache({
    required String scope,
    required String group,
  }) async {
    final day = _todayDayKey();
    var cached = await _scheduleRepository.getCachedSchedule(
      scope: scope,
      studyYear: _studyYear,
      day: day,
      group: group,
    );

    List<Map<String, dynamic>> cards = [];
    bool hasCache = cached != null;

    if (cached != null) {
      cards =
          cached.items
              .map((e) => e.toJson())
              .whereType<Map<String, dynamic>>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList();
    } else {
      final fullCached = await _scheduleRepository.getCachedFullSchedule(
        scope: scope,
        studyYear: _studyYear,
        group: group,
      );
      if (fullCached != null) {
        hasCache = true;
        cards =
            fullCached.items
                .map((e) => e.toJson())
                .whereType<Map<String, dynamic>>()
                .map((e) => Map<String, dynamic>.from(e))
                .where((item) {
                  final itemDay =
                      (item["_cache_day_key"] ?? item["day"] ?? "")
                          .toString()
                          .trim()
                          .toLowerCase();
                  return itemDay == day;
                })
                .toList();
      }
    }

    cards.sort(_scheduleSortComparator);
    return _CachedScheduleState(cards: cards, hasCache: hasCache);
  }

  Future<void> _syncScheduleCardInBackground({
    required String token,
    required String scope,
    required String group,
    required bool showErrorIfEmpty,
    bool forceRefresh = false,
  }) async {
    try {
      var result = await _scheduleRepository.syncSchedule(
        token: token,
        scope: scope,
        studyYear: _studyYear,
        day: _todayDayKey(),
        group: group,
      );
      if (!mounted) return;
      _applySyncedScheduleResult(result);
    } on DioException catch (e) {
      final status = e.response?.statusCode;
      if (status == 401 || status == 403) {
        final refreshedToken = await _resolveBackendToken(forceRefresh: true);
        if (!mounted) return;
        if (refreshedToken != null && refreshedToken.isNotEmpty) {
          try {
            final result = await _scheduleRepository.syncSchedule(
              token: refreshedToken,
              scope: scope,
              studyYear: _studyYear,
              day: _todayDayKey(),
              group: group,
            );
            if (!mounted) return;
            setState(() => _token = refreshedToken);
            _applySyncedScheduleResult(result);
            return;
          } catch (retryError) {
            debugPrint("Home schedule retry failed: $retryError");
          }
        }
      }
      if (!mounted) return;
      _handleScheduleSyncFailure(showErrorIfEmpty: showErrorIfEmpty);
    } catch (e) {
      debugPrint("Home schedule sync failed: $e");
      if (!mounted) return;
      _handleScheduleSyncFailure(showErrorIfEmpty: showErrorIfEmpty);
    }
  }

  void _applySyncedScheduleResult(dynamic result) {
      final nextCards = <Map<String, dynamic>>[];
      for (final e in (result.items as List)) {
        nextCards.add(Map<String, dynamic>.from(e.toJson()));
      }
      nextCards.sort(_scheduleSortComparator);
      if (nextCards.isNotEmpty) {
        if (_pageController.hasClients) _pageController.jumpToPage(0);
        if (_activePage.value != 0) {
          _setActivePage(0);
        }
      }
      _updateScheduleState(cards: nextCards, loading: false, error: null);
  }

  void _handleScheduleSyncFailure({required bool showErrorIfEmpty}) {
    // Silent failure — keep showing cached data
    if (!mounted) return;
    _updateScheduleState(
      loading: false,
      keepError: true,
    );
  }

  Future<T?> _pushDeferredPage<T>({
    required Future<void> Function() loadLibrary,
    required Widget Function() builder,
  }) {
    return Navigator.of(context).push<T>(
      MaterialPageRoute(
        builder: (_) => DeferredPage(
          loadLibrary: loadLibrary,
          builder: builder,
        ),
      ),
    );
  }

  void _openProfile() {
    HapticFeedback.lightImpact();
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => _buildProfileTab()));
  }

  void _openSchedule() {
    HapticFeedback.lightImpact();
    _pushDeferredPage(
      loadLibrary: schedule.loadLibrary,
      builder: () => schedule.ScheduleScreen(),
    ).then((_) {
      if (mounted) {
        Future.delayed(
          const Duration(milliseconds: 300),
          () => _loadHomeData(),
        );
      }
    });
  }

  void _openNotifications() {
    HapticFeedback.lightImpact();
    _pushDeferredPage(
      loadLibrary: notifications.loadLibrary,
      builder: () => notifications.NotificationsScreen(),
    );
  }

  Future<void> _logout() async {
    ForumApi.clearSubsCache();
    await context.read<NotesController>().clearAll().catchError((_) {});
    await context.read<NotificationsController>().clearAll().catchError((_) {});
    await context.read<ProfileController>().clearAll().catchError((_) {});

    try {
      await FirebaseAuth.instance.signOut();
    } catch (_) {}

    if (!kIsWeb) {
      try {
        await GoogleSignIn.instance.signOut();
      } catch (_) {}
    }

    try {
      await TokenStorage.clear();
    } catch (_) {}

    if (!mounted) return;
    Navigator.pushAndRemoveUntil(
      context,
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  String get _firstName {
    final raw =
        (_me?["full_name"] ??
            _me?["name"] ??
            _me?["username"] ??
            AppStrings.defaultStudentName)
            .toString()
            .trim();
    if (raw.isEmpty) return AppStrings.defaultStudentName;
    return raw.split(RegExp(r"\s+")).first;
  }

  String? _resolveAvatar(dynamic raw) {
    if (raw == null) return null;
    final s = raw.toString().trim();
    if (s.isEmpty || s == "male" || s == "female") return null;
    if (s.startsWith("http")) return s;
    return "${Endpoints.baseUrl}$s";
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: Stack(
        children: [
          Positioned.fill(
            child: IndexedStack(
              index: _bottomIndex,
              children: [
                _buildHomeTab(),
                DeferredPage(
                  loadLibrary: notifications.loadLibrary,
                  builder: () => notifications.NotificationsScreen(),
                ),
                DeferredPage(
                  loadLibrary: schedule.loadLibrary,
                  builder: () => schedule.ScheduleScreen(),
                ),
                _buildProfileTab(),
              ],
            ),
          ),
          _buildBottomDockWithFab(),
        ],
      ),
    );
  }

  Widget _buildHomeTab() {
    final itemSpacing = kIsWeb
        ? context.rs(6, min: 4, max: 8)
        : context.rs(8, min: 6, max: 10);
    final contentPadding = EdgeInsets.only(
      top: kIsWeb
          ? context.rs(6, min: 4, max: 8)
          : context.rs(10, min: 8, max: 14),
      bottom: _bottomBarInset(context),
    );
    final horizontalPadding =
        AppResponsive.horizontalPagePadding(context);
    final bottomInset = _bottomBarInset(context);

    final sections = _buildHomeSections();

    // Web keeps the original fixed-spacing layout (no stretching).
    final Widget content;
    if (kIsWeb) {
      final sectionSpacing = context.rs(10, min: 6, max: 12);
      content = ListView(
        physics: const BouncingScrollPhysics(
          parent: AlwaysScrollableScrollPhysics(),
        ),
        padding: contentPadding,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: horizontalPadding,
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                sections[0],
                sections[1],
                SizedBox(height: sectionSpacing),
                sections[2],
                SizedBox(height: itemSpacing),
                sections[3],
                SizedBox(height: itemSpacing),
                sections[4],
                SizedBox(height: itemSpacing),
                sections[5],
                SizedBox(height: itemSpacing),
              ],
            ),
          ),
        ],
      );
    } else {
      content = LayoutBuilder(
        builder: (context, constraints) {
          return SingleChildScrollView(
            physics: const BouncingScrollPhysics(
              parent: AlwaysScrollableScrollPhysics(),
            ),
            child: Padding(
              padding: EdgeInsets.only(
                left: horizontalPadding,
                right: horizontalPadding,
                top: contentPadding.top,
                bottom: bottomInset,
              ),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: constraints.maxHeight - bottomInset,
                ),
                child: IntrinsicHeight(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      sections[0],
                      const Spacer(flex: 1),
                      sections[1],
                      const Spacer(flex: 2),
                      sections[2],
                      const Spacer(flex: 1),
                      sections[3],
                      SizedBox(height: itemSpacing),
                      sections[4],
                      SizedBox(height: itemSpacing),
                      sections[5],
                      const Spacer(flex: 1),
                    ],
                  ),
                ),
              ),
            ),
          );
        },
      );
    }

    return Stack(
      children: [
        const AuroraBackground(),
        Directionality(
          textDirection: TextDirection.rtl,
          child: SafeArea(
            child: RefreshIndicator(
              onRefresh: _loadHomeData,
              color: Theme.of(context).colorScheme.primary,
              backgroundColor: Theme.of(context).colorScheme.surface,
              child: RepaintBoundary(
                child: content,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// Shared home sections:
  /// [0] header, [1] schedule block, [2] quick services title,
  /// [3] study card, [4] community card, [5] gpa card.
  List<Widget> _buildHomeSections() {
    final colorScheme = Theme.of(context).colorScheme;
    final itemSpacing = kIsWeb
        ? context.rs(6, min: 4, max: 8)
        : context.rs(8, min: 6, max: 10);
    final dotSpacing = kIsWeb
        ? context.rs(4, min: 2, max: 6)
        : context.rs(6, min: 3, max: 8);

    return [
      _buildHeader(),
      ValueListenableBuilder<_HomeScheduleViewState>(
        valueListenable: _scheduleState,
        builder: (context, scheduleState, _) {
          return Column(
            children: [
              if (scheduleState.error != null) ...[
                _buildInfoBanner(scheduleState.error!),
                SizedBox(height: itemSpacing),
              ],
              _buildSectionHeader(),
              SizedBox(height: itemSpacing + context.rs(6)),
              SizedBox(
                height: homeCardHeight(context),
                child: _buildScheduleSection(
                  scheduleState,
                ),
              ),
              SizedBox(height: dotSpacing),
              SizedBox(
                height: context.rs(6, min: 3, max: 7),
                child: SchedulePageDots(
                  activePage: _activePage,
                  count: scheduleState.cards.length,
                ),
              ),
            ],
          );
        },
      ),
      Padding(
        padding: EdgeInsets.all(context.rs(8)),
        child: Text(
          AppStrings.quickServices,
          style: TextStyle(
            color: Theme.of(
              context,
            ).colorScheme.onSurface,
            fontSize: context.sp(18, min: 15, max: 20),
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      ActionCard(
        title: AppStrings.studyMaterials,
        subtitle: AppStrings.browseFilesHint,
        icon: Icons.menu_book_outlined,
        iconColor: Theme.of(context).colorScheme.tertiary,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute(
            builder: (_) => DeferredPage(
              loadLibrary: years.loadLibrary,
              builder: () => years.YearsScreen(),
            ),
          ),
        ),
      ),
      ActionCard(
        title: AppStrings.studentCommunity,
        subtitle: AppStrings.studentCommunityHint,
        icon: Icons.groups_outlined,
        iconColor: colorScheme.secondary,
        onTap: () {
          unawaited(
            context
                .read<ForumSubsController>()
                .ensureLoaded(),
          );
          Navigator.of(context).push(
            MaterialPageRoute(
              builder: (_) => DeferredPage(
                loadLibrary: forum_subs.loadLibrary,
                builder: () =>
                    forum_subs.ForumSubsScreen(),
              ),
            ),
          );
        },
      ),
      ActionCard(
        title: AppStrings.gpaCalculator,
        subtitle: AppStrings.gpaCalculatorHint,
        icon: Icons.leaderboard_outlined,
        iconColor: colorScheme.primary,
        onTap: () => Navigator.of(context).push(
          MaterialPageRoute(
            builder: (_) => DeferredPage(
              loadLibrary: gpa.loadLibrary,
              builder: () => gpa.GpaCalculatorScreen(),
            ),
          ),
        ),
      ),
    ];
  }

  double _bottomBarHeight(BuildContext context) {
    return context.rs(70, min: 62, max: 76);
  }

  double _bottomBarInset(BuildContext context) {
    final bottomPad = _dockBottomPadding(context);
    return _bottomBarHeight(context) +
        bottomPad +
        context.rs(18, min: 14, max: 24);
  }

  Widget _buildBottomDockWithFab() {
    final screenWidth = MediaQuery.sizeOf(context).width;
    final horizontalInset = context.rs(14, min: 10, max: 18);
    final widthFactor = isCompactHomeWidth(context) ? 1.0 : 0.97;
    final maxDockWidth = kIsWeb ? 480.0 : 418.0;
    final dockWidth = ((screenWidth - (horizontalInset * 2)) * widthFactor)
        .clamp(286.0, maxDockWidth)
        .toDouble();
    final bottomPad = _dockBottomPadding(context);

    return Positioned.fill(
      child: Align(
          alignment: Alignment.bottomCenter,
          child: SafeArea(
            top: false,
            minimum: EdgeInsets.only(bottom: bottomPad),
            child: PremiumBottomNavBar(
              width: dockWidth,
              height: _bottomBarHeight(context),
              selectedIndex: _bottomIndex,
              onTabSelected: (index) {
                if (_bottomIndex == index) return;
                HapticFeedback.selectionClick();
                setState(() => _bottomIndex = index);
              },
              onAiPressed: () {
                HapticFeedback.lightImpact();
                _pushDeferredPage(
                  loadLibrary: assistant.loadLibrary,
                  builder: () => assistant.AssistantChatScreen(),
                );
              },
            ),
          ),
        ),
    );
  }

  double _dockBottomPadding(BuildContext context) {
    final basePadding = context.rs(14, min: 10, max: 20);
    if (!isWebHomeLayout(context)) return basePadding;

    final size = MediaQuery.sizeOf(context);
    final aspectRatio = size.height / size.width;
    final extraLift = ((aspectRatio - 1.95) * 92).clamp(0.0, 52.0);
    return basePadding + extraLift;
  }

  Widget _buildProfileTab() {
    final token = _token;
    if (token == null || token.isEmpty) {
      return Stack(
        children: [
          const AuroraBackground(),
          Center(
            child: _loading
                ? CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.primary,
                  )
                : Text(
                    AppStrings.profileLoadError,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.onSurface,
                    ),
                  ),
          ),
        ],
      );
    }

    return DeferredPage(
      loadLibrary: profile_screen.loadLibrary,
      builder: () => profile_screen.ProfileScreen(
        api: _profileApi,
        token: token,
      ),
    );
  }

  Widget _buildHeader() {
    final avatarSize = context.rs(46, min: 40, max: 52);

    return Padding(
      padding: EdgeInsets.only(bottom: context.rs(5)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          _buildHeaderProfileAvatar(avatarSize),
          SizedBox(width: context.rs(10, min: 6, max: 12)),
          Expanded(
            child: Text(
              "${AppStrings.welcomeBack} $_firstName",
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: Theme.of(context).colorScheme.onSurface,
                fontSize: context.sp(19, min: 16, max: 21),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          SizedBox(width: context.rs(8, min: 4, max: 10)),
          if (_me?["is_admin"] == true) ...[
            _buildHeaderAdminButton(avatarSize),
            SizedBox(width: context.rs(8, min: 4, max: 10)),
          ],
          AnimatedThemeButton(
            size: avatarSize,
            onTap: _showAppearanceSheet,
          ),
          SizedBox(width: context.rs(8, min: 4, max: 10)),
          _buildHeaderNotificationsButton(avatarSize),
        ],
      ),
    );
  }

  void _showAppearanceSheet() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => const AppearanceSheet(),
    );
  }

  Widget _buildHeaderProfileAvatar(double avatarSize) {
    final avatarUrl = _resolveAvatar(_me?["avatar"]);
    final onlineDotSize = context.rs(17, min: 14, max: 19);
    final colorScheme = Theme.of(context).colorScheme;
    return GestureDetector(
      onTap: _openProfile,
      onLongPress: _logout,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          UserAvatar(
            imageUrl: avatarUrl,
            size: avatarSize,
            backgroundColor: colorScheme.surface,
            initialsColor: colorScheme.primary.withAlpha(180),
            fallbackIcon: Icons.person_rounded,
            iconSize: context.rs(25, min: 20, max: 28),
          ),
          Positioned(
            bottom: context.rs(2, min: 1, max: 3),
            left: 0,
            child: Container(
              width: onlineDotSize,
              height: onlineDotSize,
              decoration: BoxDecoration(
                color: AppColors.success,
                shape: BoxShape.circle,
                border: Border.all(
                  color: colorScheme.surface,
                  width: context.rs(2.5, min: 2, max: 3),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHeaderNotificationsButton(double size) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: _openNotifications,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: isDark ? AppColors.componentNavy : colorScheme.surface,
              border: Border.all(
                color: colorScheme.onSurface.withAlpha(26),
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(
                    isDark ? 40 : 15,
                  ),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.notifications_rounded,
              size: context.rs(20, min: 17, max: 22),
              color: isDark ? colorScheme.onSurface.withAlpha(200) : colorScheme.primary,
            ),
          ),
          SizedBox(width: context.rs(5), height: context.rs(5)),

          if (_unreadCount > 0)
            Positioned(
              top: context.rs(5, min: 3, max: 6),
              left: context.rs(6, min: 4, max: 7),
              child: Container(
                width: context.rs(8, min: 6, max: 9),
                height: context.rs(8, min: 6, max: 9),
                decoration: const BoxDecoration(
                  color: AppColors.danger,
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildHeaderAdminButton(double size) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: _openAdminDashboard,
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: isDark ? colorScheme.primary.withAlpha(30) : colorScheme.primary.withAlpha(20),
          border: Border.all(
            color: isDark ? colorScheme.primary.withAlpha(100) : colorScheme.primary.withAlpha(60),
          ),
        ),
        child: Icon(
          Icons.admin_panel_settings_rounded,
          size: context.rs(20, min: 17, max: 22),
          color: colorScheme.primary,
        ),
      ),
    );
  }

  void _openAdminDashboard() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DeferredPage(
          loadLibrary: admin_dashboard.loadLibrary,
          builder: () => admin_dashboard.AdminDashboardScreen(),
        ),
      ),
    );
  }

  Widget _buildSectionHeader() {
    final colorScheme = Theme.of(context).colorScheme;
    return Row(
      children: [
        TextButton(
          onPressed: _openSchedule,
          style: TextButton.styleFrom(
            foregroundColor: colorScheme.primary,
            padding: EdgeInsets.symmetric(
              horizontal: context.rs(2, min: 0, max: 4),
              vertical: context.rs(4, min: 2, max: 6),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.arrow_back, size: context.rs(16, min: 14, max: 18)),
              SizedBox(width: context.rs(6, min: 4, max: 8)),
              Text(
                AppStrings.viewSchedule,
                style: TextStyle(
                  fontSize: context.sp(16, min: 14, max: 17),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
        const Spacer(),
        _buildGroupSelector(),
      ],
    );
  }

  Widget _buildGroupSelector() {
    final label = _groupLabel(_selectedGroup);
    final isDark = Theme.of(context).brightness == Brightness.dark;

    return PopupMenuButton<String>(
      onSelected: (value) {
        final nextGroup = _normalizeGroup(value);
        if (nextGroup == _selectedGroup) return;
        setState(() => _selectedGroup = nextGroup);
        _loadScheduleForGroupDay();
      },
      itemBuilder: (_) => _availableGroups
          .map(
            (group) => PopupMenuItem(
              value: group,
              child: Text(
                "${AppStrings.groupPrefix} $group",
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                ),
              ),
            ),
          )
          .toList(),
      offset: Offset(0, context.rs(40, min: 34, max: 46)),
      color: Theme.of(context).colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(context.rs(16, min: 12, max: 18)),
      ),
      child: Padding(
        padding: EdgeInsets.only(top: context.rs(6, min: 4, max: 8)),
        child: Container(
          padding: EdgeInsets.symmetric(
            horizontal: context.rs(10, min: 7, max: 12),
            vertical: context.rs(5, min: 3, max: 7),
          ),
          decoration: BoxDecoration(
            color: isDark ? AppColors.componentNavy : Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(
              context.rs(14, min: 10, max: 16),
            ),
            border: Border.all(
              color: Theme.of(context).colorScheme.onSurface.withAlpha(18),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            textDirection: TextDirection.rtl,
            children: [
              Container(
                width: context.rs(6, min: 4, max: 7),
                height: context.rs(6, min: 4, max: 7),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
              SizedBox(width: context.rs(6, min: 5, max: 8)),
              Text(
                label,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.onSurface,
                  fontWeight: FontWeight.w700,
                  fontSize: context.sp(12, min: 10, max: 13),
                ),
              ),
              SizedBox(width: context.rs(6, min: 5, max: 8)),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: context.rs(15, min: 13, max: 17),
                color: Theme.of(context).colorScheme.onSurface.withAlpha(180),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildScheduleSection(_HomeScheduleViewState scheduleState) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    if (scheduleState.loading) {
      return PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.rs(6, min: 4, max: 8),
            ),
            child: Container(
              decoration: _scheduleBox().copyWith(
                boxShadow: isDark ? AppShadows.cardShadow : [
                  BoxShadow(
                    color: colorScheme.primary.withAlpha(20),
                    blurRadius: context.rs(24),
                    offset: Offset(0, context.rs(12)),
                  ),
                ],
              ),
              child: Center(
                child: CircularProgressIndicator(
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          ),
        ],
      );
    }
    if (scheduleState.cards.isEmpty) {
      return PageView(
        controller: _pageController,
        physics: const NeverScrollableScrollPhysics(),
        clipBehavior: Clip.none,
        children: [
          Padding(
            padding: EdgeInsets.symmetric(
              horizontal: context.rs(6, min: 4, max: 8),
            ),
            child: Container(
              decoration: _scheduleBox(),
              padding: EdgeInsets.all(context.rs(24, min: 18, max: 28)),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.calendar_view_month,
                    color: colorScheme.primary.withAlpha(
                      colorScheme.brightness == Brightness.dark ? 210 : 190,
                    ),
                    size: context.rs(40, min: 32, max: 44),
                  ),
                  SizedBox(height: context.rs(12, min: 8, max: 14)),
                  Text(
                    AppStrings.noLecturesToday,
                    style: TextStyle(
                      color: colorScheme.onSurface,
                      fontSize: context.sp(17, min: 14, max: 19),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: context.rs(8, min: 6, max: 10)),
                  Text(
                    AppStrings.enjoyYourTime,
                    style: TextStyle(
                      color: colorScheme.onSurface.withAlpha(
                        colorScheme.brightness == Brightness.dark ? 170 : 150,
                      ),
                      fontSize: context.sp(15, min: 13, max: 16),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      );
    }
    return ScrollConfiguration(
      behavior: ScrollConfiguration.of(context).copyWith(overscroll: false),
      child: PageView.builder(
        controller: _pageController,
        physics: const ClampingScrollPhysics(),
        clipBehavior: Clip.none,
        itemCount: scheduleState.cards.length,
        onPageChanged: _setActivePage,
        itemBuilder: (_, i) => Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.rs(6, min: 3, max: 8),
          ),
          child: ScheduleCardV2(
            item: scheduleState.cards[i],
            onTap: _openSchedule,
          ),
        ),
      ),
    );
  }

  String _groupLabel(String group) {
    switch (group) {
      case "A":
        return "GROUP A";
      case "B":
        return "GROUP B";
      case "C":
        return "GROUP C";
      case "D":
        return "GROUP D";
      default:
        return "المجموعة $group";
    }
  }

  Widget _buildInfoBanner(String message) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: context.rs(12, min: 10, max: 14),
        vertical: context.rs(10, min: 8, max: 12),
      ),
      decoration: BoxDecoration(
        color: colorScheme.tertiary.withAlpha(isDark ? 20 : 35),
        borderRadius: BorderRadius.circular(context.rs(14, min: 10, max: 16)),
        border: Border.all(
          color: colorScheme.tertiary.withAlpha(isDark ? 70 : 100),
        ),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: colorScheme.tertiary,
            size: context.rs(19, min: 16, max: 21),
          ),
          SizedBox(width: context.rs(8, min: 6, max: 10)),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: colorScheme.tertiary,
                fontSize: context.sp(14, min: 12, max: 15),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }

  BoxDecoration _scheduleBox() {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return BoxDecoration(
      borderRadius: BorderRadius.circular(context.rs(32, min: 28, max: 40)),
      gradient: isDark ? AppGradients.cardGradient : LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          colorScheme.surface,
          Color.lerp(colorScheme.surface, colorScheme.primary, 0.05)!,
        ],
      ),
      border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(20)),
    );
  }
}

// ── Top-level helpers (schedule sorting — only used inside this file) ──

int _scheduleSortComparator(dynamic a, dynamic b) {
  final today = DateTime.now().weekday;
  final ad = dayNumber(a["day"]?.toString());
  final bd = dayNumber(b["day"]?.toString());
  final ar = ad == null ? 99 : (ad - today + 7) % 7;
  final br = bd == null ? 99 : (bd - today + 7) % 7;
  if (ar != br) return ar.compareTo(br);
  final aStart =
      pickValue(a, const [
        "start_time", "start", "startTime",
        "begin_time", "beginTime",
        "from_time", "from", "fromTime",
        "time_from", "timeFrom",
      ]) ??
      pickByKeyFragments(a, const ["start", "from", "begin"]);
  final bStart =
      pickValue(b, const [
        "start_time", "start", "startTime",
        "begin_time", "beginTime",
        "from_time", "from", "fromTime",
        "time_from", "timeFrom",
      ]) ??
      pickByKeyFragments(b, const ["start", "from", "begin"]);
  return timeMinutes(aStart).compareTo(timeMinutes(bStart));
}
