import "package:bis_alazhar/app/theme.dart";
import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/core/features/focus_mode/focus_blocker_service.dart";
import "package:bis_alazhar/core/utils/responsive.dart";
import "package:flutter/material.dart";

class BlockedAppsScreen extends StatefulWidget {
  const BlockedAppsScreen({
    super.key,
    required this.initialBlockedApps,
    this.sessionActive = false,
  });

  final Set<String> initialBlockedApps;
  final bool sessionActive;

  @override
  State<BlockedAppsScreen> createState() => _BlockedAppsScreenState();
}

class _BlockedAppsScreenState extends State<BlockedAppsScreen> {
  final FocusBlockerService _service = FocusBlockerService.instance;
  final Set<String> _selected = {};
  List<BlockedAppInfo> _apps = const [];
  bool _loading = true;
  bool _accessEnabled = false;

  final Set<String> _recommendedPackages = const {
    "com.instagram.android",
    "com.zhiliaoapp.musically",
    "com.facebook.katana",
    "com.twitter.android",
    "com.snapchat.android",
    "com.google.android.youtube",
    "com.tencent.ig",
    "com.dts.freefireth",
    "com.activision.callofduty.shooter",
  };

  @override
  void initState() {
    super.initState();
    _selected.addAll(widget.initialBlockedApps);
    _loadApps();
  }

  Future<void> _loadApps() async {
    final apps = await _service.fetchInstalledApps();
    final accessEnabled = await _service.isAccessibilityEnabled();
    apps.sort((a, b) {
      final aRec = _recommendedPackages.contains(a.packageName);
      final bRec = _recommendedPackages.contains(b.packageName);
      if (aRec != bRec) return aRec ? -1 : 1;
      return a.label.toLowerCase().compareTo(b.label.toLowerCase());
    });
    if (!mounted) return;
    setState(() {
      _apps = apps;
      _loading = false;
      _accessEnabled = accessEnabled;
    });
  }

  Future<void> _toggleApp(String packageName, bool enabled) async {
    setState(() {
      if (enabled) {
        _selected.add(packageName);
      } else {
        _selected.remove(packageName);
      }
    });
    await FocusBlockerCache.saveBlockedApps(_selected);
    await _service.setBlockedApps(_selected);
    if (widget.sessionActive) {
      await _service.setSessionActive(true);
    }
  }

  Future<void> _openAccessibility() async {
    await _service.openAccessibilitySettings();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final padding = EdgeInsets.symmetric(
      horizontal: Responsive.rs(context, 18, min: 14, max: 22),
      vertical: Responsive.rs(context, 16, min: 12, max: 20),
    );

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, result) {
        if (!didPop) {
          Navigator.of(context).pop(_selected);
        }
      },
      child: Scaffold(
        backgroundColor: theme.scaffoldBackgroundColor,
        body: Stack(
          children: [
            const AuroraBackground(),
            SafeArea(
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  children: [
                    Padding(
                      padding: padding,
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: () => Navigator.of(context).pop(_selected),
                            icon: Icon(
                              Icons.arrow_back_rounded,
                              color: colorScheme.onSurface,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            "التطبيقات المحجوبة",
                            style: TextStyle(
                              color: colorScheme.onSurface,
                              fontSize: Responsive.font(context, 18, min: 16, max: 20),
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (!_accessEnabled)
                      Padding(
                        padding: padding.copyWith(top: 0),
                        child: _buildAccessCard(context),
                      ),
                    Expanded(
                      child: _loading
                          ? Center(
                              child: CircularProgressIndicator(color: colorScheme.primary),
                            )
                          : ListView.separated(
                              padding: padding,
                              itemCount: _apps.length,
                              separatorBuilder: (_, __) =>
                                  SizedBox(height: Responsive.rs(context, 10, min: 8, max: 12)),
                              itemBuilder: (context, index) {
                                final app = _apps[index];
                                final enabled = _selected.contains(app.packageName);
                                return _AppTile(
                                  app: app,
                                  enabled: enabled,
                                  onChanged: (value) =>
                                      _toggleApp(app.packageName, value),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAccessCard(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final radius = Responsive.rs(context, 20, min: 16, max: 24);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.rs(context, 14, min: 12, max: 16),
        vertical: Responsive.rs(context, 12, min: 10, max: 14),
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 16 : 8)),
      ),
      child: Row(
        children: [
          const Icon(Icons.lock_outline, color: Color(0xFFFFA227)),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              "فعّل إذن الوصول لتفعيل حظر التطبيقات أثناء وضع التركيز.",
              style: TextStyle(
                color: colorScheme.onSurface.withAlpha(180),
                fontSize: Responsive.font(context, 12, min: 11, max: 13),
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          TextButton(
            onPressed: _openAccessibility,
            child: Text(
              "تفعيل",
              style: TextStyle(color: colorScheme.primary),
            ),
          ),
        ],
      ),
    );
  }
}

class _AppTile extends StatelessWidget {
  const _AppTile({
    required this.app,
    required this.enabled,
    required this.onChanged,
  });

  final BlockedAppInfo app;
  final bool enabled;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final radius = Responsive.rs(context, 20, min: 16, max: 24);
    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: Responsive.rs(context, 14, min: 12, max: 16),
        vertical: Responsive.rs(context, 12, min: 10, max: 14),
      ),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        color: colorScheme.surface,
        border: Border.all(color: colorScheme.onSurface.withAlpha(isDark ? 16 : 8)),
      ),
      child: Row(
        children: [
          _AppIcon(app: app),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              app.label,
              style: TextStyle(
                color: colorScheme.onSurface,
                fontSize: Responsive.font(context, 14, min: 12, max: 16),
                fontWeight: FontWeight.w700,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          Switch.adaptive(
            value: enabled,
            onChanged: onChanged,
            activeThumbColor: const Color(0xFFFFA227),
            activeTrackColor: const Color(0xFFFFA227).withAlpha(90),
          ),
        ],
      ),
    );
  }
}

class _AppIcon extends StatelessWidget {
  const _AppIcon({required this.app});

  final BlockedAppInfo app;

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final size = Responsive.rs(context, 36, min: 30, max: 40);
    if (app.iconBytes != null) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.memory(
          app.iconBytes!,
          width: size,
          height: size,
          fit: BoxFit.cover,
        ),
      );
    }
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: colorScheme.onSurface.withAlpha(12),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: colorScheme.onSurface.withAlpha(16)),
      ),
      alignment: Alignment.center,
      child: Text(
        app.label.isEmpty ? "?" : app.label.characters.first,
        style: TextStyle(color: colorScheme.onSurface),
      ),
    );
  }
}
