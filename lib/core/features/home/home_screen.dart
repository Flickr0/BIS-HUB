import "dart:async";
import "dart:math" as math;
import "dart:ui";
import "package:bis_alazhar/app/theme_tokens.dart";
import "package:bis_alazhar/app/theme_controller.dart";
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
import "../focus_mode/focus_blocker_service.dart";
import "../focus_mode/focus_interruption_screen.dart";
import "../focus_mode/focus_mode_screen.dart";
import "../profile/profile_api.dart";
import "../../api/endpoints.dart";
import "../study/repositories/schedule_repository_impl.dart";
import "../study/study_api.dart";
import "../assistant/assistant_chat_screen.dart" deferred as assistant;
import "../forum/forum_subs_screen.dart" deferred as forum_subs;
import "../gpa_calculator/gpa_calc.dart" deferred as gpa;
import "../notifications/notifications_screen.dart" deferred as notifications;
import "../profile/profile_screen.dart" deferred as profile_screen;
import "../study/schedule_screen.dart" deferred as schedule;
import "../study/years_screen.dart" deferred as years;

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

class PremiumBottomNavBar extends StatefulWidget {
  const PremiumBottomNavBar({
    super.key,
    required this.selectedIndex,
    required this.onTabSelected,
    required this.onAiPressed,
    required this.width,
    required this.height,
  });

  final int selectedIndex;
  final ValueChanged<int> onTabSelected;
  final VoidCallback onAiPressed;
  final double width;
  final double height;

  @override
  State<PremiumBottomNavBar> createState() => _PremiumBottomNavBarState();
}

class _PremiumBottomNavBarState extends State<PremiumBottomNavBar>
    with TickerProviderStateMixin {
  late final AnimationController _selectionController;
  late int _fromVisualIndex;
  late int _toVisualIndex;

  static const Map<int, int> _tabToVisualIndex = {0: 2, 1: 0, 2: 1, 3: 4};

  @override
  void initState() {
    super.initState();
    _fromVisualIndex = _visualIndexForTab(widget.selectedIndex);
    _toVisualIndex = _fromVisualIndex;
    _selectionController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 560),
      value: 1,
    );
  }

  @override
  void didUpdateWidget(covariant PremiumBottomNavBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.selectedIndex == widget.selectedIndex) return;
    _fromVisualIndex = _toVisualIndex;
    _toVisualIndex = _visualIndexForTab(widget.selectedIndex);
    _selectionController.forward(from: 0);
  }

  @override
  void dispose() {
    _selectionController.dispose();
    super.dispose();
  }

  int _visualIndexForTab(int tabIndex) {
    return _tabToVisualIndex[tabIndex] ?? 0;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final accent = colorScheme.secondary;
    final primary = colorScheme.primary;
    final navBarColor = isDark ? AppColors.navBarBg : AppColors.lightNavBarBg;
    final radius = widget.height / 2;
    final innerPadding = EdgeInsets.symmetric(
      horizontal: context.rs(6, min: 5, max: 8),
      vertical: context.rs(6, min: 5, max: 7),
    );

    return RepaintBoundary(
      child: SizedBox(
        width: widget.width,
        height: widget.height,
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            color: isDark ? navBarColor : null,
            boxShadow: isDark ? AppShadows.protectedGlow : [
              BoxShadow(
                color: primary.withAlpha(15),
                blurRadius: context.rs(30, min: 22, max: 40),
                offset: Offset(0, context.rs(16, min: 10, max: 22)),
              ),
              BoxShadow(
                color: Colors.black.withAlpha(25),
                blurRadius: context.rs(22, min: 16, max: 30),
                offset: Offset(0, context.rs(12, min: 8, max: 18)),
              ),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              color: isDark ? null : navBarColor,
              gradient: isDark ? AppGradients.cardGradient : null,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(isDark ? 80 : 30),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
              border: Border.all(
                color: colorScheme.onSurface.withAlpha(20),
                width: 0.8,
              ),
            ),
            child: AnimatedBuilder(
              animation: _selectionController,
              builder: (context, _) {
                final selectionT = Curves.easeInOutCubicEmphasized.transform(
                  _selectionController.value,
                );
                return CustomPaint(
                  painter: _NavChromePainter(
                    selectionProgress: selectionT,
                    fromVisualIndex: _fromVisualIndex,
                    toVisualIndex: _toVisualIndex,
                    surfaceColor: Colors
                        .transparent, // جعلها شفافة لأننا رسمنا الخلفية في الـ DecoratedBox
                    primary: primary,
                    accent: accent,
                    outline: colorScheme.outlineVariant,
                  ),
                  child: Padding(
                    padding: innerPadding,
                    child: Row(
                      children: [
                        _PremiumNavItem(
                          icon: Icons.notifications_rounded,
                          label: AppStrings.notificationsLabel,
                          active: widget.selectedIndex == 1,
                          flex: widget.selectedIndex == 1 ? 2 : 1,
                          onTap: () => widget.onTabSelected(1),
                        ),
                        _PremiumNavItem(
                          icon: Icons.calendar_month_rounded,
                          label: AppStrings.scheduleLabel,
                          active: widget.selectedIndex == 2,
                          flex: widget.selectedIndex == 2 ? 2 : 1,
                          onTap: () => widget.onTabSelected(2),
                        ),
                        _PremiumNavItem(
                          icon: Icons.home_rounded,
                          label: AppStrings.homeLabel,
                          active: widget.selectedIndex == 0,
                          flex: widget.selectedIndex == 0 ? 2 : 1,
                          onTap: () => widget.onTabSelected(0),
                        ),
                        _PremiumAiNavItem(onTap: widget.onAiPressed),
                        _PremiumNavItem(
                          icon: Icons.person_rounded,
                          label: AppStrings.profileLabel,
                          active: widget.selectedIndex == 3,
                          flex: widget.selectedIndex == 3 ? 2 : 1,
                          onTap: () => widget.onTabSelected(3),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ),
      ),
    );
  }
}

class _PremiumNavItem extends StatelessWidget {
  const _PremiumNavItem({
    required this.icon,
    required this.label,
    required this.active,
    required this.flex,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool active;
  final int flex;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final accent = colorScheme.secondary;
    final inactive = isDark ? AppColors.textDisabled : colorScheme.onSurface.withAlpha(145);

    return Expanded(
      flex: flex,
      child: Material(
        color: Colors.transparent,
        child: InkResponse(
          onTap: onTap,
          containedInkWell: true,
          radius: context.rs(34, min: 28, max: 38),
          splashColor: Colors.transparent,
          highlightColor: Colors.transparent,
          child: AnimatedScale(
            duration: const Duration(milliseconds: 360),
            curve: Curves.easeOutCubic,
            scale: active ? 1.04 : 0.9,
            child: AnimatedOpacity(
              duration: const Duration(milliseconds: 320),
              curve: Curves.easeOutCubic,
              opacity: active ? 1 : 0.64,
              child: Center(
                child: Container(
                  width: active
                      ? double.infinity
                      : context.rs(42, min: 36, max: 46),
                  child: AnimatedPadding(
                    duration: const Duration(milliseconds: 360),
                    curve: Curves.easeInOutCubicEmphasized,
                    padding: EdgeInsets.symmetric(
                      horizontal: active ? context.rs(8, min: 6, max: 10) : 0,
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      mainAxisSize: MainAxisSize.max,
                      children: [
                        Icon(
                          icon,
                          size: context.rs(22, min: 19, max: 24),
                          color: active ? Colors.white : inactive,
                        ),
                        Flexible(
                          child: AnimatedSize(
                            duration: const Duration(milliseconds: 380),
                            curve: Curves.easeInOutCubicEmphasized,
                            alignment: Alignment.centerRight,
                            child: active
                                ? Padding(
                                    padding: EdgeInsets.only(
                                      right: context.rs(6, min: 4, max: 7),
                                    ),
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        label,
                                        maxLines: 1,
                                        overflow: TextOverflow.visible,
                                        softWrap: false,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: context.sp(
                                            12,
                                            min: 10,
                                            max: 13,
                                          ),
                                          fontWeight: FontWeight.w800,
                                          shadows: isDark ? [] : [
                                            Shadow(
                                              color: accent.withAlpha(105),
                                              blurRadius: 14,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _PremiumAiNavItem extends StatelessWidget {
  const _PremiumAiNavItem({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final size = context.rs(48, min: 42, max: 54);

    return Expanded(
      child: Center(
        child: SizedBox.square(
          dimension: size,
          child: GestureDetector(
            onTap: onTap,
            child: DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: isDark ? AppGradients.fabGradient : LinearGradient(
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                  colors: [
                    colorScheme.secondary.withAlpha(238),
                    Color.lerp(
                      colorScheme.primary,
                      colorScheme.secondary,
                      0.34,
                    )!,
                    colorScheme.primary.withAlpha(238),
                  ],
                ),
                boxShadow: isDark ? AppShadows.fabGlow : null,
                border: Border.all(
                  color: colorScheme.onSurface.withAlpha(104),
                  width: 0.8,
                ),
              ),
              child: Icon(
                Icons.auto_awesome_rounded,
                color: Colors.white,
                size: context.rs(23, min: 20, max: 26),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _NavChromePainter extends CustomPainter {
  const _NavChromePainter({
    required this.selectionProgress,
    required this.fromVisualIndex,
    required this.toVisualIndex,
    required this.surfaceColor,
    required this.primary,
    required this.accent,
    required this.outline,
  });

  final double selectionProgress;
  final int fromVisualIndex;
  final int toVisualIndex;
  final Color surfaceColor;
  final Color primary;
  final Color accent;
  final Color outline;

  @override
  void paint(Canvas canvas, Size size) {
    final isDark = primary == AppColors.primaryBlue; // Heuristic for dark mode
    final radius = Radius.circular(size.height / 2);
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.5), radius);

    final fromLayout = _NavSlotLayout.forActive(size.width, fromVisualIndex);
    final toLayout = _NavSlotLayout.forActive(size.width, toVisualIndex);
    final fromX = fromLayout.centers[fromVisualIndex];
    final toX = toLayout.centers[toVisualIndex];
    final travel = (toX - fromX).abs();
    final centerX = lerpDouble(fromX, toX, selectionProgress)!;
    final fromSlotWidth = fromLayout.widths[fromVisualIndex];
    final toSlotWidth = toLayout.widths[toVisualIndex];
    final activeSlotWidth = lerpDouble(
      fromSlotWidth,
      toSlotWidth,
      selectionProgress,
    )!;
    final pulse = math.sin(selectionProgress * math.pi);
    final capsuleWidth = (activeSlotWidth * 0.86 + (travel * 0.10 * pulse))
        .clamp(activeSlotWidth * 0.72, activeSlotWidth * 1.02);
    final capsuleHeight = size.height * 0.72;
    final capsuleRect = Rect.fromCenter(
      center: Offset(centerX, size.height / 2),
      width: capsuleWidth,
      height: capsuleHeight,
    );
    final capsule = RRect.fromRectAndRadius(
      capsuleRect,
      Radius.circular(capsuleHeight / 2),
    );

    if (pulse > 0 && fromVisualIndex != toVisualIndex) {
      final trailX = lerpDouble(fromX, toX, selectionProgress * 0.72)!;
      final trailRadius = (size.height * 0.18) * pulse;
      final trailPaint = Paint()
        ..color = Color.lerp(
          primary,
          accent,
          0.55,
        )!.withAlpha((58 * pulse).round())
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(
        Offset(trailX, size.height / 2),
        trailRadius,
        trailPaint,
      );
    }

    final capsulePaint = Paint()
      ..shader = (isDark ? AppGradients.navSelected : LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: isDark ? [
          Color.lerp(primary, Colors.black, 0.12)!.withAlpha(224),
          Color.lerp(
            Color.lerp(primary, accent, 0.46),
            Colors.black,
            0.15,
          )!.withAlpha(232),
          Color.lerp(accent, Colors.black, 0.15)!.withAlpha(218),
        ] : [
          primary.withAlpha(225),
          Color.lerp(primary, accent, 0.30)!.withAlpha(215),
          accent.withAlpha(200),
        ],
      )).createShader(capsuleRect)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.2);
    
    if (isDark) {
      final glowPaint = Paint()
        ..color = primary.withAlpha(40)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 12);
      canvas.drawRRect(capsule, glowPaint);
    }

    canvas.drawRRect(capsule, capsulePaint);

    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [primary.withAlpha(72), primary.withAlpha(0)],
      ).createShader(capsuleRect);
    canvas.drawRRect(capsule.deflate(1.2), sheenPaint);

    final outlinePaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.65
      ..color = outline.withAlpha(52);
    canvas.drawRRect(rrect.deflate(0.7), outlinePaint);
  }

  @override
  bool shouldRepaint(covariant _NavChromePainter oldDelegate) {
    return oldDelegate.selectionProgress != selectionProgress ||
        oldDelegate.fromVisualIndex != fromVisualIndex ||
        oldDelegate.toVisualIndex != toVisualIndex ||
        oldDelegate.surfaceColor != surfaceColor ||
        oldDelegate.primary != primary ||
        oldDelegate.accent != accent ||
        oldDelegate.outline != outline;
  }
}

class _NavSlotLayout {
  const _NavSlotLayout({required this.centers, required this.widths});

  final List<double> centers;
  final List<double> widths;

  static _NavSlotLayout forActive(double width, int activeVisualIndex) {
    const aiVisualIndex = 3;
    final flexes = List<double>.generate(5, (index) {
      if (index == aiVisualIndex) return 1;
      return index == activeVisualIndex ? 2 : 1;
    });
    final totalFlex = flexes.fold<double>(0, (sum, flex) => sum + flex);
    var cursor = 0.0;
    final centers = <double>[];
    final widths = <double>[];
    for (final flex in flexes) {
      final slotWidth = width * (flex / totalFlex);
      widths.add(slotWidth);
      centers.add(cursor + (slotWidth / 2));
      cursor += slotWidth;
    }
    return _NavSlotLayout(centers: centers, widths: widths);
  }
}

class _CachedScheduleState {
  const _CachedScheduleState({required this.cards, required this.hasCache});

  final List<Map<String, dynamic>> cards;
  final bool hasCache;
}

class _ThemeTutorialDialog extends StatelessWidget {
  const _ThemeTutorialDialog({required this.onClose});
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;

    return Center(
      child: Material(
        color: Colors.transparent,
        child: Container(
          margin: const EdgeInsets.all(24),
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            color: colorScheme.surface,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(
              color: colorScheme.primary.withAlpha(50),
              width: 1.5,
            ),
            boxShadow: [
              BoxShadow(
                color: colorScheme.primary.withAlpha(30),
                blurRadius: 30,
                spreadRadius: 5,
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: colorScheme.primary.withAlpha(20),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.wb_sunny_rounded,
                  size: 42,
                  color: colorScheme.primary,
                ),
              ),
              const SizedBox(height: 20),
              Text(
                AppStrings.changeAppearance,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface,
                  fontSize: 20,
                  fontWeight: FontWeight.w900,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 12),
              Text(
                "دلوقتي تقدر تبدل بين الوضع الليلي والوضع الفاتح من الأيقونة اللي فوق في الصفحة الرئيسية بكل سهولة.",
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: colorScheme.onSurface.withAlpha(180),
                  fontSize: 15,
                  height: 1.5,
                  fontWeight: FontWeight.w500,
                  decoration: TextDecoration.none,
                ),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                height: 52,
                child: FilledButton(
                  onPressed: () {
                    onClose();
                    Navigator.pop(context);
                  },
                  style: FilledButton.styleFrom(
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16),
                    ),
                  ),
                  child: const Text(
                    AppStrings.understood,
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
  final FocusBlockerService _blocker = FocusBlockerService.instance;
  StreamSubscription<String>? _blockedAppSub;
  bool _showingInterruption = false;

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
        // 🛡️ Don't overwrite _selectedGroup unless the user's current
        // group is no longer available — avoids a race between the API
        // response and a group switch the user made while waiting.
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
    _selectedGroup = _normalizeGroup(stored ?? _selectedGroup);
  }

  @override
  void initState() {
    super.initState();
    _loadHomeData();
    _startBlockedAppListener();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<ForumSubsController>().ensureLoaded());
      _checkThemeTutorial();
    });
  }

  Future<void> _checkThemeTutorial() async {
    final themeController = context.read<ThemeController>();
    if (!themeController.tutorialShown) {
      await Future.delayed(const Duration(milliseconds: 800));
      if (!mounted) return;

      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => _ThemeTutorialDialog(
          onClose: () => themeController.markTutorialAsShown(),
        ),
      );
    }
  }

  @override
  void dispose() {
    _activePage.dispose();
    _scheduleState.dispose();
    _pageController.dispose();
    _blockedAppSub?.cancel();
    super.dispose();
  }

  Future<void> _loadHomeData() async {
    // 🆕 Load study year from storage
    final savedYear = await TokenStorage.getStudyYear();
    if (savedYear != null) {
      _studyYear = savedYear;
    }

    if (!mounted) return;
    setState(() {
      _loading = true;
    });

    final token = await _resolveBackendToken();
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
      _updateScheduleState(
        cards: const [],
        loading: false,
        error: null,
      );
      return;
    }

    Map<String, dynamic>? me;
    List<Map<String, dynamic>> scheduleCards = const [];
    int unread = 0;
    String? localError;
    var scope = await _resolveScheduleScope(token: token, me: null);
    await _loadEnabledGroupsFromCache(scope);
    await _loadSavedGroupForScope(scope);
    var hasCachedSnapshot = false;

    try {
      final cachedState = await _readTodayScheduleFromCache(
        scope: scope,
        group: _selectedGroup,
      );
      scheduleCards = cachedState.cards;
      hasCachedSnapshot = cachedState.hasCache;
    } catch (_) {
      localError ??= AppStrings.cacheReadError;
    }

    if (!mounted) return;
    setState(() {
      _token = token;
      _scheduleScope = scope;
      if (_activePage.value >= scheduleCards.length) {
        // WHY: Keep page indicator state in sync without rebuilding full screen.
        _setActivePage(0);
      }
    });
    _updateScheduleState(
      cards: scheduleCards,
      loading: !hasCachedSnapshot,
      error: localError,
    );

    try {
      me = await ProfileApi(ApiClient.dio).getMe(token: token);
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
          scheduleCards = secondCachedState.cards;
          hasCachedSnapshot = true;
          _updateScheduleState(
            cards: scheduleCards,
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
      _loading = false;
      if (_activePage.value >= scheduleCards.length) {
        // WHY: Clamp stale page index after schedule source changes.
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
        loading: !hasCachedSnapshot,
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
      // ⚡ Build the typed list explicitly — Dart 3 loses type inference
      // when chaining .map() → .toList() on a `dynamic` receiver,
      // causing "List<dynamic> is not a subtype of List<Map<String, dynamic>>".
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
    final shouldShow = showErrorIfEmpty && _scheduleItems.isEmpty;
    _updateScheduleState(
      loading: false,
      error: shouldShow ? AppStrings.scheduleSyncError : null,
      keepError: !shouldShow,
    );
  }

  Future<T?> _pushDeferredPage<T>({
    required Future<void> Function() loadLibrary,
    required Widget Function() builder,
  }) {
    return Navigator.of(context).push<T>(
      MaterialPageRoute(
        builder: (_) => _DeferredPage(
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

  void _startFocusMode() {
    HapticFeedback.lightImpact();
    Navigator.of(context).push(
      PageRouteBuilder(
        pageBuilder: (context, animation, secondaryAnimation) =>
            const FocusModeScreen(),
        transitionDuration: const Duration(milliseconds: 250),
        transitionsBuilder: (context, animation, secondaryAnimation, child) {
          return FadeTransition(
            opacity: animation,
            child: ScaleTransition(
              scale: animation.drive(
                Tween<double>(
                  begin: 0.9,
                  end: 1.0,
                ).chain(CurveTween(curve: Curves.easeInOut)),
              ),
              child: child,
            ),
          );
        },
      ),
    );
  }

  void _startBlockedAppListener() {
    _blockedAppSub?.cancel();
    _blockedAppSub = _blocker.blockedAppStream.listen(_handleBlockedApp);
    unawaited(_checkPendingBlockedApp());
  }

  Future<void> _checkPendingBlockedApp() async {
    final pending = await _blocker.consumeLastBlockedApp();
    if (pending != null && pending.isNotEmpty) {
      _handleBlockedApp(pending);
    }
  }

  Future<void> _handleBlockedApp(String packageName) async {
    if (_showingInterruption) return;
    final snapshot = await FocusSessionCache.load();
    if (snapshot.state != FocusSessionState.running ||
        snapshot.sessionStart == null) {
      return;
    }
    final remaining = FocusSessionManager.computeRemaining(
      duration: snapshot.duration,
      sessionStart: snapshot.sessionStart!,
    );
    if (remaining.inSeconds <= 0) {
      await _blocker.setSessionActive(false);
      return;
    }
    if (!mounted) return;
    _showingInterruption = true;
    await Navigator.of(context)
        .push(
          MaterialPageRoute(
            builder: (_) => FocusInterruptionScreen(
              remaining: remaining,
              onReturn: _returnToFocusFromInterruption,
              onEnd: _endSessionFromInterruption,
            ),
          ),
        )
        .whenComplete(() => _showingInterruption = false);
  }

  void _returnToFocusFromInterruption() {
    Navigator.of(context).pop();
    _startFocusMode();
  }

  void _endSessionFromInterruption() {
    unawaited(_stopFocusSession());
    Navigator.of(context).pop();
  }

  Future<void> _stopFocusSession() async {
    final snapshot = await FocusSessionCache.load();
    await FocusSessionCache.saveSession(
      sessionStart: null,
      duration: snapshot.duration,
      remaining: snapshot.duration,
      sessionState: FocusSessionState.idle,
      completedSessions: snapshot.completedSessions,
      totalFocusSeconds: snapshot.totalFocusSeconds,
    );
    await _blocker.setSessionActive(false);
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
                _DeferredPage(
                  loadLibrary: notifications.loadLibrary,
                  builder: () => notifications.NotificationsScreen(),
                ),
                _DeferredPage(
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
    final colorScheme = Theme.of(context).colorScheme;
    final sectionSpacing = kIsWeb
        ? context.rs(10, min: 6, max: 12)
        : context.rs(14, min: 8, max: 18);
    final itemSpacing = kIsWeb
        ? context.rs(6, min: 4, max: 8)
        : context.rs(8, min: 6, max: 10);
    final dotSpacing = kIsWeb
        ? context.rs(4, min: 2, max: 6)
        : context.rs(6, min: 3, max: 8);
    final contentPadding = EdgeInsets.only(
      top: kIsWeb
          ? context.rs(6, min: 4, max: 8)
          : context.rs(10, min: 8, max: 14),
      bottom: _bottomBarInset(context),
    );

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
                child: ListView(
                  physics: const BouncingScrollPhysics(
                    parent: AlwaysScrollableScrollPhysics(),
                  ),
                  padding: contentPadding,
                  children: [
                    Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: AppResponsive.horizontalPagePadding(context),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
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
                                    height: _homeCardHeight(context),
                                    child: _buildScheduleSection(
                                      scheduleState,
                                    ),
                                  ),
                                  SizedBox(height: dotSpacing),
                                  SizedBox(
                                    height: context.rs(6, min: 3, max: 7),
                                    child: _SchedulePageDots(
                                      activePage: _activePage,
                                      count: scheduleState.cards.length,
                                    ),
                                  ),
                                ],
                              );
                            },
                          ),
                          SizedBox(height: sectionSpacing),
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
                          SizedBox(height: itemSpacing),
                          _ActionCard(
                            title: AppStrings.studyMaterials,
                            subtitle: AppStrings.browseFilesHint,
                            icon: Icons.menu_book_outlined,
                            iconColor: Theme.of(context).colorScheme.tertiary,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => _DeferredPage(
                                  loadLibrary: years.loadLibrary,
                                  builder: () => years.YearsScreen(),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: itemSpacing),
                          _ActionCard(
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
                                  builder: (_) => _DeferredPage(
                                    loadLibrary: forum_subs.loadLibrary,
                                    builder: () =>
                                        forum_subs.ForumSubsScreen(),
                                  ),
                                ),
                              );
                            },
                          ),
                          SizedBox(height: itemSpacing),
                          _ActionCard(
                            title: AppStrings.gpaCalculator,
                            subtitle: AppStrings.gpaCalculatorHint,
                            icon: Icons.leaderboard_outlined,
                            iconColor: colorScheme.primary,
                            onTap: () => Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => _DeferredPage(
                                  loadLibrary: gpa.loadLibrary,
                                  builder: () => gpa.GpaCalculatorScreen(),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(height: itemSpacing),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ],
    );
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
    final widthFactor = _isCompactHomeWidth(context) ? 1.0 : 0.97;
    
    // في الويب، نجعل شريط التنقل أعرض قليلاً ليتناسب مع الشاشات الكبيرة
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
    if (!_isWebHomeLayout(context)) return basePadding;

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

    return _DeferredPage(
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
          _buildThemeToggleButton(avatarSize),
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

  Widget _buildThemeToggleButton(double size) {
    final themeController = context.watch<ThemeController>();
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = themeController.isDarkMode;

    return Tooltip(
      message: 'المظهر',
      child: Material(
        color: Colors.transparent,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: () {
            HapticFeedback.mediumImpact();
            _showAppearanceSheet();
          },
          child: Ink(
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
              Icons.palette_outlined,
              size: context.rs(20, min: 17, max: 22),
              color: isDark ? colorScheme.onSurface.withAlpha(200) : colorScheme.primary,
            ),
          ),
        ),
      ),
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
        physics:
            const ClampingScrollPhysics(), // منع التمطيط والحفاظ على الأبعاد عند الأطراف
        clipBehavior: Clip.none,
        itemCount: scheduleState.cards.length,
        onPageChanged: _setActivePage,
        itemBuilder: (_, i) => Padding(
          padding: EdgeInsets.symmetric(
            horizontal: context.rs(6, min: 3, max: 8),
          ),
          child: _ScheduleCardV2(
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
      borderRadius: BorderRadius.circular(context.rs(AppRadius.card, min: 28, max: 40)),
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

class _DeferredPage extends StatefulWidget {
  const _DeferredPage({
    required this.loadLibrary,
    required this.builder,
  });

  final Future<void> Function() loadLibrary;
  final Widget Function() builder;

  @override
  State<_DeferredPage> createState() => _DeferredPageState();
}

class _DeferredPageState extends State<_DeferredPage> {
  late Future<void> _loadFuture;

  @override
  void initState() {
    super.initState();
    _loadFuture = widget.loadLibrary();
  }

  @override
  void didUpdateWidget(covariant _DeferredPage oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.loadLibrary != widget.loadLibrary) {
      _loadFuture = widget.loadLibrary();
    }
  }

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<void>(
      future: _loadFuture,
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.done &&
            snapshot.error == null) {
          return widget.builder();
        }

        return Stack(
          children: [
            const AuroraBackground(),
            Center(
              child: CircularProgressIndicator(
                color: Theme.of(context).colorScheme.primary,
              ),
            ),
          ],
        );
      },
    );
  }
}

bool _isCompactHomeWidth(BuildContext context) {
  return MediaQuery.sizeOf(context).width <= 360;
}

bool _isWebHomeLayout(BuildContext context) {
  return kIsWeb && MediaQuery.sizeOf(context).width <= AppResponsive.maxWebPhoneWidth;
}

bool _isShortWebHome(BuildContext context) {
  final size = MediaQuery.sizeOf(context);
  return _isWebHomeLayout(context) && size.height <= 760;
}

double _homeCardHeight(BuildContext context) {
  if (_isShortWebHome(context)) {
    return context.rs(202, min: 186, max: 210);
  }
  if (_isWebHomeLayout(context)) {
    return context.rs(214, min: 194, max: 224);
  }
  if (_isCompactHomeWidth(context)) {
    return context.rs(236, min: 206, max: 270);
  }
  return context.rs(252, min: 214, max: 286);
}

class _SchedulePageDots extends StatelessWidget {
  const _SchedulePageDots({required this.activePage, required this.count});

  final ValueNotifier<int> activePage;
  final int count;

  @override
  Widget build(BuildContext context) {
    if (count <= 1) return const SizedBox.shrink();
    final colorScheme = Theme.of(context).colorScheme;
    return ValueListenableBuilder<int>(
      valueListenable: activePage,
      builder: (context, currentPage, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(
            count.clamp(0, 6),
            (i) => AnimatedContainer(
              duration: const Duration(milliseconds: 220),
              margin: EdgeInsets.symmetric(
                horizontal: context.rs(4, min: 2, max: 6),
              ),
              width: i == currentPage
                  ? context.rs(16, min: 12, max: 18)
                  : context.rs(6, min: 4, max: 7),
              height: context.rs(6, min: 4, max: 7),
              decoration: BoxDecoration(
                color: i == currentPage
                    ? colorScheme.primary
                    : colorScheme.onSurface.withAlpha(24),
                borderRadius: BorderRadius.circular(999),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _ScheduleCardV2 extends StatelessWidget {
  const _ScheduleCardV2({required this.item, required this.onTap});

  final Map<String, dynamic> item;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final compact = _isCompactHomeWidth(context) || _isWebHomeLayout(context);
    final cardRadius = context.rs(AppRadius.card, min: 28, max: 40);
    final iconCircle = context.rs(
      compact ? 44 : 48,
      min: compact ? 34 : 40,
      max: compact ? 48 : 52,
    );
    final subjectSize = kIsWeb
        ? (compact
            ? context.sp(24, min: 18, max: 28)
            : context.sp(30, min: 22, max: 32))
        : (compact
            ? context.sp(21, min: 18, max: 26)
            : context.sp(26, min: 20, max: 30));
    final labelSize = kIsWeb
        ? (compact
            ? context.sp(12, min: 10, max: 13)
            : context.sp(13, min: 11, max: 14))
        : (compact
            ? context.sp(11, min: 10, max: 12)
            : context.sp(12, min: 10, max: 13));
    final contentGap = compact
        ? context.rs(6, min: 4, max: 8)
        : context.rs(8, min: 6, max: 10);

    final live = _isLiveSession(item);
    final subject = _pick(item, const [
      "subject",
      "subject_name",
      "name",
    ], "محاضرة دراسية");
    final place = _pick(item, const [
      "place",
      "hall",
      "room",
      "location",
      "classroom",
      "lecture_place",
      "place_name",
    ], "");
    final batch = _pick(item, const [
      "year",
      "year_name",
      "study_year",
      "level",
      "level_name",
      "grade",
      "grade_name",
      "class_year",
      "batch",
      "section",
      "group",
      "ferqa",
      "firqa",
    ], "");
    final day = _pick(item, const [
      "day",
      "weekday",
      "date",
      "day_label",
    ], "اليوم");
    final startRaw =
        _pickValue(item, const [
          "start_time",
          "start",
          "startTime",
          "begin_time",
          "beginTime",
          "from_time",
          "from",
          "fromTime",
          "time_from",
          "timeFrom",
          "lecture_start",
          "lecture_start_time",
          "start_at",
        ]) ??
        _pickByKeyFragments(item, const ["start", "from", "begin"]);
    final endRaw =
        _pickValue(item, const [
          "end_time",
          "end",
          "endTime",
          "finish_time",
          "finishTime",
          "to_time",
          "to",
          "toTime",
          "time_to",
          "timeTo",
          "lecture_end",
          "lecture_end_time",
          "end_at",
        ]) ??
        _pickByKeyFragments(item, const ["end", "to", "finish"]);
    final start = _formatTime(startRaw);
    final end = _formatTime(endRaw);
    final statusLabel = live ? "مباشر الآن" : "محاضرة";
    final placeText = place.trim().isEmpty ? "غير محدد" : place.trim();
    final timeText = start != "--:--" && end != "--:--"
        ? "${_toDisplayHour(start)} - ${_toDisplayHour(end)}"
        : _buildRangeText(start, end, item);

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(cardRadius),
          color: isDark ? null : colorScheme.surface,
          gradient: isDark ? AppGradients.cardGradient : LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              colorScheme.surface,
              Color.lerp(colorScheme.surface, colorScheme.primary, 0.05)!,
            ],
          ),
          border: Border.all(color: isDark ? colorScheme.onSurface.withAlpha(20) : colorScheme.onSurface.withAlpha(25)),
          boxShadow: isDark ? AppShadows.cardShadow : [
            BoxShadow(
              color: Colors.black.withAlpha(25),
              blurRadius: 15,
              offset: Offset(0, context.rs(8)),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            context.rs(14, min: 10, max: 16),
            context.rs(12, min: 9, max: 14),
            context.rs(14, min: 10, max: 16),
            context.rs(12, min: 9, max: 14),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.symmetric(
                      horizontal: context.rs(10, min: 8, max: 12),
                      vertical: context.rs(6, min: 4, max: 7),
                    ),
                    decoration: BoxDecoration(
                      color: isDark ? AppColors.secondaryBg1 : colorScheme.surface.withAlpha(150),
                      borderRadius: BorderRadius.circular(
                        context.rs(12, min: 10, max: 14),
                      ),
                      border: Border.all(
                        color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(20),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Directionality(
                          textDirection:
                              RegExp(
                                r"\d",
                              ).hasMatch(_normalizeDigits(_formatDayLabel(day)))
                              ? TextDirection.ltr
                              : TextDirection.rtl,
                          child: Text(
                            _formatDayLabel(day),
                            style: TextStyle(
                              color: colorScheme.primary,
                              fontSize: context.sp(12, min: 10, max: 13),
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        SizedBox(width: context.rs(5, min: 3, max: 6)),
                        Icon(
                          Icons.calendar_today_outlined,
                          size: context.rs(14, min: 12, max: 15),
                          color: colorScheme.primary,
                        ),
                      ],
                    ),
                  ),
                  const Spacer(),
                  Container(
                    width: iconCircle,
                    height: iconCircle,
                    decoration: BoxDecoration(
                      color: colorScheme.primary.withAlpha(30),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.sunny,
                      size: context.rs(24, min: 20, max: 26),
                      color: AppColors.gold,
                    ),
                  ),
                ],
              ),
              SizedBox(height: contentGap),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  subject,
                  textAlign: TextAlign.right,
                  maxLines: compact ? 2 : 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isDark ? AppColors.textPrimary : colorScheme.onSurface,
                    fontSize: subjectSize,
                    fontWeight: FontWeight.w800,
                    height: 1.0,
                  ),
                ),
              ),
              SizedBox(height: contentGap),
              Align(
                alignment: Alignment.centerRight,
                child: Text(
                  _formatBatchLabel(batch),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(165),
                    fontSize: labelSize,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              SizedBox(height: contentGap),
              Align(
                alignment: Alignment.centerLeft,
                child: Container(
                  padding: EdgeInsets.symmetric(
                    horizontal: context.rs(10, min: 8, max: 12),
                    vertical: context.rs(4, min: 2, max: 5),
                  ),
                  decoration: BoxDecoration(
                    color: colorScheme.secondary.withAlpha(25),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Text(
                    statusLabel,
                    style: TextStyle(
                      color: colorScheme.secondary,
                      fontSize: context.sp(11, min: 10, max: 12),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  Expanded(
                    child: _ScheduleInfoBox(
                      title: "التوقيت",
                      value: timeText,
                      icon: Icons.access_time_rounded,
                      dense: compact,
                      forceLtrValue: RegExp(
                        r"\d",
                      ).hasMatch(_normalizeDigits(timeText)),
                    ),
                  ),
                  SizedBox(
                    width: compact
                        ? context.rs(6, min: 4, max: 8)
                        : context.rs(10, min: 8, max: 12),
                  ),
                  Expanded(
                    child: _ScheduleInfoBox(
                      title: "المكان",
                      value: placeText,
                      icon: Icons.location_on_outlined,
                      dense: compact,
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ScheduleInfoBox extends StatelessWidget {
  const _ScheduleInfoBox({
    required this.title,
    required this.value,
    required this.icon,
    this.dense = false,
    this.forceLtrValue = false,
  });

  final String title;
  final String value;
  final IconData icon;
  final bool dense;
  final bool forceLtrValue;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final compact = _isCompactHomeWidth(context) || _isWebHomeLayout(context);
    final horizontalPad = dense
        ? context.rs(8, min: 6, max: 10)
        : context.rs(10, min: 8, max: 12);
    final verticalPad = dense
        ? context.rs(6, min: 4, max: 8)
        : context.rs(8, min: 6, max: 10);
    return Container(
      padding: EdgeInsets.fromLTRB(
        horizontalPad,
        verticalPad,
        horizontalPad,
        verticalPad,
      ),
      decoration: BoxDecoration(
        color: isDark ? AppColors.secondaryBg1 : colorScheme.surface.withAlpha(150),
        borderRadius: BorderRadius.circular(
          context.rs(dense ? 18 : 22, min: 14, max: 26),
        ),
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(10)),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(
                icon,
                size: context.rs(dense ? 12 : 14, min: 11, max: 16),
                color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(100),
              ),
              SizedBox(width: context.rs(4, min: 3, max: 5)),
              Text(
                title,
                style: TextStyle(
                  color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(142),
                  fontSize: kIsWeb
                      ? context.sp(dense ? 10 : 11, min: 9, max: 12)
                      : context.sp(dense ? 10 : 11, min: 9, max: 12),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: context.rs(kIsWeb ? 4 : 3, min: 2, max: 5)),
          Directionality(
            textDirection: forceLtrValue
                ? TextDirection.ltr
                : TextDirection.rtl,
            child: Text(
              value,
              maxLines: compact ? 2 : 1,
              overflow: TextOverflow.ellipsis,
              textAlign: forceLtrValue ? TextAlign.left : TextAlign.right,
              style: TextStyle(
                color: (isDark ? AppColors.textPrimary : colorScheme.onSurface).withAlpha(200),
                fontSize: kIsWeb
                    ? context.sp(dense ? 13 : 14, min: 11, max: 15)
                    : context.sp(dense ? 12 : 13, min: 10, max: 14),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ActionGlossyPainter extends CustomPainter {
  final Color iconColor;

  const _ActionGlossyPainter({required this.iconColor});

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final r = size.width / 2;
    final innerR = r - 1.5;

    // Outer glow
    final glowPaint = Paint()
      ..shader = RadialGradient(
        colors: [iconColor.withAlpha(50), Colors.transparent],
        radius: 1.0,
      ).createShader(Rect.fromCircle(center: center, radius: r));
    canvas.drawCircle(center, r + 5, glowPaint);

    // Main body - rich gradient
    final bodyPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [
          Color.lerp(iconColor, Colors.white, 0.2)!,
          iconColor,
          Color.lerp(iconColor, Colors.black, 0.2)!,
        ],
        stops: const [0.0, 0.5, 1.0],
      ).createShader(Rect.fromCircle(center: center, radius: innerR));
    canvas.drawCircle(center, innerR, bodyPaint);

    // Glossy sheen
    final clipPath = Path()..addOval(Rect.fromCircle(center: center, radius: innerR));
    canvas.save();
    canvas.clipPath(clipPath);
    final sheenPaint = Paint()
      ..shader = RadialGradient(
        colors: [Colors.white.withAlpha(120), Colors.transparent],
        radius: 1.0,
        center: const Alignment(-0.35, -0.35),
      ).createShader(Rect.fromCircle(center: center, radius: innerR));
    canvas.drawCircle(center, innerR, sheenPaint);
    canvas.restore();

    // Thin bright rim
    final rimPaint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.0
      ..color = Colors.white.withAlpha(45);
    canvas.drawCircle(center, innerR, rimPaint);
  }

  @override
  bool shouldRepaint(covariant _ActionGlossyPainter old) => old.iconColor != iconColor;
}

class _ActionCard extends StatelessWidget {
  const _ActionCard({
    required this.title,
    required this.subtitle,
    this.icon,
    this.assetIcon,
    required this.iconColor,
    required this.onTap,
  }) : assert(icon != null || assetIcon != null);

  final String title;
  final String subtitle;
  final IconData? icon;
  final String? assetIcon;
  final Color iconColor;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final compact = _isCompactHomeWidth(context) || _isWebHomeLayout(context);
    final itemHeight = context.rs(84, min: 72, max: 92);
    final cardRadius = context.rs(AppRadius.card, min: 20, max: 34);
    final tapRadius = context.rs(34, min: 24, max: 38);

    return FractionallySizedBox(
      widthFactor: compact ? 1.0 : 0.97,
      child: InkWell(
        borderRadius: BorderRadius.circular(tapRadius),
        onTap: () {
          HapticFeedback.lightImpact();
          onTap();
        },
        child: Container(
          height: itemHeight,
          padding: EdgeInsets.symmetric(
            horizontal: context.rs(14, min: 10, max: 16),
            vertical: context.rs(10, min: 8, max: 12),
          ),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(cardRadius),
            color: isDark ? null : colorScheme.surface,
            gradient: isDark ? AppGradients.cardGradient : LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                colorScheme.surface,
                Color.lerp(colorScheme.surface, colorScheme.primary, 0.04)!,
              ],
            ),
            border: Border.all(
              color: isDark ? colorScheme.onSurface.withAlpha(30) : colorScheme.onSurface.withAlpha(15),
            ),
            boxShadow: isDark ? AppShadows.cardShadow : [
              BoxShadow(
                color: Colors.black.withAlpha(18),
                blurRadius: 18,
                spreadRadius: 0,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: Row(
            children: [
              _buildActionIcon(context),
              SizedBox(width: context.rs(12, min: 8, max: 14)),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: isDark ? AppColors.textPrimary : colorScheme.onSurface,
                        fontSize: context.sp(14, min: 12, max: 16),
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    SizedBox(height: context.rs(2, min: 1, max: 4)),
                    Text(
                      subtitle,
                      maxLines: compact ? 2 : 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(148),
                        fontSize: context.sp(12, min: 10, max: 14),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(width: context.rs(10, min: 8, max: 12)),
              Container(
                width: context.rs(48, min: 38, max: 54),
                height: context.rs(48, min: 38, max: 54),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: (isDark ? AppColors.textPrimary : colorScheme.onSurface).withAlpha(10),
                ),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(150),
                  size: context.rs(28, min: 22, max: 30),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionIcon(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    
    if (icon != null) {
      final size = context.rs(58, min: 48, max: 64);
      return Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          border: Border.all(
            color: iconColor.withAlpha(160),
            width: 1.8,
          ),
          boxShadow: [
            BoxShadow(
              color: iconColor.withAlpha(25),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Icon(
          icon,
          color: iconColor,
          size: context.rs(26, min: 22, max: 30),
        ),
      );
    }

    final asset = assetIcon;
    if (asset == null) return const SizedBox.shrink();

    final imageSize = context.rs(42, min: 34, max: 48);
    return Center(
      child: Image.asset(
        asset,
        width: imageSize,
        height: imageSize,
        fit: BoxFit.contain,
        cacheWidth: (imageSize * MediaQuery.of(context).devicePixelRatio)
            .round(),
        filterQuality: FilterQuality.medium,
      ),
    );
  }
}

String _pick(Map<String, dynamic> item, List<String> keys, String fallback) {
  for (final key in keys) {
    final v = item[key];
    if (v != null && v.toString().trim().isNotEmpty) return v.toString();
  }
  return fallback;
}

String _formatBatchLabel(String raw) {
  final text = raw.trim();
  if (text.isEmpty) return "محاضرة";
  if (text.contains("فرقة") || text.contains("الفرقة")) return text;
  return "GROUP $text";
}

dynamic _pickValue(Map<String, dynamic> item, List<String> keys) {
  for (final key in keys) {
    final v = item[key];
    if (v != null && v.toString().trim().isNotEmpty) return v;
  }
  for (final parent in const [
    "time",
    "slot",
    "session",
    "lecture",
    "schedule",
  ]) {
    final nested = item[parent];
    if (nested is Map) {
      for (final key in keys) {
        final v = nested[key];
        if (v != null && v.toString().trim().isNotEmpty) return v;
      }
    }
  }
  return null;
}

dynamic _pickByKeyFragments(Map<String, dynamic> item, List<String> fragments) {
  for (final entry in item.entries) {
    final key = entry.key.toLowerCase().replaceAll(RegExp(r"[\s_\-/]"), "");
    if (fragments.any((f) => key.contains(f))) {
      final v = entry.value;
      if (v != null && v is! Map && v.toString().trim().isNotEmpty) return v;
    }
  }
  for (final nested in item.values) {
    if (nested is Map) {
      final mapped = _pickByKeyFragments(
        Map<String, dynamic>.from(nested),
        fragments,
      );
      if (mapped != null) return mapped;
    }
  }
  return null;
}

String _buildRangeText(String start, String end, Map<String, dynamic> item) {
  final rawStart =
      _pickValue(item, const [
        "start_time",
        "start",
        "startTime",
        "begin_time",
        "beginTime",
        "from_time",
        "from",
        "fromTime",
        "time_from",
        "timeFrom",
        "lecture_start",
        "lecture_start_time",
        "start_at",
      ])?.toString().trim() ??
      _pickByKeyFragments(item, const [
        "start",
        "from",
        "begin",
      ])?.toString().trim();
  final rawEnd =
      _pickValue(item, const [
        "end_time",
        "end",
        "endTime",
        "finish_time",
        "finishTime",
        "to_time",
        "to",
        "toTime",
        "time_to",
        "timeTo",
        "lecture_end",
        "lecture_end_time",
        "end_at",
      ])?.toString().trim() ??
      _pickByKeyFragments(item, const [
        "end",
        "to",
        "finish",
      ])?.toString().trim();
  if (start != "--:--" && end != "--:--") {
    return "من ${_toDisplayHour(start)} إلى ${_toDisplayHour(end)}";
  }
  if (rawStart != null &&
      rawStart.isNotEmpty &&
      rawEnd != null &&
      rawEnd.isNotEmpty) {
    return "من $rawStart إلى $rawEnd";
  }
  if (rawStart != null && rawStart.isNotEmpty) return "تبدأ $rawStart";
  if (rawEnd != null && rawEnd.isNotEmpty) return "تنتهي $rawEnd";
  final fromSingleField = _extractRangeFromSingleField(item);
  if (fromSingleField != null)
    return "من ${fromSingleField[0]} إلى ${fromSingleField[1]}";
  if (start != "--:--") return "تبدأ ${_toDisplayHour(start)}";
  if (end != "--:--") return "تنتهي ${_toDisplayHour(end)}";
  return "ميعاد المحاضرة غير متاح";
}

String _formatDayLabel(String raw) {
  final text = _normalizeDigits(raw.trim());
  if (text.isEmpty) return "اليوم";
  final key = text.toLowerCase().replaceAll(RegExp(r"[\s_\-/]"), "");
  const map = <String, String>{
    "monday": "الاثنين",
    "mon": "الاثنين",
    "الاثنين": "الاثنين",
    "الإثنين": "الاثنين",
    "tuesday": "الثلاثاء",
    "tue": "الثلاثاء",
    "الثلاثاء": "الثلاثاء",
    "wednesday": "الأربعاء",
    "wed": "الأربعاء",
    "الاربعاء": "الأربعاء",
    "الأربعاء": "الأربعاء",
    "thursday": "الخميس",
    "thu": "الخميس",
    "الخميس": "الخميس",
    "friday": "الجمعة",
    "fri": "الجمعة",
    "الجمعة": "الجمعة",
    "saturday": "السبت",
    "sat": "السبت",
    "السبت": "السبت",
    "sunday": "الأحد",
    "sun": "الأحد",
    "الاحد": "الأحد",
    "الأحد": "الأحد",
  };
  final mapped = map[key];
  if (mapped != null) return mapped;
  final parsed = DateTime.tryParse(text);
  if (parsed == null) return raw.trim();
  return "${parsed.year}/${parsed.month.toString().padLeft(2, "0")}/${parsed.day.toString().padLeft(2, "0")}";
}

List<String>? _extractRangeFromSingleField(Map<String, dynamic> item) {
  const keys = [
    "time",
    "time_range",
    "range",
    "slot",
    "lecture_time",
    "session_time",
    "lectureTime",
    "sessionTime",
  ];
  for (final key in keys) {
    final raw = item[key]?.toString().trim();
    if (raw == null || raw.isEmpty) continue;
    final text = _normalizeDigits(raw);
    final matches = RegExp(r"\d{1,2}(?:[:\.]\d{2})?").allMatches(text);
    if (matches.length >= 2) {
      final s = _formatTime(matches.elementAt(0).group(0));
      final e = _formatTime(matches.elementAt(1).group(0));
      if (s != "--:--" && e != "--:--") return [s, e];
    }
  }
  return null;
}

String _formatTime(dynamic value) {
  if (value == null) return "--:--";

  if (value is num) {
    final n = value.toInt();
    if (n > 1000000000) {
      final ms = n > 100000000000 ? n : n * 1000;
      final dt = DateTime.fromMillisecondsSinceEpoch(ms);
      return _hhmm(dt.hour, dt.minute);
    }
    if (n >= 0 && n <= 2359) {
      final h = n ~/ 100;
      final m = n % 100;
      if (h <= 23 && m <= 59) return _hhmm(h, m);
    }
  }

  final text = _normalizeDigits(value.toString().trim());
  if (text.isEmpty) return "--:--";

  final parsedDate = DateTime.tryParse(text);
  if (parsedDate != null) return _hhmm(parsedDate.hour, parsedDate.minute);

  final upper = text.toUpperCase();
  final ampm = RegExp(
    r"^(\d{1,2})(?:([:\.])(\d{2})?)?\s*(AM|PM)$",
  ).firstMatch(upper);
  if (ampm != null) {
    var h = int.tryParse(ampm.group(1)!);
    final sep = ampm.group(2);
    final mmText = ampm.group(3);
    final marker = ampm.group(4);
    if (sep == ":" && mmText == null) return "--:--";
    final mm = int.tryParse(mmText ?? "00");
    if (h == null || mm == null || h < 1 || h > 12 || mm > 59) return "--:--";
    if (h == 12) h = 0;
    if (marker == "PM") h += 12;
    return _hhmm(h, mm);
  }

  final m = RegExp(
    r"^(\d{1,2})(?:[:\.](\d{2})(?:[:\.]\d{2})?)?$",
  ).firstMatch(text);
  if (m == null) return "--:--";
  final h = int.tryParse(m.group(1)!);
  final mm = int.tryParse(m.group(2) ?? "00");
  if (h == null || mm == null || h > 23 || mm > 59) return "--:--";
  return _hhmm(h, mm);
}

DateTime? _todayTime(dynamic value) {
  final hhmm = _formatTime(value);
  if (hhmm == "--:--") return null;
  final parts = hhmm.split(":");
  final h = int.tryParse(parts[0]);
  final mm = int.tryParse(parts[1]);
  if (h == null || mm == null) return null;
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day, h, mm);
}

bool _isLiveSession(Map<String, dynamic> item) {
  final day = item["day"]?.toString();
  if (day != null && day.trim().isNotEmpty && !_isToday(day)) return false;
  final start = _todayTime(
    _pickValue(item, const [
          "start_time",
          "start",
          "startTime",
          "begin_time",
          "beginTime",
          "from_time",
          "from",
          "fromTime",
          "time_from",
          "timeFrom",
        ]) ??
        _pickByKeyFragments(item, const ["start", "from", "begin"]),
  );
  final end = _todayTime(
    _pickValue(item, const [
          "end_time",
          "end",
          "endTime",
          "finish_time",
          "finishTime",
          "to_time",
          "to",
          "toTime",
          "time_to",
          "timeTo",
        ]) ??
        _pickByKeyFragments(item, const ["end", "to", "finish"]),
  );
  if (start == null || end == null) return false;
  final now = DateTime.now();
  return (now.isAtSameMomentAs(start) || now.isAfter(start)) &&
      now.isBefore(end);
}

int _scheduleSortComparator(dynamic a, dynamic b) {
  final today = DateTime.now().weekday;
  final ad = _dayNumber(a["day"]?.toString());
  final bd = _dayNumber(b["day"]?.toString());
  final ar = ad == null ? 99 : (ad - today + 7) % 7;
  final br = bd == null ? 99 : (bd - today + 7) % 7;
  if (ar != br) return ar.compareTo(br);
  final aStart =
      _pickValue(a, const [
        "start_time",
        "start",
        "startTime",
        "begin_time",
        "beginTime",
        "from_time",
        "from",
        "fromTime",
        "time_from",
        "timeFrom",
      ]) ??
      _pickByKeyFragments(a, const ["start", "from", "begin"]);
  final bStart =
      _pickValue(b, const [
        "start_time",
        "start",
        "startTime",
        "begin_time",
        "beginTime",
        "from_time",
        "from",
        "fromTime",
        "time_from",
        "timeFrom",
      ]) ??
      _pickByKeyFragments(b, const ["start", "from", "begin"]);
  return _timeMinutes(aStart).compareTo(_timeMinutes(bStart));
}

int _timeMinutes(dynamic value) {
  final hhmm = _formatTime(value);
  if (hhmm == "--:--") return 9999;
  final parts = hhmm.split(":");
  final h = int.tryParse(parts[0]);
  final mm = int.tryParse(parts[1]);
  if (h == null || mm == null) return 9999;
  return (h * 60) + mm;
}

bool _isToday(String day) {
  final d = _dayNumber(day);
  if (d == null) return false;
  return d == DateTime.now().weekday;
}

int? _dayNumber(String? raw) {
  if (raw == null) return null;
  final key = _normalizeDigits(
    raw.toLowerCase(),
  ).replaceAll(RegExp(r"[\s_\-/]"), "");
  const map = <String, int>{
    "monday": DateTime.monday,
    "mon": DateTime.monday,
    "الاثنين": DateTime.monday,
    "الإثنين": DateTime.monday,
    "tuesday": DateTime.tuesday,
    "tue": DateTime.tuesday,
    "الثلاثاء": DateTime.tuesday,
    "wednesday": DateTime.wednesday,
    "wed": DateTime.wednesday,
    "الاربعاء": DateTime.wednesday,
    "الأربعاء": DateTime.wednesday,
    "thursday": DateTime.thursday,
    "thu": DateTime.thursday,
    "الخميس": DateTime.thursday,
    "friday": DateTime.friday,
    "fri": DateTime.friday,
    "الجمعة": DateTime.friday,
    "saturday": DateTime.saturday,
    "sat": DateTime.saturday,
    "السبت": DateTime.saturday,
    "sunday": DateTime.sunday,
    "sun": DateTime.sunday,
    "الاحد": DateTime.sunday,
    "الأحد": DateTime.sunday,
  };
  return map[key];
}

String _hhmm(int hour, int minute) {
  return "${hour.toString().padLeft(2, "0")}:${minute.toString().padLeft(2, "0")}";
}

String _toDisplayHour(String hhmm) {
  if (hhmm == "--:--") return hhmm;
  final parts = hhmm.split(":");
  if (parts.length < 2) return hhmm;
  final h = int.tryParse(parts[0]);
  final m = int.tryParse(parts[1]);
  if (h == null || m == null) return hhmm;
  final h12 = h % 12 == 0 ? 12 : h % 12;
  return "${h12.toString().padLeft(2, "0")}:${m.toString().padLeft(2, "0")}";
}

String _normalizeDigits(String input) {
  const east = ["٠", "١", "٢", "٣", "٤", "٥", "٦", "٧", "٨", "٩"];
  const persian = ["۰", "۱", "۲", "۳", "۴", "۵", "۶", "۷", "۸", "۹"];
  var out = input;
  for (var i = 0; i < 10; i++) {
    out = out.replaceAll(east[i], "$i");
    out = out.replaceAll(persian[i], "$i");
  }
  return out;
}
