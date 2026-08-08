import "dart:async" show unawaited;
import "package:bis_alazhar/app/theme_tokens.dart";
import "package:bis_alazhar/core/api/api_client.dart";
import "package:bis_alazhar/core/features/admin/admin_api.dart";
import "package:bis_alazhar/core/features/admin/widgets/admin_stat_card.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "package:hive_flutter/hive_flutter.dart";
import "package:flutter/material.dart";

// ────────────────────────────────────────────
// Admin Shell — Main entry point
// ────────────────────────────────────────────

class AdminDashboardScreen extends StatefulWidget {
  const AdminDashboardScreen({super.key});

  @override
  State<AdminDashboardScreen> createState() => _AdminDashboardScreenState();
}

class _AdminDashboardScreenState extends State<AdminDashboardScreen> {
  int _selectedIndex = 0;
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  static const _tabs = [
    _TabDef("الرئيسية", Icons.dashboard_rounded),
    _TabDef("المستخدمين", Icons.people_rounded),
    _TabDef("الملاحظات", Icons.description_rounded),
    _TabDef("الطلبات", Icons.shopping_cart_rounded),
    _TabDef("المنتدى", Icons.forum_rounded),
    _TabDef("الإشعارات", Icons.notifications_rounded),
    _TabDef("الجدول", Icons.calendar_month_rounded),
  ];

  @override
  Widget build(BuildContext context) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        key: _scaffoldKey,
        appBar: _buildAppBar(),
        drawer: _buildDrawer(),
        body: IndexedStack(
        index: _selectedIndex,
        children: const [
          _DashboardTab(),
          _UsersTab(),
          _NotesTab(),
          _OrdersTab(),
          _ForumTab(),
          _NotificationsTab(),
          _ScheduleTab(),
        ],
      ),
      ),
    );
  }

  PreferredSizeWidget _buildAppBar() {
    final tab = _tabs[_selectedIndex];
    return AppBar(
      title: Text(tab.label),
      leading: IconButton(
        icon: Icon(Icons.menu_rounded, size: context.rs(20, min: 18, max: 22)),
        onPressed: () => _scaffoldKey.currentState?.openDrawer(),
      ),
      actions: [
        IconButton(
          icon: Icon(Icons.arrow_forward_ios_rounded, size: context.rs(18, min: 16, max: 20)),
          onPressed: () => Navigator.pop(context),
        ),
      ],
    );
  }

  Widget _buildDrawer() {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return Drawer(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      child: SafeArea(
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Column(
            children: [
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(context.rs(24, min: 18, max: 28)),
                decoration: BoxDecoration(
                  gradient: isDark ? AppGradients.cardGradient : LinearGradient(
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                    colors: [colorScheme.surface, Color.lerp(colorScheme.surface, colorScheme.primary, 0.06)!],
                  ),
                  border: Border(bottom: BorderSide(color: colorScheme.onSurface.withAlpha(15))),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Container(
                      width: context.rs(48, min: 40, max: 54),
                      height: context.rs(48, min: 40, max: 54),
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(context.rs(16)),
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF7C3AED), Color(0xFFA78BFA)],
                        ),
                      ),
                      child: Icon(Icons.admin_panel_settings_rounded, color: Colors.white, size: context.rs(26, min: 22, max: 30)),
                    ),
                    SizedBox(height: context.rs(12, min: 8, max: 16)),
                    Text(
                      "لوحة التحكم",
                      style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(20, min: 17, max: 23), fontWeight: FontWeight.w800),
                    ),
                    Text(
                      "إدارة المنصة بالكامل",
                      style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(13, min: 11, max: 14)),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: ListView(
                  padding: EdgeInsets.symmetric(vertical: context.rs(8)),
                  children: List.generate(_tabs.length, (i) {
                    final tab = _tabs[i];
                    final selected = i == _selectedIndex;
                    return Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: context.rs(10, min: 6, max: 14),
                        vertical: context.rs(3, min: 2, max: 5),
                      ),
                      child: Material(
                        color: selected
                            ? colorScheme.primary.withAlpha(isDark ? 25 : 15)
                            : Colors.transparent,
                        borderRadius: BorderRadius.circular(context.rs(14, min: 10, max: 18)),
                        child: InkWell(
                          borderRadius: BorderRadius.circular(context.rs(14, min: 10, max: 18)),
                          onTap: () {
                            setState(() => _selectedIndex = i);
                            Navigator.pop(context);
                          },
                          child: Padding(
                            padding: EdgeInsets.symmetric(
                              horizontal: context.rs(14, min: 10, max: 16),
                              vertical: context.rs(13, min: 10, max: 15),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  tab.icon,
                                  size: context.rs(22, min: 19, max: 24),
                                  color: selected ? colorScheme.primary : colorScheme.onSurface.withAlpha(150),
                                ),
                                SizedBox(width: context.rs(12, min: 8, max: 14)),
                                Expanded(
                                  child: Text(
                                    tab.label,
                                    style: TextStyle(
                                      color: selected ? colorScheme.primary : colorScheme.onSurface.withAlpha(180),
                                      fontSize: context.sp(14, min: 12, max: 16),
                                      fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                                    ),
                                  ),
                                ),
                                if (selected)
                                  Container(
                                    width: context.rs(6, min: 4, max: 7),
                                    height: context.rs(6, min: 4, max: 7),
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: colorScheme.primary,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  }),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _TabDef {
  final String label;
  final IconData icon;
  const _TabDef(this.label, this.icon);
}

// ────────────────────────────────────────────
// Dashboard Tab
// ────────────────────────────────────────────

class _DashboardTab extends StatefulWidget {
  const _DashboardTab();
  @override
  State<_DashboardTab> createState() => _DashboardTabState();
}

class _DashboardTabState extends State<_DashboardTab> {
  final AdminApi _api = AdminApi(ApiClient.dio);
  static const _cacheBoxName = "admin_dashboard_cache";
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _stats;
  Map<String, dynamic>? _scheduleStats;
  Map<String, dynamic>? _analytics;

  @override
  void initState() {
    super.initState();
    _hydrateThenLoad();
  }

  Future<void> _hydrateThenLoad() async {
    // Show cached data immediately (zero network)
    try {
      final box = await Hive.openBox(_cacheBoxName);
      final cached = box.get("dashboard");
      if (cached is Map) {
        if (!mounted) return;
        setState(() {
          _stats = _asStringMap(cached["stats"]);
          _scheduleStats = _asStringMap(cached["schedule"]);
          _analytics = _asStringMap(cached["analytics"]);
          _loading = false;
        });
      }
    } catch (_) {}

    // Then refresh in background
    _load();
  }

  static Map<String, dynamic>? _asStringMap(dynamic value) {
    if (value is Map<String, dynamic>) return value;
    if (value is Map) return Map<String, dynamic>.from(value);
    return null;
  }

  Future<void> _saveCache(Map<String, dynamic> stats, Map<String, dynamic>? schedule, Map<String, dynamic>? analytics) async {
    try {
      final box = await Hive.openBox(_cacheBoxName);
      await box.put("dashboard", {
        "stats": stats,
        "schedule": schedule,
        "analytics": analytics,
        "updated_at": DateTime.now().millisecondsSinceEpoch,
      });
    } catch (_) {}
  }

  Future<void> _load() async {
    setState(() { _error = null; if (_stats == null) _loading = true; });
    try {
      final results = await Future.wait([
        _api.getDashboardStats(),
        _api.getScheduleStats(),
        _api.getDashboardAnalytics(),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = results[0];
        _scheduleStats = results[1];
        _analytics = results[2];
        _loading = false;
      });
      unawaited(_saveCache(results[0], results[1], results[2]));
    } catch (e) {
      if (!mounted) return;
      if (_stats == null) setState(() { _error = "تعذر تحميل الإحصائيات"; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return Center(child: CircularProgressIndicator(color: Theme.of(context).colorScheme.primary));
    if (_error != null) return _buildError();

    final s = _stats ?? {};
    return Directionality(
      textDirection: TextDirection.rtl,
      child: RefreshIndicator(
        onRefresh: _load,
        color: Theme.of(context).colorScheme.primary,
        child: ListView(
          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
          padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
          children: [
            _buildWelcomeBanner(s),
            SizedBox(height: context.rs(18)),
            _buildSectionTitle("الإحصائيات الرئيسية"),
            SizedBox(height: context.rs(12)),
            _buildMainStatsGrid(s),
            SizedBox(height: context.rs(22)),
            _buildSectionTitle("التفاصيل"),
            SizedBox(height: context.rs(12)),
            _buildDetailCards(s),
            SizedBox(height: context.rs(22)),
            _buildSectionTitle("توزيع الطلاب"),
            SizedBox(height: context.rs(12)),
            _buildDistributionCards(s),
            SizedBox(height: context.rs(22)),
            _buildSectionTitle("تحليلات الاستخدام"),
            SizedBox(height: context.rs(12)),
            _buildAnalyticsCard(_analytics),
            SizedBox(height: context.rs(22)),
            _buildSectionTitle("إحصائيات الجدول"),
            SizedBox(height: context.rs(12)),
            _buildScheduleStatsCard(_scheduleStats),
            SizedBox(height: context.rs(22)),
            _buildSectionTitle("آخر النشاطات"),
            SizedBox(height: context.rs(12)),
            _buildRecentActivity(s),
            SizedBox(height: context.rs(80)),
          ],
        ),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.error_outline_rounded, size: context.rs(48), color: AppColors.danger),
          SizedBox(height: context.rs(12)),
          Text(_error!, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: context.sp(16))),
          SizedBox(height: context.rs(16)),
          FilledButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text("إعادة المحاولة")),
        ],
      ),
    );
  }

  Widget _buildWelcomeBanner(Map<String, dynamic> s) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return Container(
      padding: EdgeInsets.all(context.rs(22, min: 16, max: 26)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(32, min: 28, max: 40)),
        gradient: isDark ? AppGradients.cardGradient : LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [colorScheme.surface, Color.lerp(colorScheme.surface, colorScheme.primary, 0.06)!],
        ),
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(18)),
        boxShadow: isDark ? AppShadows.cardShadow : [BoxShadow(color: Colors.black.withAlpha(15), blurRadius: 20, offset: const Offset(0, 10))],
      ),
      child: Row(
        children: [
          Container(
            width: context.rs(52, min: 44, max: 58),
            height: context.rs(52, min: 44, max: 58),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(context.rs(18)),
              gradient: const LinearGradient(colors: [Color(0xFF2F6BFF), Color(0xFF45CFFF)]),
            ),
            child: Icon(Icons.admin_panel_settings_rounded, color: Colors.white, size: context.rs(28)),
          ),
          SizedBox(width: context.rs(14)),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text("مركز القيادة", style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(22, min: 18, max: 25), fontWeight: FontWeight.w800)),
                Text("${s["users"]} مستخدم • ${s["posts"]} منشور • ${s["orders"]} طلب", style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(13, min: 11, max: 14))),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: context.rs(12), vertical: context.rs(6)),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(100), color: AppColors.success.withAlpha(isDark ? 25 : 20)),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(width: context.rs(8), height: context.rs(8), decoration: const BoxDecoration(shape: BoxShape.circle, color: AppColors.success)),
                SizedBox(width: context.rs(6)),
                Text("متصل", style: TextStyle(color: AppColors.success, fontSize: context.sp(12), fontWeight: FontWeight.w700)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildMainStatsGrid(Map<String, dynamic> s) {
    return LayoutBuilder(
      builder: (_, constraints) {
        return Column(
          children: [
            Row(children: [
              Expanded(child: AdminStatCard(title: "المستخدمين", value: "${s["users"]}", icon: Icons.people_rounded, gradient: const [Color(0xFF2F6BFF), Color(0xFF45CFFF)])),
              SizedBox(width: context.rs(10)),
              Expanded(child: AdminStatCard(title: "الأدمنز", value: "${s["admins"]}", icon: Icons.shield_rounded, gradient: const [Color(0xFF7C3AED), Color(0xFFA78BFA)])),
            ]),
            SizedBox(height: context.rs(10)),
            Row(children: [
              Expanded(child: AdminStatCard(title: "الملاحظات", value: "${s["notes"]}", subtitle: "${s["available_notes"]} متاحة • ${s["sold_notes"]} مباعة", icon: Icons.description_rounded, gradient: const [Color(0xFF00B894), Color(0xFF55EFC4)])),
              SizedBox(width: context.rs(10)),
              Expanded(child: AdminStatCard(title: "الطلبات", value: "${s["orders"]}", subtitle: "${s["orders_today"]} اليوم", icon: Icons.shopping_cart_rounded, gradient: const [Color(0xFFF97316), Color(0xFFFCD34D)])),
            ]),
            SizedBox(height: context.rs(10)),
            Row(children: [
              Expanded(child: AdminStatCard(title: "المنشورات", value: "${s["posts"]}", subtitle: "${s["comments"]} تعليق • ${s["votes"]} تصويت", icon: Icons.forum_rounded, gradient: const [Color(0xFFE84393), Color(0xFFFD79A8)])),
              SizedBox(width: context.rs(10)),
              Expanded(child: AdminStatCard(title: "المجتمعات", value: "${s["subs"]}", subtitle: "${s["subjects"]} مادة • ${s["files"]} ملف", icon: Icons.hub_rounded, gradient: const [Color(0xFF0EA5E9), Color(0xFF38BDF8)])),
            ]),
          ],
        );
      },
    );
  }

  Widget _buildDetailCards(Map<String, dynamic> s) {
    return Row(
      children: [
        Expanded(child: _detailCard("الإشعارات", "${s["notifications"]}", "${s["unread_notifications"]} غير مقروءة", Icons.notifications_active_rounded, const Color(0xFFFF5A72))),
        SizedBox(width: context.rs(10)),
        Expanded(child: _detailCard("الإعلانات", "${s["announcements"]}", "رسائل منبثقة", Icons.campaign_rounded, const Color(0xFFF59E0B))),
      ],
    );
  }

  Widget _detailCard(String title, String value, String sub, IconData icon, Color c) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 30)),
        gradient: isDark ? AppGradients.cardGradient : LinearGradient(
          begin: Alignment.topRight,
          end: Alignment.bottomLeft,
          colors: [colorScheme.surface, Color.lerp(colorScheme.surface, c, 0.04)!],
        ),
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
        boxShadow: isDark ? AppShadows.cardShadow : [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: context.rs(36), height: context.rs(36),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(12)), color: c.withAlpha(25)),
            child: Icon(icon, color: c, size: context.rs(18)),
          ),
          SizedBox(height: context.rs(10)),
          Text(value, style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(26, min: 22, max: 30), fontWeight: FontWeight.w800)),
          Text(title, style: TextStyle(color: colorScheme.onSurface.withAlpha(160), fontSize: context.sp(13), fontWeight: FontWeight.w600)),
          Text(sub, style: TextStyle(color: colorScheme.onSurface.withAlpha(120), fontSize: context.sp(11))),
        ],
      ),
    );
  }

  Widget _buildDistributionCards(Map<String, dynamic> s) {
    final yearDist = _asStringMap(s["year_distribution"]) ?? {};
    final groupDist = _asStringMap(s["group_distribution"]) ?? {};

    return Column(
      children: [
        _distChart("السنة الدراسية", yearDist, const [Color(0xFF2F6BFF), Color(0xFF45CFFF), Color(0xFF00B894), Color(0xFFF97316)]),
        SizedBox(height: context.rs(12)),
        _distChart("المجموعة", groupDist, const [Color(0xFF7C3AED), Color(0xFFE84393), Color(0xFF0EA5E9), Color(0xFFF59E0B)]),
      ],
    );
  }

  Widget _distChart(String title, Map<String, dynamic> data, List<Color> colors) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final entries = data.entries.toList();
    final total = entries.fold<int>(0, (sum, e) => sum + (e.value is int ? e.value as int : 0));
    if (total == 0) return const SizedBox.shrink();

    return Container(
      padding: EdgeInsets.all(context.rs(18, min: 14, max: 22)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 30)),
        gradient: isDark ? AppGradients.cardGradient : LinearGradient(
          begin: Alignment.topRight, end: Alignment.bottomLeft,
          colors: [colorScheme.surface, Color.lerp(colorScheme.surface, colors.first, 0.04)!],
        ),
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
        boxShadow: isDark ? AppShadows.cardShadow : [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(14), fontWeight: FontWeight.w700)),
          SizedBox(height: context.rs(12)),
          ...List.generate(entries.length, (i) {
            final entry = entries[i];
            final val = entry.value is int ? entry.value as int : 0;
            final pct = total > 0 ? val / total : 0.0;
            final c = colors[i % colors.length];
            return Padding(
              padding: EdgeInsets.only(bottom: context.rs(8)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(child: Text("${entry.key}: $val", style: TextStyle(color: colorScheme.onSurface.withAlpha(180), fontSize: context.sp(12)))),
                      Text("${(pct * 100).toStringAsFixed(0)}%", style: TextStyle(color: colorScheme.onSurface.withAlpha(140), fontSize: context.sp(11))),
                    ],
                  ),
                  SizedBox(height: context.rs(4)),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(4),
                    child: LinearProgressIndicator(
                      value: pct,
                      minHeight: context.rs(8, min: 6, max: 10),
                      backgroundColor: c.withAlpha(30),
                      valueColor: AlwaysStoppedAnimation(c),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  Widget _buildAnalyticsCard(Map<String, dynamic>? a) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    if (a == null) return const SizedBox.shrink();

    final today = _asStringMap(a["today"]) ?? {};
    final dau = today["dau"] ?? today["unique_users"] ?? 0;
    final wau = a["wau"] ?? 0;
    final mau = a["mau"] ?? 0;
    final yau = a["yau"] ?? 0;
    final growth = a["growth_rate"] ?? 0;
    final allTime = a["all_time_sessions"] ?? 0;

    final daily = _asStringMap(a["daily_last_30_days"]) ?? {};
    final actions = _asStringMap(a["action_breakdown"]) ?? {};
    final yearDist = _asStringMap(a["year_distribution"]) ?? {};
    final groupDist = _asStringMap(a["group_distribution"]) ?? {};

    final hasData = dau > 0 || allTime > 0;

    return Column(
      children: [
        // ── بطاقة المستخدمين النشطين ──
        Container(
          padding: EdgeInsets.all(context.rs(18, min: 14, max: 22)),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 30)),
            gradient: isDark ? AppGradients.cardGradient : LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [colorScheme.surface, Color.lerp(colorScheme.surface, const Color(0xFF2F6BFF), 0.06)!]),
            border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
            boxShadow: isDark ? AppShadows.cardShadow : [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 14, offset: const Offset(0, 6))],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(children: [
                Icon(Icons.people_rounded, color: const Color(0xFF2F6BFF), size: context.rs(18)),
                SizedBox(width: context.rs(6)),
                Text("المستخدمين النشطين", style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(15), fontWeight: FontWeight.w800)),
              ]),
              SizedBox(height: context.rs(14)),
              if (!hasData)
                _emptyState("لا توجد بيانات كافية بعد. سيتم عرض الإحصائيات تلقائياً مع استخدام التطبيق.")
              else ...[
                Row(
                  children: [
                    _statChip("اليوم", "$dau", "مستخدم", const Color(0xFF0EA5E9)),
                    SizedBox(width: context.rs(8)),
                    _statChip("آخر ٧ أيام", "$wau", "مستخدم", const Color(0xFF00B894)),
                    SizedBox(width: context.rs(8)),
                    _statChip("آخر ٣٠ يوم", "$mau", "مستخدم", const Color(0xFF7C3AED)),
                    SizedBox(width: context.rs(8)),
                    _statChip("آخر سنة", "$yau", "مستخدم", const Color(0xFFF97316)),
                  ],
                ),
                SizedBox(height: context.rs(10)),
                Row(children: [
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: context.rs(10), vertical: context.rs(4)),
                    decoration: BoxDecoration(borderRadius: BorderRadius.circular(100), color: (growth is num && growth >= 0) ? AppColors.success.withAlpha(25) : AppColors.danger.withAlpha(25)),
                    child: Row(mainAxisSize: MainAxisSize.min, children: [
                      Icon((growth is num && growth >= 0) ? Icons.trending_up_rounded : Icons.trending_down_rounded, size: context.rs(14), color: (growth is num && growth >= 0) ? AppColors.success : AppColors.danger),
                      SizedBox(width: context.rs(4)),
                      Text("${growth is num ? growth.toStringAsFixed(1) : "0"}% عن الشهر الماضي", style: TextStyle(color: (growth is num && growth >= 0) ? AppColors.success : AppColors.danger, fontSize: context.sp(11), fontWeight: FontWeight.w600)),
                    ]),
                  ),
                  const Spacer(),
                  Text("كل الوقت: $allTime زيارة", style: TextStyle(color: colorScheme.onSurface.withAlpha(100), fontSize: context.sp(11))),
                ]),
              ],
            ],
          ),
        ),
        SizedBox(height: context.rs(12)),

        // ── بطاقة أكثر الأقسام زيارة ──
        _buildSectionCard(
          icon: Icons.pie_chart_rounded,
          title: "الأقسام الأكثر زيارة",
          color: const Color(0xFF00B894),
          isEmpty: actions.isEmpty,
          emptyMsg: "لم يتم تسجيل زيارات بعد.",
          child: actions.isNotEmpty
              ? Column(
                  children: actions.entries.map((e) {
                    final val = e.value;
                    final count = val is Map ? (val["count"] ?? 0) : (val is int ? val : 0);
                    final unique = val is Map ? (val["unique_users"] ?? 0) : 0;
                    final maxVal = actions.values.fold<int>(0, (m, v) { final c = v is Map ? (v["count"] ?? 0) : (v is int ? v : 0); return c > m ? (c as int) : m; });
                    final pct = maxVal > 0 ? (count as int) / maxVal : 0.0;
                    final color = _actionColor(e.key);
                    return Padding(
                      padding: EdgeInsets.only(bottom: context.rs(8)),
                      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                        Row(children: [
                          Container(width: context.rs(8), height: context.rs(8), decoration: BoxDecoration(shape: BoxShape.circle, color: color)),
                          SizedBox(width: context.rs(6)),
                          Expanded(child: Text(_actionLabelAr(e.key), style: TextStyle(color: colorScheme.onSurface.withAlpha(200), fontSize: context.sp(13), fontWeight: FontWeight.w600))),
                          Text("$count مرة", style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(12), fontWeight: FontWeight.w700)),
                          SizedBox(width: context.rs(8)),
                          Text("($unique طالب)", style: TextStyle(color: colorScheme.onSurface.withAlpha(100), fontSize: context.sp(11))),
                        ]),
                        SizedBox(height: context.rs(4)),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(value: pct, minHeight: context.rs(7, min: 5, max: 9), backgroundColor: color.withAlpha(25), valueColor: AlwaysStoppedAnimation(color)),
                        ),
                      ]),
                    );
                  }).toList(),
                )
              : null,
        ),
        SizedBox(height: context.rs(12)),

        // ── أكثر الأيام ازدحاماً ──
        _buildSectionCard(
          icon: Icons.bolt_rounded,
          title: "أكثر الأيام ازدحاماً (آخر ٣٠ يوم)",
          color: const Color(0xFFF97316),
          isEmpty: daily.values.every((v) => v == 0),
          emptyMsg: "لا يوجد نشاط في آخر ٣٠ يوم.",
          child: _buildTopDaysList(daily),
        ),
        SizedBox(height: context.rs(12)),

        // ── توزيع المستخدمين ──
        if (yearDist.isNotEmpty || groupDist.isNotEmpty)
          _buildSectionCard(
            icon: Icons.school_rounded,
            title: "توزيع المستخدمين النشطين (آخر ٣٠ يوم)",
            color: const Color(0xFF7C3AED),
            isEmpty: yearDist.isEmpty && groupDist.isEmpty,
            emptyMsg: "لا توجد بيانات توزيع بعد.",
            child: Column(
              children: [
                if (yearDist.isNotEmpty) ...[
                  Text("حسب السنة الدراسية", style: TextStyle(color: colorScheme.onSurface.withAlpha(140), fontSize: context.sp(11), fontWeight: FontWeight.w600)),
                  SizedBox(height: context.rs(8)),
                  Row(children: yearDist.entries.map((e) => Expanded(child: _statBox("السنة ${e.key}", "${e.value} طالب", _yearColor(e.key)))).toList()),
                ],
                if (groupDist.isNotEmpty) ...[
                  SizedBox(height: context.rs(12)),
                  Text("حسب المجموعة", style: TextStyle(color: colorScheme.onSurface.withAlpha(140), fontSize: context.sp(11), fontWeight: FontWeight.w600)),
                  SizedBox(height: context.rs(8)),
                  Row(children: groupDist.entries.map((e) => Expanded(child: _statBox("مجموعة ${e.key}", "${e.value} طالب", _groupColor(e.key)))).toList()),
                ],
              ],
            ),
          ),
      ],
    );
  }

  Widget _buildSectionCard({required IconData icon, required String title, required Color color, required bool isEmpty, required String emptyMsg, required Widget? child}) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.all(context.rs(18, min: 14, max: 22)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 30)),
        gradient: isDark ? AppGradients.cardGradient : LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [colorScheme.surface, Color.lerp(colorScheme.surface, color, 0.04)!]),
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
        boxShadow: isDark ? AppShadows.cardShadow : [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: color, size: context.rs(16)),
            SizedBox(width: context.rs(6)),
            Text(title, style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(14), fontWeight: FontWeight.w700)),
          ]),
          SizedBox(height: context.rs(10)),
          if (isEmpty) _emptyState(emptyMsg) else child!,
        ],
      ),
    );
  }

  Widget _emptyState(String msg) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(context.rs(16)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(12)),
        color: Theme.of(context).colorScheme.onSurface.withAlpha(8),
      ),
      child: Text(msg, textAlign: TextAlign.center, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withAlpha(100), fontSize: context.sp(12))),
    );
  }

  Widget _statChip(String label, String value, String unit, Color c) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: context.rs(10), horizontal: context.rs(4)),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(14)), color: c.withAlpha(18)),
        child: Column(children: [
          Text(value, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: context.sp(20, min: 16, max: 26), fontWeight: FontWeight.w800)),
          SizedBox(height: 2),
          Text(label, style: TextStyle(color: c, fontSize: context.sp(10, min: 8, max: 12), fontWeight: FontWeight.w700)),
          Text(unit, style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withAlpha(80), fontSize: context.sp(9))),
        ]),
      ),
    );
  }

  Widget _statBox(String label, String value, Color c) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: context.rs(2)),
      padding: EdgeInsets.symmetric(vertical: context.rs(8, min: 5, max: 12), horizontal: context.rs(4)),
      decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(12)), color: c.withAlpha(15)),
      child: Column(children: [
        Text(value, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: context.sp(13, min: 11, max: 16), fontWeight: FontWeight.w800)),
        Text(label, style: TextStyle(color: c, fontSize: context.sp(9, min: 7, max: 10), fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Color _yearColor(String y) {
    switch (y) {
      case "1": return const Color(0xFF2F6BFF);
      case "2": return const Color(0xFF00B894);
      case "3": return const Color(0xFFF97316);
      case "4": return const Color(0xFFE84393);
      default: return const Color(0xFF0EA5E9);
    }
  }

  Color _groupColor(String g) {
    switch (g.toUpperCase()) {
      case "A": return const Color(0xFF7C3AED);
      case "B": return const Color(0xFFE84393);
      case "C": return const Color(0xFF0EA5E9);
      case "D": return const Color(0xFFF59E0B);
      default: return const Color(0xFF2F6BFF);
    }
  }

  Widget _buildTopDaysList(Map<String, dynamic> data) {
    final colorScheme = Theme.of(context).colorScheme;
    final sorted = data.entries
        .where((e) => e.value is int && (e.value as int) > 0)
        .toList()
      ..sort((a, b) => (b.value as int).compareTo(a.value as int));
    final top = sorted.take(7).toList();
    if (top.isEmpty) return const SizedBox.shrink();

    final maxVal = (top.first.value as int);

    return Column(
      children: top.map((e) {
        final val = e.value as int;
        final pct = maxVal > 0 ? val / maxVal : 0.0;
        final date = e.key;
        String label;
        try {
          final d = DateTime.parse(date);
          label = "${d.day}/${d.month}";
        } catch (_) {
          label = date.length > 5 ? date.substring(date.length - 5) : date;
        }
        return Padding(
          padding: EdgeInsets.only(bottom: context.rs(6)),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Text(label, style: TextStyle(color: colorScheme.onSurface.withAlpha(200), fontSize: context.sp(12), fontWeight: FontWeight.w600)),
              const Spacer(),
              Text("$val زيارة", style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(12), fontWeight: FontWeight.w700)),
            ]),
            SizedBox(height: context.rs(4)),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(value: pct, minHeight: context.rs(6, min: 4, max: 8), backgroundColor: const Color(0xFFF97316).withAlpha(25), valueColor: const AlwaysStoppedAnimation(Color(0xFFF97316))),
            ),
          ]),
        );
      }).toList(),
    );
  }

  String _actionLabelAr(String action) {
    switch (action) {
      case "study_view": return "المواد الدراسية";
      case "forum_view": return "المنتدى";
      case "notes_view": return "الملاحظات";
      case "login": return "تسجيل الدخول";
      default: return action;
    }
  }

  Color _actionColor(String action) {
    switch (action) {
      case "study_view": return const Color(0xFF2F6BFF);
      case "forum_view": return const Color(0xFFE84393);
      case "notes_view": return const Color(0xFF00B894);
      case "login": return const Color(0xFFF97316);
      default: return const Color(0xFF0EA5E9);
    }
  }

  Widget _buildScheduleStatsCard(Map<String, dynamic>? ss) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final total = ss?["total"] ?? 0;
    final top = (ss?["top"] as List?) ?? [];

    return Container(
      padding: EdgeInsets.all(context.rs(18, min: 14, max: 22)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 30)),
        gradient: isDark ? AppGradients.cardGradient : LinearGradient(
          begin: Alignment.topRight, end: Alignment.bottomLeft,
          colors: [colorScheme.surface, Color.lerp(colorScheme.surface, const Color(0xFFE84393), 0.04)!],
        ),
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
        boxShadow: isDark ? AppShadows.cardShadow : [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: context.rs(40), height: context.rs(40),
                decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(14)), gradient: const LinearGradient(colors: [Color(0xFFE84393), Color(0xFFFD79A8)])),
                child: Icon(Icons.calendar_month_rounded, color: Colors.white, size: context.rs(20)),
              ),
              SizedBox(width: context.rs(12)),
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text("$total", style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(26, min: 22, max: 30), fontWeight: FontWeight.w800)),
                Text("إجمالي عناصر الجدول", style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(13))),
              ]),
            ],
          ),
          if (top.isNotEmpty) ...[
            SizedBox(height: context.rs(16)),
            const Divider(height: 1),
            SizedBox(height: context.rs(12)),
            Text("الأكثر نشاطاً", style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(13), fontWeight: FontWeight.w700)),
            SizedBox(height: context.rs(8)),
            ...top.take(5).map((item) => _scheduleTopRow(item, colorScheme)),
          ],
        ],
      ),
    );
  }

  Widget _scheduleTopRow(dynamic item, ColorScheme cs) {
    final day = item["day"] ?? "";
    final group = item["group"] ?? "";
    final college = item["college"] ?? "";
    final count = item["count"] ?? 0;
    return Padding(
      padding: EdgeInsets.only(bottom: context.rs(6)),
      child: Row(
        children: [
          Container(
            width: context.rs(28), height: context.rs(28),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(8)), color: cs.primary.withAlpha(25)),
            child: Center(child: Text("$count", style: TextStyle(color: cs.primary, fontSize: context.sp(12), fontWeight: FontWeight.w700))),
          ),
          SizedBox(width: context.rs(10)),
          Expanded(child: Text(
            [_dayLabel(day.toString()), college, "مجموعة $group"].where((s) => s.toString().isNotEmpty && s.toString() != "(null)").join(" • "),
            style: TextStyle(color: cs.onSurface.withAlpha(180), fontSize: context.sp(13)),
          )),
        ],
      ),
    );
  }

  String _dayLabel(String day) {
    switch (day.toLowerCase().trim()) {
      case "sat": case "saturday": return "السبت";
      case "sun": case "sunday": return "الأحد";
      case "mon": case "monday": return "الإثنين";
      case "tue": case "tuesday": return "الثلاثاء";
      case "wed": case "wednesday": return "الأربعاء";
      case "thu": case "thursday": return "الخميس";
      case "fri": case "friday": return "الجمعة";
      default: return day;
    }
  }

  Widget _buildRecentActivity(Map<String, dynamic> s) {
    final recentUsers = (s["recent_users"] as List?) ?? [];
    final recentPosts = (s["recent_posts"] as List?) ?? [];
    final recentOrders = (s["recent_orders"] as List?) ?? [];

    return Column(
      children: [
        if (recentUsers.isNotEmpty) ...[
          _activitySection("آخر المستخدمين", recentUsers.take(5).toList(), (u) => u["name"]?.toString() ?? "", Icons.person_add_rounded, const Color(0xFF2F6BFF)),
          SizedBox(height: context.rs(12)),
        ],
        if (recentPosts.isNotEmpty) ...[
          _activitySection("آخر المنشورات", recentPosts.take(5).toList(), (p) => p["title"]?.toString() ?? "", Icons.post_add_rounded, const Color(0xFFE84393)),
          SizedBox(height: context.rs(12)),
        ],
        if (recentOrders.isNotEmpty) ...[
          _activitySection("آخر الطلبات", recentOrders.take(5).toList(), (o) => "${o["full_name"]} — طلب #${o["note_id"]}", Icons.shopping_bag_rounded, const Color(0xFFF97316)),
        ],
      ],
    );
  }

  Widget _activitySection(String title, List items, String Function(dynamic) labelFn, IconData icon, Color c) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Container(
      padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 30)),
        gradient: isDark ? AppGradients.cardGradient : LinearGradient(
          begin: Alignment.topRight, end: Alignment.bottomLeft,
          colors: [colorScheme.surface, Color.lerp(colorScheme.surface, c, 0.04)!],
        ),
        border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
        boxShadow: isDark ? AppShadows.cardShadow : [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(icon, color: c, size: context.rs(18)),
            SizedBox(width: context.rs(8)),
            Text(title, style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(14), fontWeight: FontWeight.w700)),
          ]),
          SizedBox(height: context.rs(10)),
          ...items.map((item) => Padding(
            padding: EdgeInsets.only(bottom: context.rs(6)),
            child: Row(children: [
              Container(width: context.rs(6), height: context.rs(6), decoration: BoxDecoration(shape: BoxShape.circle, color: c.withAlpha(180))),
              SizedBox(width: context.rs(8)),
              Expanded(child: Text(labelFn(item), style: TextStyle(color: colorScheme.onSurface.withAlpha(180), fontSize: context.sp(12)))),
            ]),
          )),
        ],
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Text(title, style: TextStyle(color: Theme.of(context).colorScheme.onSurface, fontSize: context.sp(18, min: 15, max: 20), fontWeight: FontWeight.w800));
  }
}

// ────────────────────────────────────────────
// Users Tab
// ────────────────────────────────────────────

class _UsersTab extends StatefulWidget {
  const _UsersTab();
  @override
  State<_UsersTab> createState() => _UsersTabState();
}

class _UsersTabState extends State<_UsersTab> {
  final AdminApi _api = AdminApi(ApiClient.dio);
  final TextEditingController _searchCtrl = TextEditingController();
  bool _loading = true;
  String? _error;
  List<dynamic> _users = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load({String? search}) async {
    setState(() { _loading = true; _error = null; });
    try {
      final users = await _api.getUsers(search: search);
      if (!mounted) return;
      setState(() { _users = users; _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = "تعذر تحميل المستخدمين"; _loading = false; });
    }
  }

  Future<void> _toggleAdmin(dynamic user) async {
    final isAdmin = user["is_admin"] == true;
    final name = user["name"] ?? user["university_id"] ?? "المستخدم";
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(isAdmin ? "إزالة صلاحية" : "منح صلاحية"),
        content: Text(isAdmin ? "إزالة صلاحية الأدمن من $name؟" : "منح صلاحية أدمن لـ $name؟"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("إلغاء")),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(isAdmin ? "إزالة" : "منح")),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      if (isAdmin) {
        await _api.removeAdmin(userId: user["id"]);
      } else {
        await _api.makeAdmin(userId: user["id"]);
      }
      await _load(search: _searchCtrl.text.isNotEmpty ? _searchCtrl.text : null);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشلت العملية: $e"), backgroundColor: AppColors.danger));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        children: [
          Padding(
            padding: EdgeInsets.all(context.rs(14, min: 10, max: 18)),
            child: TextField(
              controller: _searchCtrl,
              decoration: InputDecoration(
                hintText: "ابحث باسم أو رقم جامعي...",
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(icon: const Icon(Icons.clear), onPressed: () { _searchCtrl.clear(); _load(); })
                    : null,
              ),
              onSubmitted: (v) => _load(search: v.trim()),
            ),
          ),
          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
                : _error != null
                    ? Center(child: Text(_error!, style: TextStyle(color: colorScheme.onSurface)))
                    : RefreshIndicator(
                        onRefresh: () => _load(search: _searchCtrl.text.isNotEmpty ? _searchCtrl.text : null),
                        color: colorScheme.primary,
                        child: _users.isEmpty
                            ? ListView(children: [Center(child: Padding(
                                padding: EdgeInsets.all(context.rs(40)),
                                child: Text("لا يوجد مستخدمين", style: TextStyle(color: colorScheme.onSurface.withAlpha(150))),
                              ))])
                            : ListView.builder(
                                physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                                padding: EdgeInsets.symmetric(horizontal: context.rs(14), vertical: context.rs(4)),
                                itemCount: _users.length,
                                itemBuilder: (_, i) => _userCard(_users[i]),
                              ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _userCard(dynamic u) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final name = u["name"] ?? u["university_id"] ?? "—";
    final uid = u["university_id"] ?? "—";
    final isAdmin = u["is_admin"] == true;
    final college = u["college_label"] ?? "";
    final studyYear = u["study_year"] ?? "";
    final studyGroup = u["study_group"] ?? "";

    return Padding(
      padding: EdgeInsets.only(bottom: context.rs(10)),
      child: Container(
        padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 28)),
          gradient: isDark ? AppGradients.cardGradient : LinearGradient(
            begin: Alignment.topRight, end: Alignment.bottomLeft,
            colors: [colorScheme.surface, Color.lerp(colorScheme.surface, colorScheme.primary, 0.03)!],
          ),
          border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
          boxShadow: isDark ? AppShadows.cardShadow : [BoxShadow(color: Colors.black.withAlpha(10), blurRadius: 14, offset: const Offset(0, 6))],
        ),
        child: Row(
          children: [
            Container(
              width: context.rs(44), height: context.rs(44),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(context.rs(16)),
                gradient: LinearGradient(colors: isAdmin ? const [Color(0xFF7C3AED), Color(0xFFA78BFA)] : [colorScheme.primary.withAlpha(180), colorScheme.secondary.withAlpha(180)]),
              ),
              child: Icon(isAdmin ? Icons.admin_panel_settings_rounded : Icons.person_rounded, color: Colors.white, size: context.rs(22)),
            ),
            SizedBox(width: context.rs(12)),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(name.toString(), style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(15), fontWeight: FontWeight.w700)),
                if (college.toString().isNotEmpty) Text(college.toString(), style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(12))),
                Text("ID: $uid ${studyYear != null ? "• سنة $studyYear" : ""} ${studyGroup != null ? "• مجموعة $studyGroup" : ""}", style: TextStyle(color: colorScheme.onSurface.withAlpha(120), fontSize: context.sp(11))),
              ]),
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: context.rs(10), vertical: context.rs(5)),
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(100), color: isAdmin ? const Color(0xFF7C3AED).withAlpha(25) : colorScheme.primary.withAlpha(20)),
              child: Text(isAdmin ? "أدمن" : "مستخدم", style: TextStyle(color: isAdmin ? const Color(0xFF7C3AED) : colorScheme.primary, fontSize: context.sp(11), fontWeight: FontWeight.w700)),
            ),
            SizedBox(width: context.rs(8)),
            GestureDetector(
              onTap: () => _toggleAdmin(u),
              child: Container(
                width: context.rs(36), height: context.rs(36),
                decoration: BoxDecoration(shape: BoxShape.circle, color: isAdmin ? AppColors.danger.withAlpha(20) : AppColors.success.withAlpha(20)),
                child: Icon(isAdmin ? Icons.remove_moderator_rounded : Icons.add_moderator_rounded, size: context.rs(18), color: isAdmin ? AppColors.danger : AppColors.success),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────
// Notes Tab
// ────────────────────────────────────────────

class _NotesTab extends StatefulWidget {
  const _NotesTab();
  @override
  State<_NotesTab> createState() => _NotesTabState();
}

class _NotesTabState extends State<_NotesTab> {
  final AdminApi _api = AdminApi(ApiClient.dio);
  bool _loading = true;
  String? _error;
  List<dynamic> _notes = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final res = await ApiClient.dio.get("/notes");
      if (res.data is List) {
        _notes = (res.data as List).map((e) => e is Map ? Map<String, dynamic>.from(e) : e).toList();
      }
      if (!mounted) return;
      setState(() { _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = "تعذر تحميل الملاحظات"; _loading = false; });
    }
  }

  Future<void> _deleteNote(int id, String name) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("حذف ملاحظة"),
        content: Text("هل أنت متأكد من حذف \"$name\"؟"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("إلغاء")),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: AppColors.danger), child: const Text("حذف")),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _api.deleteNote(id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل الحذف: $e"), backgroundColor: AppColors.danger));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: _loading
          ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
          : _error != null
              ? Center(child: Text(_error!, style: TextStyle(color: colorScheme.onSurface)))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: colorScheme.primary,
                  child: _notes.isEmpty
                      ? ListView(children: [Center(child: Padding(padding: EdgeInsets.all(context.rs(40)), child: Text("لا توجد ملاحظات", style: TextStyle(color: colorScheme.onSurface.withAlpha(150)))))])
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                          padding: EdgeInsets.all(context.rs(14)),
                          itemCount: _notes.length,
                          itemBuilder: (_, i) => _noteCard(_notes[i]),
                        ),
                ),
    );
  }

  Widget _noteCard(dynamic n) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final name = n["subject_name"] ?? "—";
    final doctor = n["doctor_name"] ?? "";
    final price = n["price"] ?? 0;
    final status = n["status"] ?? "available";
    final id = n["id"] as int? ?? 0;

    return Padding(
      padding: EdgeInsets.only(bottom: context.rs(10)),
      child: Container(
        padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 28)),
          gradient: isDark ? AppGradients.cardGradient : LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [colorScheme.surface, Color.lerp(colorScheme.surface, const Color(0xFF00B894), 0.04)!]),
          border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
        ),
        child: Row(
          children: [
            Container(width: context.rs(44), height: context.rs(44), decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(16)), color: const Color(0xFF00B894).withAlpha(25)), child: Icon(Icons.description_rounded, color: const Color(0xFF00B894), size: context.rs(22))),
            SizedBox(width: context.rs(12)),
            Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Text(name.toString(), style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(15), fontWeight: FontWeight.w700)),
              if (doctor.toString().isNotEmpty) Text("د. $doctor", style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(12))),
              Text("السعر: $price ج.م", style: TextStyle(color: colorScheme.onSurface.withAlpha(120), fontSize: context.sp(11))),
            ])),
            Container(padding: EdgeInsets.symmetric(horizontal: context.rs(10), vertical: context.rs(5)), decoration: BoxDecoration(borderRadius: BorderRadius.circular(100), color: status == "available" ? AppColors.success.withAlpha(25) : AppColors.danger.withAlpha(25)), child: Text(status == "available" ? "متاحة" : "مباعة", style: TextStyle(color: status == "available" ? AppColors.success : AppColors.danger, fontSize: context.sp(11), fontWeight: FontWeight.w700))),
            SizedBox(width: context.rs(8)),
            GestureDetector(
              onTap: () => _deleteNote(id, name.toString()),
              child: Container(width: context.rs(36), height: context.rs(36), decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.danger.withAlpha(20)), child: Icon(Icons.delete_rounded, size: context.rs(18), color: AppColors.danger)),
            ),
          ],
        ),
      ),
    );
  }
}

// ────────────────────────────────────────────
// Orders Tab
// ────────────────────────────────────────────

class _OrdersTab extends StatefulWidget {
  const _OrdersTab();
  @override
  State<_OrdersTab> createState() => _OrdersTabState();
}

class _OrdersTabState extends State<_OrdersTab> {
  final AdminApi _api = AdminApi(ApiClient.dio);
  bool _loading = true;
  String? _error;
  List<dynamic> _orders = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _orders = await _api.getOrders();
      if (!mounted) return;
      setState(() { _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = "تعذر تحميل الطلبات"; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: _loading
          ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
          : _error != null
              ? Center(child: Text(_error!, style: TextStyle(color: colorScheme.onSurface)))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: colorScheme.primary,
                  child: _orders.isEmpty
                      ? ListView(children: [Center(child: Padding(padding: EdgeInsets.all(context.rs(40)), child: Text("لا توجد طلبات", style: TextStyle(color: colorScheme.onSurface.withAlpha(150)))))])
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                          padding: EdgeInsets.all(context.rs(14)),
                          itemCount: _orders.length,
                          itemBuilder: (_, i) {
                            final o = _orders[i] is Map<String, dynamic> ? _orders[i] as Map<String, dynamic> : <String, dynamic>{};
                            final name = o["full_name"] ?? "—";
                            final phone = o["phone"] ?? "";
                            final seat = o["seat_number"] ?? "";
                            final noteId = o["note_id"] ?? "";
                            final createdAt = o["created_at"] ?? "";
                            return Padding(
                              padding: EdgeInsets.only(bottom: context.rs(10)),
                              child: Container(
                                padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 28)),
                                  gradient: isDark ? AppGradients.cardGradient : LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [colorScheme.surface, Color.lerp(colorScheme.surface, const Color(0xFFF97316), 0.04)!]),
                                  border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
                                ),
                                child: Row(
                                  children: [
                                    Container(width: context.rs(44), height: context.rs(44), decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(16)), color: const Color(0xFFF97316).withAlpha(25)), child: Icon(Icons.shopping_bag_rounded, color: const Color(0xFFF97316), size: context.rs(22))),
                                    SizedBox(width: context.rs(12)),
                                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(name.toString(), style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(15), fontWeight: FontWeight.w700)),
                                      if (phone.toString().isNotEmpty) Text("📞 $phone", style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(12))),
                                      Text("مقعد: $seat • ملاحظة #$noteId", style: TextStyle(color: colorScheme.onSurface.withAlpha(120), fontSize: context.sp(11))),
                                    ])),
                                    if (createdAt.toString().isNotEmpty)
                                      Text(_formatDate(createdAt.toString()), style: TextStyle(color: colorScheme.onSurface.withAlpha(100), fontSize: context.sp(10))),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }

  String _formatDate(String iso) {
    try {
      final dt = DateTime.parse(iso);
      return "${dt.day}/${dt.month}/${dt.year}";
    } catch (_) {
      return iso;
    }
  }
}

// ────────────────────────────────────────────
// Forum Tab
// ────────────────────────────────────────────

class _ForumTab extends StatefulWidget {
  const _ForumTab();
  @override
  State<_ForumTab> createState() => _ForumTabState();
}

class _ForumTabState extends State<_ForumTab> {
  final AdminApi _api = AdminApi(ApiClient.dio);
  bool _loading = true;
  String? _error;
  List<dynamic> _posts = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _posts = await _api.getForumPosts();
      if (!mounted) return;
      setState(() { _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = "تعذر تحميل المنشورات"; _loading = false; });
    }
  }

  Future<void> _deletePost(int id, String title) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("حذف منشور"),
        content: Text("هل أنت متأكد من حذف \"$title\"؟"),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text("إلغاء")),
          FilledButton(onPressed: () => Navigator.pop(ctx, true), style: FilledButton.styleFrom(backgroundColor: AppColors.danger), child: const Text("حذف")),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await _api.deleteForumPost(id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل الحذف: $e"), backgroundColor: AppColors.danger));
    }
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: _loading
          ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
          : _error != null
              ? Center(child: Text(_error!, style: TextStyle(color: colorScheme.onSurface)))
              : RefreshIndicator(
                  onRefresh: _load,
                  color: colorScheme.primary,
                  child: _posts.isEmpty
                      ? ListView(children: [Center(child: Padding(padding: EdgeInsets.all(context.rs(40)), child: Text("لا توجد منشورات", style: TextStyle(color: colorScheme.onSurface.withAlpha(150)))))])
                      : ListView.builder(
                          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                          padding: EdgeInsets.all(context.rs(14)),
                          itemCount: _posts.length,
                          itemBuilder: (_, i) {
                            final p = _posts[i] is Map<String, dynamic> ? _posts[i] as Map<String, dynamic> : <String, dynamic>{};
                            final title = p["title"] ?? "—";
                            final author = p["user_name"] ?? p["author_name"] ?? "";
                            final upvotes = p["upvotes"] ?? 0;
                            final id = p["id"] as int? ?? 0;
                            return Padding(
                              padding: EdgeInsets.only(bottom: context.rs(10)),
                              child: Container(
                                padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 28)),
                                  gradient: isDark ? AppGradients.cardGradient : LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [colorScheme.surface, Color.lerp(colorScheme.surface, const Color(0xFFE84393), 0.04)!]),
                                  border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
                                ),
                                child: Row(
                                  children: [
                                    Container(width: context.rs(44), height: context.rs(44), decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(16)), color: const Color(0xFFE84393).withAlpha(25)), child: Icon(Icons.forum_rounded, color: const Color(0xFFE84393), size: context.rs(22))),
                                    SizedBox(width: context.rs(12)),
                                    Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                      Text(title.toString(), maxLines: 1, overflow: TextOverflow.ellipsis, style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(14), fontWeight: FontWeight.w700)),
                                      Text("$author • $upvotes تصويت", style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(12))),
                                    ])),
                                    GestureDetector(
                                      onTap: () => _deletePost(id, title.toString()),
                                      child: Container(width: context.rs(36), height: context.rs(36), decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.danger.withAlpha(20)), child: Icon(Icons.delete_rounded, size: context.rs(18), color: AppColors.danger)),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                ),
    );
  }
}

// ────────────────────────────────────────────
// Notifications Tab
// ────────────────────────────────────────────

class _NotificationsTab extends StatefulWidget {
  const _NotificationsTab();
  @override
  State<_NotificationsTab> createState() => _NotificationsTabState();
}

class _NotificationsTabState extends State<_NotificationsTab> {
  final AdminApi _api = AdminApi(ApiClient.dio);
  bool _loading = true;
  String? _error;
  List<dynamic> _notifs = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _notifs = await _api.getNotifications();
      if (!mounted) return;
      setState(() { _loading = false; });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = "تعذر تحميل الإشعارات"; _loading = false; });
    }
  }

  Future<void> _deleteNotif(int id) async {
    try {
      await _api.deleteNotification(id);
      await _load();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل الحذف: $e"), backgroundColor: AppColors.danger));
    }
  }

  void _showSendNotificationDialog() {
    final userIdCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final messageCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("إرسال إشعار لمستخدم"),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(controller: userIdCtrl, decoration: const InputDecoration(labelText: "رقم المستخدم (ID)", hintText: "مثال: 5"), keyboardType: TextInputType.number, validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
                SizedBox(height: context.rs(12)),
                TextFormField(controller: titleCtrl, decoration: const InputDecoration(labelText: "العنوان"), validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
                SizedBox(height: context.rs(12)),
                TextFormField(controller: messageCtrl, decoration: const InputDecoration(labelText: "الرسالة"), maxLines: 3, validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              final uid = int.tryParse(userIdCtrl.text.trim()) ?? 0;
              if (uid <= 0) return;
              try {
                await _api.sendNotification(userId: uid, title: titleCtrl.text.trim(), message: messageCtrl.text.trim());
                if (!mounted) return;
                Navigator.pop(ctx);
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text("تم إرسال الإشعار"), backgroundColor: AppColors.success));
                _load();
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل: $e"), backgroundColor: AppColors.danger));
              }
            },
            child: const Text("إرسال"),
          ),
        ],
      ),
    );
  }

  void _showSendAnnouncementDialog() {
    final targetUserCtrl = TextEditingController();
    final titleCtrl = TextEditingController();
    final messageCtrl = TextEditingController();
    final linkUrlCtrl = TextEditingController();
    final linkLabelCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();
    String targetType = "all";

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          title: const Text("إرسال إعلان"),
          content: SingleChildScrollView(
            child: Form(
              key: formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: targetType,
                    decoration: const InputDecoration(labelText: "نوع الإعلان"),
                    items: const [
                      DropdownMenuItem(value: "all", child: Text("للجميع")),
                      DropdownMenuItem(value: "user", child: Text("لمستخدم محدد")),
                    ],
                    onChanged: (v) { setDialogState(() => targetType = v ?? "all"); },
                  ),
                  SizedBox(height: context.rs(12)),
                  if (targetType == "user")
                    TextFormField(controller: targetUserCtrl, decoration: const InputDecoration(labelText: "الرقم الجامعي للمستخدم")),
                  TextFormField(controller: titleCtrl, decoration: const InputDecoration(labelText: "العنوان"), validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
                  SizedBox(height: context.rs(12)),
                  TextFormField(controller: messageCtrl, decoration: const InputDecoration(labelText: "الرسالة"), maxLines: 3, validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
                  SizedBox(height: context.rs(12)),
                  TextFormField(controller: linkUrlCtrl, decoration: const InputDecoration(labelText: "رابط (اختياري)")),
                  TextFormField(controller: linkLabelCtrl, decoration: const InputDecoration(labelText: "نص الرابط (اختياري)")),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
            FilledButton(
              onPressed: () async {
                if (!formKey.currentState!.validate()) return;
                try {
                  await _api.createAnnouncement(
                    targetType: targetType,
                    targetUsername: targetType == "user" ? targetUserCtrl.text.trim() : null,
                    title: titleCtrl.text.trim(),
                    message: messageCtrl.text.trim(),
                    linkUrl: linkUrlCtrl.text.trim().isNotEmpty ? linkUrlCtrl.text.trim() : null,
                    linkLabel: linkLabelCtrl.text.trim().isNotEmpty ? linkLabelCtrl.text.trim() : null,
                  );
                  if (!mounted) return;
                  Navigator.pop(ctx);
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text("تم إرسال الإعلان"), backgroundColor: AppColors.success));
                  _load();
                } catch (e) {
                  ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل: $e"), backgroundColor: AppColors.danger));
                }
              },
              child: const Text("إرسال"),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Stack(
        children: [
          _loading
              ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
              : _error != null
                  ? Center(child: Text(_error!, style: TextStyle(color: colorScheme.onSurface)))
                  : RefreshIndicator(
                      onRefresh: _load,
                      color: colorScheme.primary,
                      child: _notifs.isEmpty
                          ? ListView(children: [Center(child: Padding(padding: EdgeInsets.all(context.rs(40)), child: Text("لا توجد إشعارات", style: TextStyle(color: colorScheme.onSurface.withAlpha(150)))))])
                          : ListView.builder(
                              physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                              padding: EdgeInsets.fromLTRB(context.rs(14), context.rs(14), context.rs(14), context.rs(80)),
                              itemCount: _notifs.length,
                              itemBuilder: (_, i) {
                                final n = _notifs[i] is Map<String, dynamic> ? _notifs[i] as Map<String, dynamic> : <String, dynamic>{};
                                final title = n["title"] ?? "—";
                                final message = n["message"] ?? "";
                                final type = n["type"] ?? "notification";
                                final id = n["id"] as int? ?? 0;
                                return Padding(
                                  padding: EdgeInsets.only(bottom: context.rs(10)),
                                  child: Container(
                                    padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 28)),
                                      gradient: isDark ? AppGradients.cardGradient : LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [colorScheme.surface, Color.lerp(colorScheme.surface, const Color(0xFF0EA5E9), 0.04)!]),
                                      border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(width: context.rs(44), height: context.rs(44), decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(16)), color: const Color(0xFF0EA5E9).withAlpha(25)), child: Icon(Icons.notifications_rounded, color: const Color(0xFF0EA5E9), size: context.rs(22))),
                                        SizedBox(width: context.rs(12)),
                                        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                          Text(title.toString(), style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(14), fontWeight: FontWeight.w700)),
                                          if (message.toString().isNotEmpty) Text(message.toString(), maxLines: 2, overflow: TextOverflow.ellipsis, style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(12))),
                                        ])),
                                        Container(padding: EdgeInsets.symmetric(horizontal: context.rs(10), vertical: context.rs(5)), decoration: BoxDecoration(borderRadius: BorderRadius.circular(100), color: type == "popup" ? const Color(0xFFF59E0B).withAlpha(25) : colorScheme.primary.withAlpha(20)), child: Text(type == "popup" ? "منبثقة" : "إشعار", style: TextStyle(color: type == "popup" ? const Color(0xFFF59E0B) : colorScheme.primary, fontSize: context.sp(11), fontWeight: FontWeight.w700))),
                                        SizedBox(width: context.rs(8)),
                                        GestureDetector(
                                          onTap: () => _deleteNotif(id),
                                          child: Container(width: context.rs(36), height: context.rs(36), decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.danger.withAlpha(20)), child: Icon(Icons.delete_rounded, size: context.rs(18), color: AppColors.danger)),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                    ),
          Positioned(
            bottom: context.rs(20),
            left: context.rs(20),
            right: context.rs(20),
            child: Row(
              children: [
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _showSendNotificationDialog,
                    icon: Icon(Icons.notifications_active_rounded, size: context.rs(18)),
                    label: const Text("إرسال إشعار"),
                  ),
                ),
                SizedBox(width: context.rs(10)),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: _showSendAnnouncementDialog,
                    icon: Icon(Icons.campaign_rounded, size: context.rs(18)),
                    label: const Text("إرسال إعلان"),
                    style: FilledButton.styleFrom(backgroundColor: const Color(0xFFF59E0B)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ────────────────────────────────────────────
// Schedule Tab (Full CRUD)
// ────────────────────────────────────────────

class _ScheduleTab extends StatefulWidget {
  const _ScheduleTab();
  @override
  State<_ScheduleTab> createState() => _ScheduleTabState();
}

class _ScheduleTabState extends State<_ScheduleTab> {
  final AdminApi _api = AdminApi(ApiClient.dio);
  bool _loading = true;
  String? _error;
  List<dynamic> _items = [];
  Map<String, dynamic>? _stats;
  String _selectedDay = "sat";
  String _selectedGroup = "A";
  String _selectedCollege = "bis_cairo_boys";
  int _studyYear = 1;

  static const _days = [
    "sat", "sun", "mon", "tue", "wed", "thu", "fri",
  ];
  static const _groups = ["A", "B", "C", "D"];
  static const _colleges = [
    "bis_cairo_boys", "bis_cairo_girls", "bis_assiut_girls", "bis_tafahna_girls",
  ];

  String _dayLabelAr(String d) {
    switch (d) {
      case "sat": return "السبت";
      case "sun": return "الأحد";
      case "mon": return "الإثنين";
      case "tue": return "الثلاثاء";
      case "wed": return "الأربعاء";
      case "thu": return "الخميس";
      case "fri": return "الجمعة";
      default: return d;
    }
  }

  String _collegeLabelAr(String c) {
    switch (c) {
      case "bis_cairo_boys": return "القاهرة بنين";
      case "bis_cairo_girls": return "القاهرة بنات";
      case "bis_assiut_girls": return "أسيوط بنات";
      case "bis_tafahna_girls": return "تفهنا بنات";
      default: return c;
    }
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      final results = await Future.wait([
        _api.getSchedule(day: _selectedDay, group: _selectedGroup, college: _selectedCollege, studyYear: _studyYear),
        _api.getScheduleStats(),
      ]);
      if (!mounted) return;
      setState(() {
        _items = (results[0]["items"] as List?) ?? [];
        _stats = results[1];
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() { _error = "تعذر تحميل الجدول"; _loading = false; });
    }
  }

  Future<void> _deleteItem(int id) async {
    try {
      await _api.deleteScheduleItem(id);
      await _load();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text("تم الحذف"), backgroundColor: AppColors.success));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل الحذف: $e"), backgroundColor: AppColors.danger));
    }
  }

  void _showAddDialog() {
    final subjectCtrl = TextEditingController();
    final startCtrl = TextEditingController();
    final endCtrl = TextEditingController();
    final placeCtrl = TextEditingController();
    final codeCtrl = TextEditingController();
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text("إضافة عنصر للجدول"),
        content: SingleChildScrollView(
          child: Form(
            key: formKey,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(controller: subjectCtrl, decoration: const InputDecoration(labelText: "اسم المادة", hintText: "مثال: رياضيات"), validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
                SizedBox(height: context.rs(10)),
                TextFormField(controller: codeCtrl, decoration: const InputDecoration(labelText: "كود المادة (اختياري)")),
                SizedBox(height: context.rs(10)),
                TextFormField(controller: startCtrl, decoration: const InputDecoration(labelText: "وقت البداية", hintText: "مثال: 09:00"), validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
                SizedBox(height: context.rs(10)),
                TextFormField(controller: endCtrl, decoration: const InputDecoration(labelText: "وقت النهاية", hintText: "مثال: 10:30"), validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
                SizedBox(height: context.rs(10)),
                TextFormField(controller: placeCtrl, decoration: const InputDecoration(labelText: "المكان", hintText: "مثال: قاعة 101"), validator: (v) => (v == null || v.trim().isEmpty) ? "مطلوب" : null),
                SizedBox(height: context.rs(10)),
                Text(
                  "اليوم: ${_dayLabelAr(_selectedDay)} | المجموعة: $_selectedGroup | الكلية: ${_collegeLabelAr(_selectedCollege)} | السنة: $_studyYear",
                  style: TextStyle(color: Theme.of(context).colorScheme.onSurface.withAlpha(120), fontSize: context.sp(11)),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text("إلغاء")),
          FilledButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              try {
                await _api.addScheduleItem(
                  day: _selectedDay,
                  group: _selectedGroup,
                  college: _selectedCollege,
                  subject: subjectCtrl.text.trim(),
                  startTime: startCtrl.text.trim(),
                  endTime: endCtrl.text.trim(),
                  place: placeCtrl.text.trim(),
                  subjectCode: codeCtrl.text.trim().isNotEmpty ? codeCtrl.text.trim() : null,
                  studyYear: _studyYear,
                );
                Navigator.pop(ctx);
                _load();
                if (!mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: const Text("تمت الإضافة"), backgroundColor: AppColors.success));
              } catch (e) {
                ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text("فشل: $e"), backgroundColor: AppColors.danger));
              }
            },
            child: const Text("إضافة"),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final total = _stats?["total"] ?? 0;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Column(
        children: [
          // Filter bar
          Container(
            padding: EdgeInsets.all(context.rs(12)),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  _filterDropdown("اليوم", _selectedDay, _days, _dayLabelAr, (v) { setState(() => _selectedDay = v!); _load(); }),
                  SizedBox(width: context.rs(8)),
                  _filterDropdown("المجموعة", _selectedGroup, _groups, (s) => s, (v) { setState(() => _selectedGroup = v!); _load(); }),
                  SizedBox(width: context.rs(8)),
                  _filterDropdown("الكلية", _selectedCollege, _colleges, _collegeLabelAr, (v) { setState(() => _selectedCollege = v!); _load(); }),
                  SizedBox(width: context.rs(8)),
                  _filterDropdown("السنة", "$_studyYear", ["1", "2", "3", "4"], (s) => s, (v) { setState(() => _studyYear = int.tryParse(v!) ?? 1); _load(); }),
                ],
              ),
            ),
          ),

          Expanded(
            child: _loading
                ? Center(child: CircularProgressIndicator(color: colorScheme.primary))
                : _error != null
                    ? Center(child: Text(_error!, style: TextStyle(color: colorScheme.onSurface)))
                    : RefreshIndicator(
                        onRefresh: _load,
                        color: colorScheme.primary,
                        child: ListView(
                          physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
                          padding: EdgeInsets.fromLTRB(context.rs(14), 0, context.rs(14), context.rs(80)),
                          children: [
                            // Summary banner
                            Container(
                              padding: EdgeInsets.all(context.rs(14)),
                              margin: EdgeInsets.only(bottom: context.rs(12)),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(context.rs(20)),
                                color: colorScheme.primary.withAlpha(isDark ? 20 : 15),
                                border: Border.all(color: colorScheme.primary.withAlpha(40)),
                              ),
                              child: Row(
                                children: [
                                  Icon(Icons.info_outline, color: colorScheme.primary, size: context.rs(18)),
                                  SizedBox(width: context.rs(8)),
                                  Text("$total عنصر في الجدول • ${_items.length} معروض", style: TextStyle(color: colorScheme.primary, fontSize: context.sp(13), fontWeight: FontWeight.w600)),
                                ],
                              ),
                            ),
                            if (_items.isEmpty)
                              Center(child: Padding(padding: EdgeInsets.all(context.rs(40)), child: Text("لا توجد عناصر لهذه الفلاتر", style: TextStyle(color: colorScheme.onSurface.withAlpha(150)))))
                            else
                              ..._items.map((item) {
                                final id = (item is Map ? item["id"] as int? : null) ?? 0;
                                final subject = (item is Map ? item["subject"] : null) ?? "—";
                                final start = (item is Map ? item["start_time"] : null) ?? "";
                                final end = (item is Map ? item["end_time"] : null) ?? "";
                                final place = (item is Map ? item["place"] : null) ?? "";
                                final type = (item is Map ? item["type"] : null) ?? "lecture";
                                return Padding(
                                  padding: EdgeInsets.only(bottom: context.rs(10)),
                                  child: Container(
                                    padding: EdgeInsets.all(context.rs(16, min: 12, max: 20)),
                                    decoration: BoxDecoration(
                                      borderRadius: BorderRadius.circular(context.rs(24, min: 18, max: 28)),
                                      gradient: isDark ? AppGradients.cardGradient : LinearGradient(begin: Alignment.topRight, end: Alignment.bottomLeft, colors: [colorScheme.surface, Color.lerp(colorScheme.surface, const Color(0xFFE84393), 0.04)!]),
                                      border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
                                    ),
                                    child: Row(
                                      children: [
                                        Container(width: context.rs(44), height: context.rs(44), decoration: BoxDecoration(borderRadius: BorderRadius.circular(context.rs(16)), color: const Color(0xFFE84393).withAlpha(25)), child: Icon(type == "lecture" ? Icons.menu_book_rounded : Icons.science_rounded, color: const Color(0xFFE84393), size: context.rs(22))),
                                        SizedBox(width: context.rs(12)),
                                        Expanded(
                                          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                                            Text(subject.toString(), style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(14), fontWeight: FontWeight.w700)),
                                            Text("$start - $end", style: TextStyle(color: colorScheme.primary, fontSize: context.sp(13), fontWeight: FontWeight.w600)),
                                            if (place.toString().isNotEmpty) Text(place.toString(), style: TextStyle(color: colorScheme.onSurface.withAlpha(150), fontSize: context.sp(12))),
                                          ]),
                                        ),
                                        GestureDetector(
                                          onTap: () => _deleteItem(id),
                                          child: Container(width: context.rs(36), height: context.rs(36), decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.danger.withAlpha(20)), child: Icon(Icons.delete_rounded, size: context.rs(18), color: AppColors.danger)),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              }),
                          ],
                        ),
                      ),
          ),

          // Bottom action bar
          SafeArea(
            child: Padding(
              padding: EdgeInsets.all(context.rs(14)),
              child: FilledButton.icon(
                onPressed: _showAddDialog,
                icon: Icon(Icons.add_rounded, size: context.rs(20)),
                label: Text("إضافة عنصر للجدول", style: TextStyle(fontSize: context.sp(14), fontWeight: FontWeight.w700)),
                style: FilledButton.styleFrom(
                  minimumSize: Size(double.infinity, context.rs(52, min: 44, max: 58)),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _filterDropdown(String label, String value, List<String> items, String Function(String) display, ValueChanged<String?> onChanged) {
    final colorScheme = Theme.of(context).colorScheme;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: context.rs(10), vertical: context.rs(4)),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(14)),
        border: Border.all(color: colorScheme.onSurface.withAlpha(20)),
        color: Theme.of(context).scaffoldBackgroundColor,
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: value,
          isDense: true,
          style: TextStyle(color: colorScheme.onSurface, fontSize: context.sp(12), fontWeight: FontWeight.w600),
          items: items.map((item) => DropdownMenuItem(value: item, child: Text(display(item)))).toList(),
          onChanged: onChanged,
        ),
      ),
    );
  }
}

