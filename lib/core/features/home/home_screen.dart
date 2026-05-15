import "dart:async";
import "dart:math" as math;
import "dart:ui";
import "package:bis_alazhar/app/theme_controller.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/user_avatar.dart";
import "package:bis_alazhar/app/theme.dart";
import "package:bis_alazhar/core/api/api_client.dart";
import "package:bis_alazhar/core/features/notifications/controllers/notifications_controller.dart";
import "package:bis_alazhar/core/features/notes/controllers/notes_controller.dart";
import "package:bis_alazhar/core/features/profile/controllers/profile_controller.dart";
import "package:bis_alazhar/core/storage/token_storage.dart";
import "package:firebase_auth/firebase_auth.dart";
import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:google_sign_in/google_sign_in.dart";
import "package:provider/provider.dart";
import "../auth/login_screen.dart";
import "../forum/forum_api.dart";
import "../forum/controllers/forum_subs_controller.dart";
import "../forum/forum_subs_screen.dart";
import "../assistant/assistant_chat_screen.dart";
import "../focus_mode/focus_blocker_service.dart";
import "../focus_mode/focus_interruption_screen.dart";
import "../focus_mode/focus_mode_screen.dart";
import "../notifications/notifications_screen.dart";
import "../profile/profile_api.dart";
import "../profile/profile_screen.dart";
import "../../api/endpoints.dart";
import "../study/repositories/schedule_repository_impl.dart";
import "../study/schedule_screen.dart";
import "../study/study_api.dart";
import "../study/years_screen.dart";
import "../gpa_calculator/gpa_calc.dart";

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
    final accent = colorScheme.secondary;
    final primary = colorScheme.primary;
    final surface = colorScheme.surface;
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
            boxShadow: [
              BoxShadow(
                color: primary.withAlpha(colorScheme.brightness == Brightness.dark ? 35 : 15),
                blurRadius: context.rs(30, min: 22, max: 40),
                offset: Offset(0, context.rs(16, min: 10, max: 22)),
              ),
              BoxShadow(
                color: Colors.black.withAlpha(colorScheme.brightness == Brightness.dark ? 76 : 25),
                blurRadius: context.rs(22, min: 16, max: 30),
                offset: Offset(0, context.rs(12, min: 8, max: 18)),
              ),
            ],
          ),
          child: DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(radius),
              // تحسين التدرج اللوني ليكون أكثر إشراقاً (Vibrant) ليحاكي تأثير البلور
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  surface.withAlpha(colorScheme.brightness == Brightness.dark ? 180 : 230),
                  Color.lerp(surface, accent, 0.08)!.withAlpha(colorScheme.brightness == Brightness.dark ? 160 : 210),
                  surface.withAlpha(colorScheme.brightness == Brightness.dark ? 180 : 230),
                ],
              ),
              boxShadow: [
                // إضافة توهج خفيف بلون الـ Primary لإعطاء حياة للشريط
                BoxShadow(
                  color: primary.withAlpha(30),
                  blurRadius: 20,
                  spreadRadius: -5,
                ),
                BoxShadow(
                  color: Colors.black.withAlpha(colorScheme.brightness == Brightness.dark ? 80 : 30),
                  blurRadius: 15,
                  offset: const Offset(0, 8),
                ),
              ],
              border: Border.all(
                color: colorScheme.onSurface.withAlpha(45),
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
                    surfaceColor: Colors.transparent, // جعلها شفافة لأننا رسمنا الخلفية في الـ DecoratedBox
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
                          label: "التنبيهات",
                          active: widget.selectedIndex == 1,
                          flex: widget.selectedIndex == 1 ? 2 : 1,
                          onTap: () => widget.onTabSelected(1),
                        ),
                        _PremiumNavItem(
                          icon: Icons.calendar_month_rounded,
                          label: "الجدول",
                          active: widget.selectedIndex == 2,
                          flex: widget.selectedIndex == 2 ? 2 : 1,
                          onTap: () => widget.onTabSelected(2),
                        ),
                        _PremiumNavItem(
                          icon: Icons.home_rounded,
                          label: "الرئيسية",
                          active: widget.selectedIndex == 0,
                          flex: widget.selectedIndex == 0 ? 2 : 1,
                          onTap: () => widget.onTabSelected(0),
                        ),
                        _PremiumAiNavItem(onTap: widget.onAiPressed),
                        _PremiumNavItem(
                          icon: Icons.person_rounded,
                          label: "حسابي",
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
    final accent = colorScheme.secondary;
    final inactive = colorScheme.onSurface.withAlpha(145);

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
                                          shadows: [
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
    final size = context.rs(48, min: 42, max: 54);

    return Expanded(
      child: Center(
        child: SizedBox.square(
          dimension: size,
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              customBorder: const CircleBorder(),
              splashColor: Colors.transparent,
              highlightColor: Colors.transparent,
              onTap: onTap,
              child: Ink(
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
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
                  border: Border.all(
                    color: Colors.white.withAlpha(104),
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
    final radius = Radius.circular(size.height / 2);
    final rect = Offset.zero & size;
    final rrect = RRect.fromRectAndRadius(rect.deflate(0.5), radius);

    // تم إزالة رسم الخلفية من هنا لأننا رسمناها في DecoratedBox الخارجي
    // لزيادة الأداء ومنع تداخل الألوان وتغميق الشريط.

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
      ..shader = LinearGradient(
        begin: Alignment.centerLeft,
        end: Alignment.centerRight,
        colors: [
          Color.lerp(primary, Colors.black, 0.12)!.withAlpha(224),
          Color.lerp(Color.lerp(primary, accent, 0.46), Colors.black, 0.15)!
              .withAlpha(232),
          Color.lerp(accent, Colors.black, 0.15)!.withAlpha(218),
        ],
      ).createShader(capsuleRect)
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 0.2);
    canvas.drawRRect(capsule, capsulePaint);

    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [Colors.white.withAlpha(72), Colors.white.withAlpha(0)],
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
            border: Border.all(color: colorScheme.primary.withAlpha(50), width: 1.5),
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
                "تغيير مظهر التطبيق",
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
                    "فهمت",
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w800,
                    ),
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
    const _HomeScheduleViewState(loading: false),
  );
  final ValueNotifier<int> _activePage = ValueNotifier(0);
  bool _loading = true;
  String? _token;
  String _scheduleScope = "guest";
  Map<String, dynamic>? _me;
  int _unreadCount = 0;
  List<String> _availableGroups = const ["A"];
  String _selectedGroup = "A";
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
      final previousGroup = _selectedGroup;
      final nextGroup = normalized.contains(previousGroup)
          ? previousGroup
          : normalized.first;
      if (!mounted) return false;
      setState(() {
        _availableGroups = normalized;
        _selectedGroup = nextGroup;
      });
      await TokenStorage.saveScheduleGroups(scope: scope, groups: normalized);
      await TokenStorage.saveScheduleGroup(scope: scope, group: nextGroup);
      return nextGroup != previousGroup;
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
    setState(() {
      _loading = true;
    });

    final token = await TokenStorage.getToken();
    if (token == null || token.isEmpty) {
      if (!mounted) return;
      setState(() {
        _loading = false;
      });
      _updateScheduleState(
        cards: const [],
        loading: false,
        error: "Session expired, please login again.",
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
      localError ??= "Failed to read cached schedule.";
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
      _refreshEnabledGroupsFromApi(token: token, scope: scope).then((changed) {
        if (changed) {
          unawaited(_loadScheduleForGroupDay());
        }
      }),
    );

    unawaited(
      _syncScheduleCardInBackground(
        token: token,
        scope: scope,
        group: _selectedGroup,
        showErrorIfEmpty: scheduleCards.isEmpty,
      ),
    );
  }

  Future<void> _loadScheduleForGroupDay() async {
    final token = _token ?? await TokenStorage.getToken();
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
        showErrorIfEmpty: !hasCachedSnapshot || _scheduleItems.isEmpty,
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
    final cached = await _scheduleRepository.getCachedSchedule(
      scope: scope,
      day: day,
      group: group,
    );
    final cards =
        (cached?.items ?? const [])
            .map((e) => e.toJson())
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
          ..sort(_scheduleSortComparator);
    return _CachedScheduleState(cards: cards, hasCache: cached != null);
  }

  Future<void> _syncScheduleCardInBackground({
    required String token,
    required String scope,
    required String group,
    required bool showErrorIfEmpty,
  }) async {
    try {
      final result = await _scheduleRepository.syncSchedule(
        token: token,
        scope: scope,
        day: _todayDayKey(),
        group: group,
      );
      if (!mounted) return;
      final nextCards =
          result.items
              .map((e) => e.toJson())
              .whereType<Map>()
              .map((e) => Map<String, dynamic>.from(e))
              .toList()
            ..sort(_scheduleSortComparator);
      if (nextCards.isNotEmpty) {
        if (_pageController.hasClients) _pageController.jumpToPage(0);
        if (_activePage.value != 0) {
          _setActivePage(0);
        }
      }
      _updateScheduleState(cards: nextCards, loading: false, error: null);
    } catch (_) {
      if (!mounted) return;
      _updateScheduleState(
        loading: false,
        error: showErrorIfEmpty && _scheduleItems.isEmpty
            ? "فشل تحميل الجدول"
            : null,
        keepError: !(showErrorIfEmpty && _scheduleItems.isEmpty),
      );
    }
  }

  void _openProfile() {
    HapticFeedback.lightImpact();
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => _buildProfileTab()));
  }

  void _openSchedule() {
    HapticFeedback.lightImpact();
    Navigator.push(
      context,
      MaterialPageRoute(builder: (_) => const ScheduleScreen()),
    ).then((_) {
      if (mounted) {
        // ننتظر قليلاً حتى ينتهي أنميشن الرجوع قبل البدء في التحميل الثقيل
        Future.delayed(const Duration(milliseconds: 300), () => _loadHomeData());
      }
    });
  }

  void _openNotifications() {
    HapticFeedback.lightImpact();
    Navigator.of(
      context,
    ).push(MaterialPageRoute(builder: (_) => const NotificationsScreen()));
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
    try {
      ForumApi.clearSubsCache();
      await context.read<NotesController>().clearAll().catchError((_) {});
      await context.read<NotificationsController>().clearAll().catchError((_) {});
      await context.read<ProfileController>().clearAll().catchError((_) {});
      await FirebaseAuth.instance.signOut().catchError((_) {});
      await GoogleSignIn.instance.signOut().catchError((_) {});
      await TokenStorage.clear();
    } catch (e) {
      debugPrint("LOGOUT ERROR: $e");
    } finally {
      if (!mounted) return;
      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginScreen()),
        (_) => false,
      );
    }
  }

  String get _firstName {
    final raw =
        (_me?["full_name"] ?? _me?["name"] ?? _me?["username"] ?? "الطالب")
            .toString()
            .trim();
    if (raw.isEmpty) return "الطالب";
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
                const NotificationsScreen(),
                const ScheduleScreen(),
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
    final sectionSpacing = context.rs(14, min: 8, max: 18);
    final itemSpacing = context.rs(8, min: 6, max: 10);
    final dotSpacing = context.rs(6, min: 3, max: 8);
    final horizontalPadding = context.rs(14, min: 10, max: 18);
    final contentPadding = EdgeInsets.only(
      top: context.rs(10, min: 8, max: 14),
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
                    Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 430),
                        child: Padding(
                          padding: EdgeInsets.symmetric(
                            horizontal: horizontalPadding,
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
                                      SizedBox(height: itemSpacing),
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
                                  "الخدمات السريعة",
                                  style: TextStyle(
                                    color: Theme.of(context).colorScheme.onSurface,
                                    fontSize: context.sp(18, min: 15, max: 20),
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                              SizedBox(height: itemSpacing),
                              _ActionCard(
                                title: "المواد الدراسية",
                                subtitle: "تصفح الملفات والملخصات",
                                icon: Icons.auto_stories_rounded,
                                iconColor: const Color(0xFF3A82FF), // Electric Blue
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const YearsScreen(),
                                  ),
                                ),
                              ),
                              SizedBox(height: itemSpacing),
                              _ActionCard(
                                title: "مجتمع الطلاب",
                                subtitle: "ناقش وتواصل مع زملائك",
                                icon: Icons.forum_rounded,
                                iconColor: const Color(0xFF8B5CF6), // Vibrant Violet
                                onTap: () {
                                  unawaited(
                                    context
                                        .read<ForumSubsController>()
                                        .ensureLoaded(),
                                  );
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) => const ForumSubsScreen(),
                                    ),
                                  );
                                },
                              ),
                              SizedBox(height: itemSpacing),
                              _ActionCard(
                                title: "حاسبة المعدل",
                                subtitle: "احسب معدلك التراكمي بسهولة",
                                icon: Icons.calculate_rounded,
                                iconColor: const Color(0xFF10B981), // Vibrant Emerald
                                onTap: () => Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const GpaCalculatorScreen(),
                                  ),
                                ),
                              ),
                              SizedBox(height: itemSpacing),
                            ],
                          ),
                        ),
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
    final dockWidth = ((screenWidth - (horizontalInset * 2)) * widthFactor)
        .clamp(286.0, 418.0)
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
              Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const AssistantChatScreen()),
              );
            },
          ),
        ),
      ),
    );
  }

  double _dockBottomPadding(BuildContext context) {
    return context.rs(14, min: 10, max: 20);
  }

  Widget _buildProfileTab() {
    final token = _token;
    if (token == null || token.isEmpty) {
      return Stack(
        children: [
          const AuroraBackground(),
          Center(
            child: _loading
                ? CircularProgressIndicator(color: Theme.of(context).colorScheme.primary)
                : Text(
                    "تعذر تحميل الملف الشخصي",
                    style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
                  ),
          ),
        ],
      );
    }

    return ProfileScreen(api: _profileApi, token: token);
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
              "أهلاً بك $_firstName",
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

  Widget _buildThemeToggleButton(double size) {
    final themeController = context.watch<ThemeController>();
    return GestureDetector(
      onTap: () {
        HapticFeedback.mediumImpact();
        themeController.toggleTheme();
      },
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: Theme.of(context).colorScheme.surface,
          border: Border.all(color: Theme.of(context).colorScheme.onSurface.withAlpha(26)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(themeController.isDarkMode ? 40 : 15),
              blurRadius: 8,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Icon(
          themeController.isDarkMode ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
          size: context.rs(20, min: 17, max: 22),
          color: Theme.of(context).colorScheme.onSurface.withAlpha(180),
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
                color: const Color(0xFF2BDC77),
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
              color: colorScheme.surface,
              border: Border.all(color: colorScheme.onSurface.withAlpha(26)),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withAlpha(colorScheme.brightness == Brightness.dark ? 40 : 15),
                  blurRadius: 8,
                  offset: const Offset(0, 4),
                ),
              ],
            ),
            child: Icon(
              Icons.notifications_rounded,
              size: context.rs(20, min: 17, max: 22),
              color: colorScheme.onSurface.withAlpha(180),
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
                  color: Color(0xFFFF4D6D),
                  shape: BoxShape.circle,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSectionHeader() {
    return Row(
      children: [
        TextButton(
          onPressed: _openSchedule,
          style: TextButton.styleFrom(
            foregroundColor: const Color(0xFF3892FF),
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
                "عرض الجدول",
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
                "GROUP $group",
                style: TextStyle(color: Theme.of(context).colorScheme.onSurface),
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
            color: Theme.of(context).colorScheme.surface,
            borderRadius: BorderRadius.circular(
              context.rs(14, min: 10, max: 16),
            ),
            border: Border.all(color: Theme.of(context).colorScheme.onSurface.withAlpha(18)),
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
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF315EED).withAlpha(30),
                    blurRadius: context.rs(24),
                    offset: Offset(0, context.rs(12)),
                  ),
                ],
              ),
              child: Center(
                child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary),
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
                    color: Colors.white.withAlpha(180),
                    size: context.rs(40, min: 32, max: 44),
                  ),
                  SizedBox(height: context.rs(12, min: 8, max: 14)),
                  Text(
                    "لا يوجد محاضرات الان",
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: context.sp(17, min: 14, max: 19),
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  SizedBox(height: context.rs(8, min: 6, max: 10)),
                  Text(
                    "استمتع بوقتك",
                    style: TextStyle(
                      color: Colors.white.withAlpha(155),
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
        physics: const ClampingScrollPhysics(), // منع التمطيط والحفاظ على الأبعاد عند الأطراف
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
        color: const Color(0xFFFFB44A).withAlpha(isDark ? 24 : 40),
        borderRadius: BorderRadius.circular(context.rs(14, min: 10, max: 16)),
        border: Border.all(color: const Color(0xFFFFB44A).withAlpha(isDark ? 90 : 120)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.info_outline_rounded,
            color: isDark ? const Color(0xFFFFD18A) : const Color(0xFFB45309),
            size: context.rs(19, min: 16, max: 21),
          ),
          SizedBox(width: context.rs(8, min: 6, max: 10)),
          Expanded(
            child: Text(
              message,
              style: TextStyle(
                color: isDark ? const Color(0xFFFFD18A) : const Color(0xFFB45309),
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
    return BoxDecoration(
      borderRadius: BorderRadius.circular(context.rs(36, min: 28, max: 40)),
      gradient: LinearGradient(
        begin: Alignment.topRight,
        end: Alignment.bottomLeft,
        colors: [
          colorScheme.surface,
          Color.lerp(colorScheme.surface, colorScheme.primary, 0.05)!,
        ],
      ),
      border: Border.all(color: colorScheme.onSurface.withAlpha(20)),
    );
  }
}

bool _isCompactHomeWidth(BuildContext context) {
  return MediaQuery.sizeOf(context).width <= 360;
}

double _homeCardHeight(BuildContext context) {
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
    final compact = _isCompactHomeWidth(context);
    final cardRadius = context.rs(36, min: 28, max: 40);
    final iconCircle = context.rs(
      compact ? 44 : 48,
      min: compact ? 34 : 40,
      max: compact ? 48 : 52,
    );
    final subjectSize = compact
        ? context.sp(24, min: 18, max: 28)
        : context.sp(30, min: 22, max: 32);
    final labelSize = compact
        ? context.sp(12, min: 10, max: 13)
        : context.sp(13, min: 11, max: 14);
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
          gradient: LinearGradient(
            begin: Alignment.topRight,
            end: Alignment.bottomLeft,
            colors: [
              colorScheme.surface,
              Color.lerp(colorScheme.surface, colorScheme.primary, 0.05)!,
            ],
          ),
          border: Border.all(color: colorScheme.onSurface.withAlpha(25)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withAlpha(colorScheme.brightness == Brightness.dark ? 80 : 25),
              blurRadius: 25,
              spreadRadius: 1,
              offset: Offset(0, context.rs(12)),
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
                      color: colorScheme.surface.withAlpha(150),
                      borderRadius: BorderRadius.circular(
                        context.rs(12, min: 10, max: 14),
                      ),
                      border: Border.all(color: colorScheme.onSurface.withAlpha(20)),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Directionality(
                          textDirection:
                              RegExp(r"\d").hasMatch(
                                _normalizeDigits(_formatDayLabel(day)),
                              )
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
                      color: const Color(0xFFFFD200),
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
                    color: colorScheme.onSurface,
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
                    color: colorScheme.onSurface.withAlpha(165),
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
                    color: colorScheme.secondary.withAlpha(30),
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
    final compact = _isCompactHomeWidth(context);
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
        color: colorScheme.surface.withAlpha(150),
        borderRadius: BorderRadius.circular(
          context.rs(dense ? 18 : 22, min: 14, max: 26),
        ),
        border: Border.all(color: colorScheme.onSurface.withAlpha(10)),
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
                color: colorScheme.onSurface.withAlpha(100),
              ),
              SizedBox(width: context.rs(4, min: 3, max: 5)),
              Text(
                title,
                style: TextStyle(
                  color: colorScheme.onSurface.withAlpha(142),
                  fontSize: context.sp(dense ? 10 : 11, min: 9, max: 12),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          SizedBox(height: context.rs(4, min: 2, max: 5)),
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
                color: colorScheme.onSurface.withAlpha(200),
                fontSize: context.sp(dense ? 13 : 14, min: 11, max: 15),
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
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
    final compact = _isCompactHomeWidth(context);
    final itemHeight = context.rs(84, min: 72, max: 92);
    final cardRadius = context.rs(24, min: 18, max: 28);
    final tapRadius = context.rs(30, min: 22, max: 32);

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
            gradient: LinearGradient(
              begin: Alignment.topRight,
              end: Alignment.bottomLeft,
              colors: [
                colorScheme.surface,
                Color.lerp(colorScheme.surface, colorScheme.primary, 0.04)!,
              ],
            ),
            border: Border.all(
              color: colorScheme.onSurface.withAlpha(colorScheme.brightness == Brightness.dark ? 30 : 15),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(colorScheme.brightness == Brightness.dark ? 50 : 18),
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
                        color: colorScheme.onSurface,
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
                        color: colorScheme.onSurface.withAlpha(148),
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
                  color: colorScheme.onSurface.withAlpha(10),
                ),
                child: Icon(
                  Icons.chevron_left_rounded,
                  color: colorScheme.onSurface.withAlpha(150),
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
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              iconColor.withAlpha(colorScheme.brightness == Brightness.dark ? 65 : 45),
              iconColor.withAlpha(colorScheme.brightness == Brightness.dark ? 25 : 15),
            ],
          ),
          border: Border.all(
            color: iconColor.withAlpha(colorScheme.brightness == Brightness.dark ? 100 : 60),
            width: 1.5,
          ),
        ),
        child: Center(
          child: Stack(
            alignment: Alignment.center,
            children: [
              // الضل الملون للأيقونة ليعطي عمق 3D
              Transform.translate(
                offset: const Offset(0, 3),
                child: Icon(
                  icon,
                  color: iconColor.withAlpha(colorScheme.brightness == Brightness.dark ? 80 : 40),
                  size: context.rs(32, min: 28, max: 36),
                ),
              ),
              // الأيقونة الأساسية مع تدرج لوني (تأثير التجسيم)
              ShaderMask(
                shaderCallback: (bounds) => LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    colorScheme.brightness == Brightness.dark ? Colors.white : Colors.white.withAlpha(200),
                    iconColor,
                  ],
                ).createShader(bounds),
                child: Icon(
                  icon,
                  color: Colors.white,
                  size: context.rs(30, min: 26, max: 34),
                ),
              ),
            ],
          ),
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
        cacheWidth: (imageSize * MediaQuery.of(context).devicePixelRatio).round(),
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

int _scheduleSortComparator(Map<String, dynamic> a, Map<String, dynamic> b) {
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
