import "dart:ui";
import "dart:async";

import "package:flutter/foundation.dart";
import "package:flutter/material.dart";
import 'package:bis_alazhar/app/widgets/aurora_background.dart';
import "package:bis_alazhar/core/storage/token_storage.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";
import "study_api.dart";
import "repositories/schedule_repository_impl.dart";

class _DayOption {
  const _DayOption({required this.key, required this.label});

  final String key;
  final String label;
}

const List<_DayOption> _kDayOptions = [
  _DayOption(key: "sat", label: "السبت"),
  _DayOption(key: "sun", label: "الأحد"),
  _DayOption(key: "mon", label: "الاثنين"),
  _DayOption(key: "tue", label: "الثلاثاء"),
  _DayOption(key: "wed", label: "الأربعاء"),
  _DayOption(key: "thu", label: "الخميس"),
  _DayOption(key: "fri", label: "الجمعة"),
];

const List<String> _kGroupOrder = ["A", "B", "C", "D"];

class ScheduleScreen extends StatefulWidget {
  const ScheduleScreen({super.key});

  @override
  State<ScheduleScreen> createState() => _ScheduleScreenState();
}

class _ScheduleScreenState extends State<ScheduleScreen> {
  final ScheduleRepositoryImpl _repository = ScheduleRepositoryImpl();
  bool _loading = true;
  bool _syncing = false;
  String? _error;
  List _items = [];
  int _selectedDayIndex = 0;
  int _selectedGroupIndex = 0;
  List<String> _availableGroups = const ["A"];
  String _cacheScope = "guest";

  @override
  void initState() {
    super.initState();
    _selectedDayIndex = _weekdayToIndex(DateTime.now().weekday);
    _initScopeAndLoad();
  }

  Future<void> _initScopeAndLoad() async {
    final universityId = await TokenStorage.getUniversityId();
    if (!mounted) return;
    setState(() {
      _cacheScope =
          (universityId == null || universityId.isEmpty) ? "guest" : universityId;
    });
    await _hydrateGroupsFromCache();
    await _load();
    unawaited(_refreshGroupsFromApi());
  }

  List<String> _normalizeGroupsFromApi(List<String> rawGroups) {
    final seen = <String>{};
    final ordered = <String>[];
    for (final group in _kGroupOrder) {
      if (rawGroups.contains(group) && seen.add(group)) {
        ordered.add(group);
      }
    }
    if (ordered.isEmpty) return const ["A"];
    return ordered;
  }

  Future<void> _hydrateGroupsFromCache() async {
    final cachedGroups = await TokenStorage.getScheduleGroups(scope: _cacheScope);
    final normalizedGroups = _normalizeGroupsFromApi(cachedGroups ?? const ["A"]);
    final savedGroup = await TokenStorage.getScheduleGroup(scope: _cacheScope);
    final selectedGroup = (savedGroup ?? normalizedGroups.first).trim().toUpperCase();
    final selectedIndex = normalizedGroups.indexOf(selectedGroup);
    if (!mounted) return;
    setState(() {
      _availableGroups = normalizedGroups;
      _selectedGroupIndex = selectedIndex >= 0 ? selectedIndex : 0;
    });
  }

  Future<void> _refreshGroupsFromApi() async {
    try {
      final token = await TokenStorage.getToken();
      if (token == null || token.isEmpty) {
        return;
      }

      final groups = await StudyApi.getScheduleGroups(token);
      final normalized = _normalizeGroupsFromApi(groups);
      final previousGroup = _availableGroups[_selectedGroupIndex];
      final nextGroup =
          normalized.contains(previousGroup) ? previousGroup : normalized.first;
      final nextIndex = normalized.indexOf(nextGroup);
      if (!mounted) return;
      setState(() {
        _availableGroups = normalized;
        _selectedGroupIndex = nextIndex >= 0 ? nextIndex : 0;
      });
      await TokenStorage.saveScheduleGroups(scope: _cacheScope, groups: normalized);
      await TokenStorage.saveScheduleGroup(scope: _cacheScope, group: nextGroup);

      if (nextGroup != previousGroup) {
        await _load();
      }
    } catch (_) {
      // Keep cached groups to avoid selector flicker on slow/failed network.
    }
  }

  Future<void> _load({bool forceRefresh = false}) async {
    final day = _kDayOptions[_selectedDayIndex].key;
    final safeGroups = _availableGroups.isEmpty ? const ["A"] : _availableGroups;
    final safeIndex =
        _selectedGroupIndex.clamp(0, safeGroups.length - 1).toInt();
    final group = safeGroups[safeIndex];

    final cached = forceRefresh
        ? null
        : await _repository.getCachedSchedule(
            scope: _cacheScope,
            day: day,
            group: group,
          );

    if (cached != null) {
      _items = cached.items.map((e) => e.toJson()).toList()
        ..sort(_scheduleSortComparator);
      _loading = false;
      _error = null;
      if (mounted) setState(() {});
    } else {
      setState(() {
        _loading = true;
        _error = null;
      });
    }

    if (mounted) setState(() => _syncing = true);
    try {
      final token = await TokenStorage.getToken();
      if (token == null) {
        throw Exception("User not logged in");
      }
      final sync = await _repository.syncSchedule(
        token: token,
        scope: _cacheScope,
        day: day,
        group: group,
      );
      final freshItems = sync.items.map((e) => e.toJson()).toList()
        ..sort(_scheduleSortComparator);
      final changed = _items.length != freshItems.length || sync.changed;
      _items = freshItems;
      _error = null;
      if (mounted && changed) setState(() {});
    } catch (e) {
      if (_items.isEmpty) {
        _error = "تعذر تحميل الجدول";
      }
    } finally {
      if (mounted) {
        setState(() {
          _loading = false;
          _syncing = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    Widget content;
    if (_loading && _items.isEmpty) {
      content = const Center(child: CircularProgressIndicator(color: Colors.white));
    } else if (_error != null) {
       content = Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.cloud_off, size: 56, color: Colors.white.withAlpha(179)),
              const SizedBox(height: 10),
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white.withAlpha(204), fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () => _load(forceRefresh: true),
                style: OutlinedButton.styleFrom(foregroundColor: Colors.white, side: BorderSide(color: Colors.white.withAlpha(128))),
                child: const Text("إعادة المحاولة"),
              ),
            ],
          ),
        ),
      );
    } else if (_items.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.calendar_today_outlined, size: 60, color: Colors.white.withAlpha(179)),
            const SizedBox(height: 10),
            Text("لا يوجد جدول متاح حالياً", style: TextStyle(color: Colors.white.withAlpha(204))),
          ],
        ),
      );
    } else {
      content = _buildScheduleList();
      /*
      content = RefreshIndicator(
        onRefresh: _load,
        child: ListView.builder(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          itemCount: _items.length,
          itemBuilder: (_, i) {
            if (_items[i] is! Map) return const SizedBox.shrink();
            final it = Map<String, dynamic>.from(_items[i] as Map);
            final subject = _pick(it, const [
              "subject",
              "subject_name",
              "name",
              "course_name",
              "course",
            ], "محاضرة");
            final day = _pick(it, const [
              "day",
              "weekday",
              "day_name",
              "day_label",
              "date",
            ], "اليوم غير محدد");
            final start = _formatTime(
              _pickValue(it, const [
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
                  _pickByKeyFragments(it, const ["start", "from", "begin"]),
            );
            final end = _formatTime(
              _pickValue(it, const [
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
                  _pickByKeyFragments(it, const ["end", "to", "finish"]),
            );
            final place = _pick(it, const [
              "place",
              "hall",
              "room",
              "location",
              "classroom",
            ], "");
            final hasRange = start != "--:--" || end != "--:--";
            final rangeText = _buildRangeText(start, end);
            final hasPlace = place.trim().isNotEmpty;
            return Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final isCompact = constraints.maxWidth < 360;
                  final iconSize = isCompact ? 50.0 : 58.0;
                  final iconInner = isCompact ? 24.0 : 28.0;
                  final cardPadding = EdgeInsets.symmetric(
                    horizontal: isCompact ? 12 : 16,
                    vertical: isCompact ? 12 : 14,
                  );
                  final maxChipWidth = constraints.maxWidth * (isCompact ? 0.55 : 0.4);
                  final placeChip = ConstrainedBox(
                    constraints: BoxConstraints(maxWidth: maxChipWidth),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                      decoration: BoxDecoration(
                        color: Colors.white.withAlpha(12),
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        place,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: cs.secondary,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  );
                  return HomeSurfaceCard(
                    padding: cardPadding,
                    child: Directionality(
                      textDirection: TextDirection.rtl,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Container(
                        width: iconSize,
                        height: iconSize,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: const Color(0xFF5C4A1E).withAlpha(96),
                        ),
                        child: Icon(
                          Icons.account_balance_rounded,
                          color: const Color(0xFFFFC857),
                          size: iconInner,
                        ),
                      ),
                      SizedBox(width: isCompact ? 10 : 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.end,
                          children: [
                            Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Expanded(
                                  child: Text(
                                    subject,
                                    textAlign: TextAlign.right,
                                    maxLines: isCompact ? 2 : 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      color: Colors.white,
                                      fontSize: 16,
                                    ),
                                  ),
                                ),
                                if (hasPlace && !isCompact) ...[
                                  const SizedBox(width: 8),
                                  placeChip,
                                ],
                              ],
                            ),
                            const SizedBox(height: 6),
                            Wrap(
                              alignment: WrapAlignment.end,
                              runAlignment: WrapAlignment.end,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              textDirection: TextDirection.rtl,
                              children: [
                                if (hasRange)
                                  Directionality(
                                    textDirection: TextDirection.ltr,
                                    child: Text(
                                      rangeText,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: Colors.white.withAlpha(172),
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                if (hasRange)
                                  Text(
                                    "â€¢",
                                    style: TextStyle(
                                      color: Colors.white.withAlpha(120),
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                Text(
                                  _formatDayLabel(day),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    color: Colors.white.withAlpha(172),
                                  ),
                                ),
                                if (hasPlace && isCompact) placeChip,
                              ],
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                    ),
                  );
                },
              ),
            );
          },
        ),
      );
      */
    }

    return Scaffold(
       extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: Text(
          "الجدول الدراسي",
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: context.sp(20, min: 18, max: 22),
          ),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Column(
              children: [
                SizedBox(height: context.rs(8)),
                _buildGroupSelector(),
                SizedBox(height: context.rs(10)),
                _buildDaySelector(),
                SizedBox(height: context.rs(8)),
                Expanded(
                  child: Stack(
                    children: [
                      content,
                      if (_syncing && _items.isEmpty)
                        Positioned(
                          top: 0,
                          left: 0,
                          right: 0,
                          child: LinearProgressIndicator(
                            minHeight: context.rs(2),
                            backgroundColor: Colors.transparent,
                            color: const Color(0xFF19D1FF),
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  void _selectDay(int index) {
    if (index == _selectedDayIndex) return;
    setState(() => _selectedDayIndex = index);
    _load();
  }

  void _selectGroup(int index) {
    if (index < 0 || index >= _availableGroups.length) return;
    if (index == _selectedGroupIndex) return;
    setState(() => _selectedGroupIndex = index);
    unawaited(
      TokenStorage.saveScheduleGroup(
        scope: _cacheScope,
        group: _availableGroups[index],
      ),
    );
    _load();
  }

  int _weekdayToIndex(int weekday) {
    switch (weekday) {
      case DateTime.saturday:
        return 0;
      case DateTime.sunday:
        return 1;
      case DateTime.monday:
        return 2;
      case DateTime.tuesday:
        return 3;
      case DateTime.wednesday:
        return 4;
      case DateTime.thursday:
        return 5;
      case DateTime.friday:
        return 6;
      default:
        return 0;
    }
  }

  bool _isSelectedDayToday() {
    final selectedDayKey = _kDayOptions[_selectedDayIndex].key;
    final todayDayKey = _kDayOptions[_weekdayToIndex(DateTime.now().weekday)].key;
    return selectedDayKey == todayDayKey;
  }

  bool _reduceEffects(BuildContext context) {
    final mq = MediaQuery.maybeOf(context);
    if (mq?.disableAnimations ?? false) return true;
    final shortestSide = mq?.size.shortestSide ?? 600;
    final isSmallScreen = shortestSide < 600;
    if (kIsWeb) return isSmallScreen;
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
      case TargetPlatform.iOS:
        return true;
      case TargetPlatform.fuchsia:
      case TargetPlatform.linux:
      case TargetPlatform.macOS:
      case TargetPlatform.windows:
        return isSmallScreen;
    }
  }

  Widget _buildDaySelector() {
    const accent = Color(0xFF3A6CFF);
    final height = context.rs(56, min: 48, max: 64);
    final itemWidth = context.rs(48, min: 40, max: 56);
    final fontSize = context.sp(12, min: 10, max: 14);

    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_kDayOptions.length, (index) {
              final option = _kDayOptions[index];
              final selected = index == _selectedDayIndex;
              return Container(
                margin: EdgeInsets.symmetric(horizontal: context.rs(10, min: 6, max: 12)),
                child: SizedBox(
                  width: itemWidth,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(context.rs(16)),
                    onTap: () => _selectDay(index),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          option.label,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: selected ? accent : Colors.white.withAlpha(150),
                            fontWeight: FontWeight.w700,
                            fontSize: fontSize,
                          ),
                        ),
                        SizedBox(height: context.rs(8, min: 4, max: 10)),
                        AnimatedContainer(
                          duration: const Duration(milliseconds: 180),
                          width: context.rs(4),
                          height: context.rs(4),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: selected ? accent : Colors.transparent,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }),
          ),
        ),
      ),
    );
  }

  Widget _buildGroupSelector() {
    const accent = Color(0xFF2A5BFF);
    final height = context.rs(72, min: 64, max: 80);
    final itemWidth = context.rs(72, min: 64, max: 80);
    final labelSize = context.sp(11, min: 9, max: 13);
    final valueSize = context.sp(18, min: 16, max: 22);

    return SizedBox(
      height: height,
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Center(
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: List.generate(_availableGroups.length, (index) {
              final selected = index == _selectedGroupIndex;
              return Container(
                margin: EdgeInsets.symmetric(horizontal: context.rs(6, min: 4, max: 8)),
                child: SizedBox(
                  width: itemWidth,
                  child: InkWell(
                    borderRadius: BorderRadius.circular(context.rs(14)),
                    onTap: () => _selectGroup(index),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: EdgeInsets.symmetric(vertical: context.rs(10, min: 8, max: 12)),
                      decoration: BoxDecoration(
                        color: selected ? accent : Colors.white.withAlpha(6),
                        borderRadius: BorderRadius.circular(context.rs(14)),
                        border: Border.all(
                          color: selected ? accent.withAlpha(200) : Colors.white.withAlpha(20),
                        ),
                        boxShadow: selected
                            ? [
                                BoxShadow(
                                  color: accent.withAlpha(120),
                                  blurRadius: context.rs(12, min: 8, max: 16),
                                  offset: Offset(0, context.rs(6, min: 4, max: 8)),
                                ),
                              ]
                            : [],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Text(
                            "Group",
                            style: TextStyle(
                              color: selected ? Colors.white.withAlpha(230) : Colors.white70,
                              fontWeight: FontWeight.w600,
                              fontSize: labelSize,
                            ),
                          ),
                          SizedBox(height: context.rs(4, min: 2, max: 6)),
                          Text(
                            _availableGroups[index],
                            style: TextStyle(
                              color: selected ? Colors.white : Colors.white.withAlpha(180),
                              fontWeight: FontWeight.w800,
                              fontSize: valueSize,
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
      ),
    );
  }

  Widget _buildScheduleList() {
    final reduceEffects = _reduceEffects(context);
    return RefreshIndicator(
      onRefresh: () => _load(forceRefresh: true),
      child: Stack(
        children: [
          Positioned.fill(
            child: Align(
              alignment: Alignment.centerRight,
              child: Container(
                margin: EdgeInsets.only(right: context.rs(19, min: 16, max: 22)),
                width: context.rs(2),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [
                      Colors.transparent,
                      const Color(0xFF334155).withAlpha(140),
                      Colors.transparent,
                    ],
                  ),
                ),
              ),
            ),
          ),
          ListView.builder(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(context.rs(16), context.rs(4), context.rs(16), context.rs(24)),
            itemCount: _items.length,
            itemBuilder: (_, i) {
              if (_items[i] is! Map) return const SizedBox.shrink();
              final it = Map<String, dynamic>.from(_items[i] as Map);
              final subject = _pick(it, const [
                "subject",
                "subject_name",
                "name",
                "course_name",
                "course",
              ], "محاضرة");
              final code = _pick(it, const [
                "code",
                "subject_code",
                "course_code",
                "course_id",
                "subject_id",
              ], "");
              final start = _formatTime(
                _pickValue(it, const [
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
                    _pickByKeyFragments(it, const ["start", "from", "begin"]),
              );
              final end = _formatTime(
                _pickValue(it, const [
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
                    _pickByKeyFragments(it, const ["end", "to", "finish"]),
              );
              final place = _pick(it, const [
                "place",
                "hall",
                "room",
                "location",
                "classroom",
              ], "");
              final type = _resolveType(it);
              final isActive = _isSelectedDayToday() && _isNowActive(start, end);
              return Padding(
                padding: EdgeInsets.only(bottom: context.rs(16), right: context.rs(40)),
                child: Stack(
                  children: [
                    _buildScheduleCard(
                      subject: subject,
                      code: code,
                      place: place,
                      start: start,
                      end: end,
                      type: type,
                      isActive: isActive,
                      reduceEffects: reduceEffects,
                    ),
                    Positioned.fill(
                      child: Align(
                        alignment: Alignment.centerRight,
                        child: Padding(
                          padding: EdgeInsets.only(right: context.rs(13, min: 10, max: 16)),
                          child: Transform.translate(
                            offset: Offset(context.rs(55, min: 45, max: 65), 0),
                            child: Container(
                              width: context.rs(12, min: 10, max: 14),
                              height: context.rs(12, min: 10, max: 14),
                              decoration: BoxDecoration(
                                shape: BoxShape.circle,
                                color: isActive
                                    ? _typeAccentColor(type)
                                    : Colors.white.withAlpha(60),
                                border: Border.all(
                                  color: const Color(0xFF0B1324),
                                  width: context.rs(2),
                                ),
                                boxShadow: isActive && !reduceEffects
                                    ? [
                                        BoxShadow(
                                          color: _typeAccentColor(type).withAlpha(180),
                                          blurRadius: context.rs(14, min: 10, max: 18),
                                        ),
                                      ]
                                    : [],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildScheduleCard({
    required String subject,
    required String code,
    required String place,
    required String start,
    required String end,
    required String type,
    required bool isActive,
    required bool reduceEffects,
  }) {
    final accent = _typeAccentColor(type);
    final title = code.trim().isNotEmpty ? code : subject;
    final subtitle = code.trim().isNotEmpty ? subject : "";
    final rangeText = _buildRangeText(start, end);
    final showActiveEffects = isActive && !reduceEffects;
    final cardBorderColor = isActive ? accent.withAlpha(150) : Colors.white.withAlpha(20);

    return ClipRRect(
      borderRadius: BorderRadius.circular(context.rs(16)),
      child: BackdropFilter(
        filter: ImageFilter.blur(
          sigmaX: reduceEffects ? 0 : context.rs(16),
          sigmaY: reduceEffects ? 0 : context.rs(16),
        ),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          padding: EdgeInsets.all(context.rs(20, min: 16, max: 24)),
          decoration: BoxDecoration(
            color: const Color(0xFF0F172A).withAlpha(153),
            borderRadius: BorderRadius.circular(context.rs(16)),
            border: Border.all(color: cardBorderColor),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withAlpha(reduceEffects ? 70 : 90),
                blurRadius: context.rs(reduceEffects ? 10 : 18),
                offset: Offset(0, context.rs(reduceEffects ? 6 : 12)),
              ),
            ],
          ),
          child: Stack(
            children: [
              if (showActiveEffects)
                Positioned(
                  right: -context.rs(40),
                  top: -context.rs(40),
                  child: Container(
                    width: context.rs(160, min: 120, max: 200),
                    height: context.rs(160, min: 120, max: 200),
                    decoration: BoxDecoration(
                      gradient: RadialGradient(
                        colors: [
                          accent.withAlpha(90),
                          Colors.transparent,
                        ],
                      ),
                    ),
                  ),
                ),
              if (showActiveEffects)
                Positioned(
                  left: 0,
                  top: context.rs(6),
                  bottom: context.rs(6),
                  child: Container(
                    width: context.rs(4),
                    decoration: BoxDecoration(
                      color: accent,
                      borderRadius: BorderRadius.circular(context.rs(10)),
                      boxShadow: [
                        BoxShadow(
                          color: accent.withAlpha(140),
                          blurRadius: context.rs(12),
                        ),
                      ],
                    ),
                  ),
                ),
              Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Row(
                      textDirection: TextDirection.rtl,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: SizedBox(
                            height: context.rs(60, min: 50, max: 70),
                            child: Stack(
                              children: [
                                Positioned(
                                  right: 0,
                                  left: 0,
                                  top: 0,
                                  child: Align(
                                    alignment: Alignment.centerRight,
                                    child: FittedBox(
                                      fit: BoxFit.scaleDown,
                                      alignment: Alignment.centerRight,
                                      child: Text(
                                        title,
                                        textAlign: TextAlign.right,
                                        maxLines: 1,
                                        softWrap: false,
                                        overflow: TextOverflow.visible,
                                        style: TextStyle(
                                          color: Colors.white,
                                          fontSize: context.sp(20, min: 18, max: 24),
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                Positioned(
                                  right: 0,
                                  left: 0,
                                  bottom: 0,
                                  child: Text(
                                    "محاضرة أساسية",
                                    textAlign: TextAlign.right,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: Colors.white.withAlpha(170),
                                      fontSize: context.sp(11, min: 9, max: 13),
                                      fontWeight: FontWeight.w600,
                                      letterSpacing: 0.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        if (place.trim().isNotEmpty) ...[
                          SizedBox(width: context.rs(12, min: 8, max: 16)),
                          _buildPlaceChip(place, accent),
                        ],
                      ],
                    ),
                    SizedBox(height: context.rs(20, min: 16, max: 24)),
                    Row(
                      textDirection: TextDirection.rtl,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        _buildTimeRow(rangeText),
                        Container(
                          width: context.rs(40, min: 34, max: 46),
                          height: context.rs(40, min: 34, max: 46),
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: const Color(0xFF132033),
                            border: Border.all(color: accent.withAlpha(90)),
                          ),
                          child: Icon(
                            _typeIcon(type),
                            color: accent,
                            size: context.rs(20, min: 18, max: 24),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildPlaceChip(String place, Color accent) {
    return IntrinsicWidth(
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: context.rs(10, min: 8, max: 12), vertical: context.rs(6, min: 4, max: 8)),
        decoration: BoxDecoration(
          color: const Color(0xFF0F1628).withAlpha(200),
          borderRadius: BorderRadius.circular(context.rs(12, min: 10, max: 14)),
          border: Border.all(color: accent.withAlpha(80)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.place_rounded, size: context.rs(14, min: 12, max: 16), color: accent),
            SizedBox(width: context.rs(6, min: 4, max: 8)),
            Text(
              place.toUpperCase(),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: accent,
                fontWeight: FontWeight.w700,
                fontSize: context.sp(11, min: 9, max: 13),
                letterSpacing: 0.8,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTimeRow(String text) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: context.rs(12, min: 10, max: 16), vertical: context.rs(8, min: 6, max: 10)),
      decoration: BoxDecoration(
        color: const Color(0xFF141F32),
        borderRadius: BorderRadius.circular(context.rs(12, min: 10, max: 14)),
        border: Border.all(color: Colors.white.withAlpha(24)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        textDirection: TextDirection.rtl,
        children: [
          Icon(Icons.access_time_rounded, size: context.rs(14, min: 12, max: 16), color: Colors.white.withAlpha(200)),
          SizedBox(width: context.rs(6, min: 4, max: 8)),
          Directionality(
            textDirection: TextDirection.ltr,
            child: Text(
              text,
              style: TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w700,
                fontSize: context.sp(12, min: 10, max: 14),
                fontFamily: "monospace",
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoChip({
    required IconData icon,
    required String text,
    bool ltr = false,
    bool mono = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white.withAlpha(8),
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: Colors.white.withAlpha(28)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: Colors.white.withAlpha(200)),
          const SizedBox(width: 6),
          Directionality(
            textDirection: ltr ? TextDirection.ltr : TextDirection.rtl,
            child: Text(
              text,
              style: TextStyle(
                color: Colors.white.withAlpha(200),
                fontWeight: FontWeight.w600,
                fontSize: 12,
                fontFamily: mono ? "monospace" : null,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTypeChip(String label, Color accent) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(999),
        border: Border.all(color: accent.withAlpha(170), width: 1.4),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: accent,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }

  String _resolveType(Map<String, dynamic> item) {
    final raw = _pick(item, const [
      "type",
      "session_type",
      "kind",
      "category",
      "lecture_type",
      "class_type",
    ], "lecture");
    final value = raw.toLowerCase().trim();
    if (value.contains("lab") || value.contains("معمل") || value.contains("مختبر")) {
      return "lab";
    }
    if (value.contains("workshop") ||
        value.contains("ورشة") ||
        value.contains("تدريب") ||
        value.contains("practice")) {
      return "workshop";
    }
    return "lecture";
  }

  Color _typeAccentColor(String type) {
    switch (type) {
      case "lab":
        return const Color(0xFF8A5CFF);
      case "workshop":
        return const Color(0xFFFF8A3D);
      default:
        return const Color(0xFF19D1FF);
    }
  }

  IconData _typeIcon(String type) {
    switch (type) {
      case "lab":
        return Icons.science_rounded;
      case "workshop":
        return Icons.handyman_rounded;
      default:
        return Icons.account_balance_rounded;
    }
  }

  String _typeLabel(String type) {
    switch (type) {
      case "lab":
        return "معمل";
      case "workshop":
        return "ورشة";
      default:
        return "محاضرة";
    }
  }
}

String _pick(Map<String, dynamic> item, List<String> keys, String fallback) {
  for (final key in keys) {
    final value = item[key];
    if (value != null && value.toString().trim().isNotEmpty) {
      return value.toString().trim();
    }
  }
  return fallback;
}

dynamic _pickValue(Map<String, dynamic> item, List<String> keys) {
  for (final key in keys) {
    final value = item[key];
    if (value != null && value.toString().trim().isNotEmpty) {
      return value;
    }
  }
  for (final parent in const ["time", "slot", "session", "lecture", "schedule"]) {
    final nested = item[parent];
    if (nested is Map) {
      for (final key in keys) {
        final value = nested[key];
        if (value != null && value.toString().trim().isNotEmpty) {
          return value;
        }
      }
    }
  }
  return null;
}

dynamic _pickByKeyFragments(Map<String, dynamic> item, List<String> fragments) {
  for (final entry in item.entries) {
    final key = entry.key.toLowerCase().replaceAll(RegExp(r"[\s_\-/]"), "");
    if (fragments.any((f) => key.contains(f))) {
      final value = entry.value;
      if (value != null && value is! Map && value.toString().trim().isNotEmpty) {
        return value;
      }
    }
  }
  for (final nested in item.values) {
    if (nested is Map) {
      final found = _pickByKeyFragments(Map<String, dynamic>.from(nested), fragments);
      if (found != null) return found;
    }
  }
  return null;
}

String _formatDayLabel(String value) {
  final key = _normalizeDigits(value.trim().toLowerCase())
      .replaceAll(RegExp(r"[\s_\-/]"), "");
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
  return map[key] ?? value.trim();
}

String _buildRangeText(String start, String end) {
  final startUi = _toDisplayHour(start);
  final endUi = _toDisplayHour(end);
  if (startUi != "--:--" && endUi != "--:--") return "$startUi - $endUi";
  if (startUi != "--:--") return startUi;
  if (endUi != "--:--") return endUi;
  return "غير محدد";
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

  final m = RegExp(r"^(\d{1,2})(?:[:\.](\d{2})(?:[:\.]\d{2})?)?$").firstMatch(text);
  if (m == null) return "--:--";
  final h = int.tryParse(m.group(1)!);
  final mm = int.tryParse(m.group(2) ?? "00");
  if (h == null || mm == null || h > 23 || mm > 59) return "--:--";
  return _hhmm(h, mm);
}

int _scheduleSortComparator(Map<String, dynamic> a, Map<String, dynamic> b) {
  final ad = _dayNumber(
    _pick(a, const ["day", "weekday", "day_name", "day_label", "date"], ""),
  );
  final bd = _dayNumber(
    _pick(b, const ["day", "weekday", "day_name", "day_label", "date"], ""),
  );
  final today = DateTime.now().weekday;
  final ar = ad == null ? 99 : (ad - today + 7) % 7;
  final br = bd == null ? 99 : (bd - today + 7) % 7;
  if (ar != br) return ar.compareTo(br);

  final aStart = _formatTime(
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
        _pickByKeyFragments(a, const ["start", "from", "begin"]),
  );
  final bStart = _formatTime(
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
        _pickByKeyFragments(b, const ["start", "from", "begin"]),
  );
  return _timeMinutes(aStart).compareTo(_timeMinutes(bStart));
}

int _timeMinutes(String value) {
  if (value == "--:--") return 9999;
  final parts = value.split(":");
  final h = int.tryParse(parts.first);
  final m = int.tryParse(parts.length > 1 ? parts[1] : "");
  if (h == null || m == null) return 9999;
  return (h * 60) + m;
}

int? _dayNumber(String? raw) {
  if (raw == null || raw.trim().isEmpty) return null;
  final key = _normalizeDigits(raw.toLowerCase()).replaceAll(
    RegExp(r"[\s_\-/]"),
    "",
  );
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

bool _isNowActive(String start, String end) {
  if (start == "--:--" || end == "--:--") return false;
  final now = DateTime.now();
  final sParts = start.split(":");
  final eParts = end.split(":");
  if (sParts.length < 2 || eParts.length < 2) return false;
  final sH = int.tryParse(sParts[0]);
  final sM = int.tryParse(sParts[1]);
  final eH = int.tryParse(eParts[0]);
  final eM = int.tryParse(eParts[1]);
  if (sH == null || sM == null || eH == null || eM == null) return false;
  final s = DateTime(now.year, now.month, now.day, sH, sM);
  final e = DateTime(now.year, now.month, now.day, eH, eM);
  if (e.isBefore(s)) return false;
  return (now.isAfter(s) || now.isAtSameMomentAs(s)) &&
      (now.isBefore(e) || now.isAtSameMomentAs(e));
}




