import "package:bis_alazhar/app/theme_tokens.dart";
import "package:bis_alazhar/app/widgets/forum_group_decorator.dart";
import "dart:async";

import "package:flutter/material.dart";
import "package:flutter/services.dart";
import "package:provider/provider.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "controllers/forum_subs_controller.dart";
import "forum_api.dart";
import "forum_posts_screen.dart";

class ForumSubsScreen extends StatefulWidget {
  const ForumSubsScreen({super.key});

  @override
  State<ForumSubsScreen> createState() => _ForumSubsScreenState();
}

class _ForumSubsScreenState extends State<ForumSubsScreen> {
  final _searchController = TextEditingController();
  String _query = "";
  Timer? _queryDebounce;
  final Set<int> _joiningIds = {};
  bool _bootstrapped = false;
  List<Map<String, dynamic>>? _lastFilterSource;
  String _lastFilterQuery = "";
  List<Map<String, dynamic>> _lastFilterResult = const [];

  @override
  void initState() {
    super.initState();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bootstrapped) return;
    _bootstrapped = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(context.read<ForumSubsController>().ensureLoaded());
    });
  }

  @override
  void dispose() {
    _queryDebounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _setQueryNow(String raw) {
    final next = raw.trim();
    if (next == _query) return;
    setState(() => _query = next);
  }

  void _onQueryChanged(String raw) {
    final next = raw.trim();
    if (next == _query) return;
    _queryDebounce?.cancel();
    _queryDebounce = Timer(const Duration(milliseconds: 220), () {
      if (!mounted) return;
      _setQueryNow(next);
    });
  }

  List<Map<String, dynamic>> _filteredSubs(List<Map<String, dynamic>> source) {
    final q = _query.trim().toLowerCase();
    if (identical(_lastFilterSource, source) && _lastFilterQuery == q) {
      return _lastFilterResult;
    }

    final items = source
        .where((s) {
          final name = (s["subject_name"] ?? "").toString().toLowerCase();
          if (q.isNotEmpty && !name.contains(q)) return false;
          return true;
        })
        .toList(growable: false);

    items.sort((a, b) {
      final aMember = a["is_member"] == true ? 1 : 0;
      final bMember = b["is_member"] == true ? 1 : 0;
      if (aMember != bMember) return bMember.compareTo(aMember);
      final an = (a["subject_name"] ?? "").toString();
      final bn = (b["subject_name"] ?? "").toString();
      return an.compareTo(bn);
    });

    _lastFilterSource = source;
    _lastFilterQuery = q;
    _lastFilterResult = items;
    return items;
  }

  String _readString(
    Map<String, dynamic> map,
    List<String> keys,
    String fallback,
  ) {
    for (final key in keys) {
      final v = map[key];
      if (v != null && v.toString().trim().isNotEmpty)
        return v.toString().trim();
    }
    return fallback;
  }

  int _readInt(Map<String, dynamic> map, List<String> keys, int fallback) {
    for (final key in keys) {
      final v = map[key];
      if (v is num) return v.toInt();
      if (v is String) {
        final parsed = int.tryParse(v);
        if (parsed != null) return parsed;
      }
    }
    return fallback;
  }

  void _snack(String msg) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: isDark ? AppColors.bgNavy : colorScheme.surface,
      ),
    );
  }

  void _applyMembershipResult(Map<String, dynamic> result) {
    context.read<ForumSubsController>().applyMembershipResult(result);
  }

  void _updateSubInList(int id, void Function(Map<String, dynamic>) update) {
    context.read<ForumSubsController>().updateSub(id, update);
  }

  Future<void> _toggleMembership(Map<String, dynamic> sub) async {
    final id = (sub["id"] as num?)?.toInt();
    if (id == null || _joiningIds.contains(id)) return;

    setState(() => _joiningIds.add(id));
    try {
      if (sub["is_member"] == true) {
        final res = await ForumApi.leaveSub(subId: id);
        final members = res["members"];
        _updateSubInList(id, (m) {
          m["is_member"] = false;
          if (members is num) {
            m["members_count"] = members.toInt();
          } else {
            final current = _readInt(m, const [
              "members",
              "members_count",
              "member_count",
            ], 0);
            m["members_count"] = (current - 1).clamp(0, 1 << 30);
          }
        });
      } else {
        final res = await ForumApi.joinSub(subId: id);
        final members = res["members"];
        _updateSubInList(id, (m) {
          m["is_member"] = true;
          if (members is num) {
            m["members_count"] = members.toInt();
          } else {
            final current = _readInt(m, const [
              "members",
              "members_count",
              "member_count",
            ], 0);
            m["members_count"] = current + 1;
          }
        });
      }
    } catch (e) {
      if (!mounted) return;
      _snack("تعذر تحديث العضوية");
    } finally {
      if (mounted) setState(() => _joiningIds.remove(id));
    }
  }

  Color _colorForName(String name) {
    const colors = [
      AppColors.primaryBlue,
      AppColors.success,
      AppColors.danger,
      AppColors.purple,
      AppColors.gold,
    ];
    return colors[name.hashCode.abs() % colors.length];
  }

  IconData _iconForName(String name, String category) {
    final text = name.toLowerCase();
    if (text.contains("هندسة")) return Icons.architecture_rounded;
    if (text.contains("تصوير")) return Icons.photo_camera_rounded;
    if (text.contains("رياض")) return Icons.sports_soccer_rounded;
    if (text.contains("مذاكرة")) return Icons.menu_book_rounded;
    if (category.contains("الهندسة")) return Icons.architecture_rounded;
    if (category.contains("الفنون")) return Icons.brush_rounded;
    if (category.contains("الرياضة")) return Icons.sports_basketball_rounded;
    return Icons.groups_2_rounded;
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<ForumSubsController>();
    final subs = controller.subs;
    final filtered = _filteredSubs(subs);
    Widget content;
    if (controller.loading && subs.isEmpty) {
      content = const _GroupsSkeletonList();
    } else if (controller.error != null && subs.isEmpty) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.cloud_off,
                size: 56,
                color: Colors.white.withAlpha(179),
              ),
              const SizedBox(height: 10),
              Text(
                controller.error!,
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withAlpha(204),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => context.read<ForumSubsController>().refresh(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.white,
                  side: BorderSide(color: Colors.white.withAlpha(128)),
                ),
                child: const Text("إعادة المحاولة"),
              ),
            ],
          ),
        ),
      );
    } else if (subs.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.forum_outlined,
              size: 60,
              color: Colors.white.withAlpha(179),
            ),
            const SizedBox(height: 10),
            Text(
              "مفيش أقسام لسه",
              style: TextStyle(color: Colors.white.withAlpha(204)),
            ),
          ],
        ),
      );
    } else if (filtered.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.search_off,
              size: 60,
              color: Colors.white.withAlpha(179),
            ),
            const SizedBox(height: 10),
            Text(
              "لا توجد نتائج",
              style: TextStyle(color: Colors.white.withAlpha(204)),
            ),
          ],
        ),
      );
    } else {
      content = ListView.separated(
        padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(90)),
        itemCount: filtered.length,
        separatorBuilder: (_, __) => SizedBox(height: context.rs(12)),
        itemBuilder: (context, i) {
          final s = filtered[i];
          final id = (s["id"] as num?)?.toInt();
          final name = s["subject_name"]?.toString() ?? "Sub";

          if (id == null) return const SizedBox.shrink();
          return _GroupCard(
            id: id,
            name: name,
            sub: s,
            accent: _colorForName(name),
            icon: _iconForName(name, (s["category"] ?? "").toString()),
            members: _readInt(s, const [
              "members",
              "members_count",
              "member_count",
            ], 0),
            posts: _readInt(s, const ["posts", "posts_count", "post_count"], 0),
            description: _readString(s, const [
              "description",
              "about",
              "summary",
            ], "مجتمع طلابي لمشاركة الخبرات والمشاريع والنقاشات"),
            coverUrl: _readString(s, const [
              "cover_url",
              "cover",
              "image_url",
              "image",
            ], ""),
            isMember: s["is_member"] == true,
            joining: _joiningIds.contains(id),
            onToggleMember: () => _toggleMembership(s),
            onOpenResult: _applyMembershipResult,
          );
        },
      );
    }

    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          "المجتمعات",
          style: TextStyle(
            color: isDark ? AppColors.textPrimary : colorScheme.onSurface,
            fontWeight: FontWeight.bold,
            fontSize: context.sp(20, min: 18, max: 22),
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: isDark ? AppColors.textPrimary : colorScheme.onSurface,
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SizedBox(height: context.rs(8)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.rs(16)),
                  child: TextField(
                    controller: _searchController,
                    style: TextStyle(color: isDark ? AppColors.textPrimary : colorScheme.onSurface),
                    textInputAction: TextInputAction.search,
                    inputFormatters: [LengthLimitingTextInputFormatter(80)],
                    onSubmitted: (v) {
                      _queryDebounce?.cancel();
                      _setQueryNow(v);
                    },
                    onChanged: _onQueryChanged,
                    decoration: InputDecoration(
                      hintText: "ابحث عن مجموعة...",
                      hintStyle: TextStyle(color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(120)),
                      prefixIcon: Icon(
                        Icons.search,
                        color: (isDark ? AppColors.textSecondary : colorScheme.onSurface).withAlpha(120),
                        size: context.rs(22),
                      ),
                      filled: true,
                      fillColor: isDark ? AppColors.secondaryBg1 : colorScheme.surface,
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: context.rs(16),
                        vertical: context.rs(12),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(context.rs(AppRadius.search)),
                        borderSide: BorderSide(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(20)),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(context.rs(AppRadius.search)),
                        borderSide: BorderSide(color: AppColors.primaryBlue, width: 1.5),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(context.rs(AppRadius.search)),
                      ),
                    ),
                  ),
                ),
                SizedBox(height: context.rs(14)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: context.rs(16)),
                  child: Text(
                    "استكشاف المجتمعات",
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      color: isDark ? AppColors.textPrimary : colorScheme.onSurface,
                      fontWeight: FontWeight.w800,
                      fontSize: context.sp(18, min: 16, max: 20),
                    ),
                  ),
                ),
                SizedBox(height: context.rs(10)),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () =>
                        context.read<ForumSubsController>().refresh(),
                    child: content,
                  ),
                ),
              ],
            ),
          ),
          if (controller.refreshing && subs.isNotEmpty)
              Positioned(
                left: 0,
                right: 0,
                top: 0,
                child: LinearProgressIndicator(
                  minHeight: context.rs(2),
                  backgroundColor: Colors.transparent,
                  color: isDark ? AppColors.textPrimary : colorScheme.primary,
                ),
              ),
        ],
      ),
    );
  }
}

class _GroupsSkeletonList extends StatelessWidget {
  const _GroupsSkeletonList();

  @override
  Widget build(BuildContext context) {
    return ListView.separated(
      padding: EdgeInsets.fromLTRB(context.rs(16), 0, context.rs(16), context.rs(90)),
      itemCount: 5,
      separatorBuilder: (_, __) => SizedBox(height: context.rs(12)),
      itemBuilder: (context, index) {
        return const _SkeletonGroupCard();
      },
    );
  }
}

class _SkeletonGroupCard extends StatelessWidget {
  const _SkeletonGroupCard();

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final colorScheme = Theme.of(context).colorScheme;
    final base = isDark ? AppColors.bgNavy : colorScheme.surface;
    final cardHeight = context.rs(180, min: 160, max: 200);

    return Container(
      height: cardHeight,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(context.rs(28)),
        border: Border.all(color: isDark ? Colors.white.withAlpha(15) : colorScheme.onSurface.withAlpha(12)),
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(context.rs(28)),
        child: Container(
          color: base,
          padding: EdgeInsets.all(context.rs(16)),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _bar(context, width: context.rs(74), height: context.rs(28)),
                  _bar(context, width: context.rs(48), height: context.rs(48), radius: context.rs(16)),
                ],
              ),
              SizedBox(height: context.rs(12)),
              _bar(context, width: context.rs(160), height: context.rs(18)),
              SizedBox(height: context.rs(8)),
              _bar(context, width: context.rs(110), height: context.rs(12)),
              SizedBox(height: context.rs(10)),
              _bar(context, width: double.infinity, height: context.rs(12)),
              SizedBox(height: context.rs(8)),
              _bar(context, width: context.rs(220), height: context.rs(12)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar(
    BuildContext context, {
    required double width,
    required double height,
    double radius = 8,
  }) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return Align(
      alignment: Alignment.centerRight,
      child: Container(
        width: width,
        height: height,
        decoration: BoxDecoration(
          color: isDark ? Colors.white.withAlpha(28) : Colors.black.withAlpha(15),
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
    );
  }
}


class _GroupCard extends StatelessWidget {
  final int id;
  final String name;
  final Map<String, dynamic> sub;
  final Color accent;
  final IconData icon;
  final int members;
  final int posts;
  final String description;
  final String coverUrl;
  final bool isMember;
  final bool joining;
  final VoidCallback onToggleMember;
  final void Function(Map<String, dynamic> result) onOpenResult;

  const _GroupCard({
    required this.id,
    required this.name,
    required this.sub,
    required this.accent,
    required this.icon,
    required this.members,
    required this.posts,
    required this.description,
    required this.coverUrl,
    required this.isMember,
    required this.joining,
    required this.onToggleMember,
    required this.onOpenResult,
  });

  @override
  Widget build(BuildContext context) {
    final hasCover = coverUrl.trim().isNotEmpty;
    final cardHeight = context.rs(180, min: 160, max: 200);

    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;

    return GestureDetector(
      onTap: () async {
        HapticFeedback.lightImpact();
        final result = await Navigator.push<Map<String, dynamic>>(
          context,
          MaterialPageRoute(
            builder: (_) =>
                ForumPostsScreen(subId: id, subName: name, sub: sub),
          ),
        );
        if (result != null) onOpenResult(result);
      },
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: ClipRRect(
          borderRadius: BorderRadius.circular(context.rs(AppRadius.card)),
          child: Container(
            height: cardHeight,
            decoration: BoxDecoration(
              gradient: isDark ? AppGradients.cardGradient : LinearGradient(
                begin: Alignment.topRight,
                end: Alignment.bottomLeft,
                colors: [
                  colorScheme.surface,
                  Color.lerp(colorScheme.surface, colorScheme.primary, 0.08)!,
                ],
              ),
              boxShadow: isDark 
                ? AppShadows.cardShadow
                : [
                    BoxShadow(
                      color: Colors.black.withAlpha(40),
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                    BoxShadow(
                      color: Colors.black.withAlpha(15),
                      blurRadius: 24,
                      offset: const Offset(0, 12),
                    ),
                  ],
              border: Border.all(color: isDark ? AppColors.border : colorScheme.onSurface.withAlpha(15)),
            ),
            child: Stack(
              children: [
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [accent.withAlpha(isDark ? 40 : 20), Colors.transparent],
                        ),
                      ),
                    ),
                  ),
                ),
                if (hasCover)
                  Positioned.fill(
                    child: Opacity(
                      opacity: isDark ? 0.6 : 0.8,
                      child: Image.network(
                        coverUrl,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                      ),
                    ),
                  ),
                // Geometric patterns overlay - no halo background
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  child: ClipRRect(
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(context.rs(AppRadius.card)),
                      bottomRight: Radius.circular(context.rs(AppRadius.card)),
                    ),
                    child: Container(
                      height: cardHeight * 0.6,
                      decoration: BoxDecoration(
                        color: Colors.transparent,
                      ),
                      child: CustomPaint(
                        painter: ForumGroupDecorator(
                          groupIndex: id,
                          isDark: isDark,
                          accentColor: accent,
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned.fill(
                  child: Padding(
                    padding: EdgeInsets.all(context.rs(16)),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            InkWell(
                              borderRadius: BorderRadius.circular(context.rs(12)),
                              onTap: joining ? null : onToggleMember,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: context.rs(10),
                                  vertical: context.rs(6),
                                ),
                                decoration: BoxDecoration(
                                  color: isDark ? Colors.black.withAlpha(80) : colorScheme.primary.withAlpha(20),
                                  borderRadius: BorderRadius.circular(context.rs(12)),
                                  border: Border.all(
                                    color: isDark ? Colors.white.withAlpha(30) : colorScheme.primary.withAlpha(40),
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Text(
                                      isMember ? "عضو" : "انضم",
                                      style: TextStyle(
                                        color: isDark ? Colors.white : colorScheme.primary,
                                        fontWeight: FontWeight.w700,
                                        fontSize: context.sp(12, min: 10, max: 14),
                                      ),
                                    ),
                                    SizedBox(width: context.rs(6)),
                                    joining
                                        ? SizedBox(
                                            width: context.rs(12),
                                            height: context.rs(12),
                                            child: CircularProgressIndicator(
                                              strokeWidth: 2,
                                              color: isDark ? AppColors.primaryBlue : colorScheme.primary,
                                            ),
                                          )
                                        : Icon(
                                            isMember ? Icons.check : Icons.add,
                                            color: isDark ? Colors.white : colorScheme.primary,
                                            size: context.rs(14),
                                          ),
                                  ],
                                ),
                              ),
                            ),
                            Container(
                              width: context.rs(48),
                              height: context.rs(48),
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [accent, Color.lerp(accent, isDark ? Colors.black : Colors.white, 0.2)!],
                                ),
                                borderRadius: BorderRadius.circular(context.rs(16)),
                              ),
                              child: Icon(icon, color: Colors.white, size: context.rs(26)),
                            ),
                          ],
                        ),
                        SizedBox(height: context.rs(10)),
                        Text(
                          name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            color: isDark ? Colors.white : Colors.black,
                            fontSize: context.sp(18, min: 16, max: 20),
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                        SizedBox(height: context.rs(6)),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.end,
                          children: [
                            Text(
                              "$members عضو",
                              style: TextStyle(
                                color: isDark ? Colors.white70 : Colors.black87,
                                fontSize: context.sp(12, min: 10, max: 14),
                              ),
                            ),
                            SizedBox(width: context.rs(8)),
                            Container(
                              width: context.rs(4),
                              height: context.rs(4),
                              decoration: BoxDecoration(
                                color: (isDark ? Colors.white38 : Colors.black38),
                                shape: BoxShape.circle,
                              ),
                            ),
                            SizedBox(width: context.rs(8)),
                            Text(
                              "$posts منشور",
                              style: TextStyle(
                                color: isDark ? Colors.white70 : Colors.black87,
                                fontSize: context.sp(12, min: 10, max: 14),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: context.rs(8)),
                        Text(
                          description,
                          textAlign: TextAlign.right,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: (isDark ? Colors.white : colorScheme.onSurface).withAlpha(160),
                            fontSize: context.sp(14, min: 12, max: 16),
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
