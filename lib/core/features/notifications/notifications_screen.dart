import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/home_list_items.dart";
import "package:bis_alazhar/core/utils/app_responsive.dart";

import "controllers/notifications_controller.dart";

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool _bootstrapped = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_bootstrapped) return;
    _bootstrapped = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<NotificationsController>().ensureLoaded();
    });
  }

  void _snack(String msg) {
    final colorScheme = Theme.of(context).colorScheme;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: TextStyle(color: colorScheme.onPrimary)),
        backgroundColor: colorScheme.primary,
      ),
    );
  }

  Future<void> _read(int? id) async {
    if (id == null) {
      _snack("معرف الإشعار غير صحيح.");
      return;
    }
    try {
      await context.read<NotificationsController>().markRead(
        notificationId: id,
      );
      _snack("تم ✅");
    } on DioException catch (e) {
      final error = e.response?.data?.toString() ?? "فشل";
      _snack(error);
    } catch (e) {
      _snack("فشل: $e");
    }
  }

  @override
  Widget build(BuildContext context) {
    final controller = context.watch<NotificationsController>();
    final colorScheme = Theme.of(context).colorScheme;

    Widget content;
    if (controller.loading && controller.items.isEmpty) {
      content = Center(
        child: CircularProgressIndicator(color: colorScheme.primary),
      );
    } else if (controller.error != null && controller.items.isEmpty) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(16.0),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                Icons.signal_wifi_connected_no_internet_4,
                size: 56,
                color: colorScheme.onSurface.withAlpha(179),
              ),
              const SizedBox(height: 10),
              Text(
                "لا يوجد انترنت",
                style: TextStyle(
                  color: colorScheme.onSurface.withAlpha(204),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () =>
                    context.read<NotificationsController>().refresh(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: colorScheme.onSurface,
                  side: BorderSide(color: colorScheme.onSurface.withAlpha(128)),
                ),
                child: const Text("إعادة المحاولة"),
              ),
            ],
          ),
        ),
      );
    } else if (controller.items.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_off_outlined,
              size: 60,
              color: colorScheme.onSurface.withAlpha(179),
            ),
            const SizedBox(height: 10),
            Text(
              "مفيش إشعارات دلوقتي",
              style: TextStyle(color: colorScheme.onSurface.withAlpha(204)),
            ),
          ],
        ),
      );
    } else {
      content = ListView.separated(
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 80),
        itemCount: controller.items.length,
        separatorBuilder: (_, __) => const SizedBox(height: 12),
        itemBuilder: (context, i) {
          final n = controller.items[i];
          final id = (n["id"] as num?)?.toInt();
          return _NotificationCard(notification: n, onRead: () => _read(id));
        },
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text("الإشعارات"),
        actions: [
          IconButton(
            tooltip: "تحديث",
            onPressed: () => context.read<NotificationsController>().refresh(),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: Stack(
        children: [
          const AuroraBackground(),
          SafeArea(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const SizedBox(height: kToolbarHeight),
                Expanded(
                  child: RefreshIndicator(
                    onRefresh: () =>
                        context.read<NotificationsController>().refresh(),
                    child: content,
                  ),
                ),
              ],
            ),
          ),
          if (controller.refreshing && controller.items.isNotEmpty)
            Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: colorScheme.primary,
              ),
            ),
        ],
      ),
    );
  }
}

class _NotificationCard extends StatelessWidget {
  final Map<String, dynamic> notification;
  final VoidCallback onRead;

  const _NotificationCard({required this.notification, required this.onRead});

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final isDark = colorScheme.brightness == Brightness.dark;
    final title = notification["title"]?.toString() ?? "Notification";
    final body =
        notification["message"]?.toString() ??
        notification["body"]?.toString() ??
        "";
    final read = notification["is_read"] == true;

    return GestureDetector(
      onTap: () {
        showDialog(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: colorScheme.surface,
            title: Text(title, style: TextStyle(color: colorScheme.onSurface)),
            content: Text(body, style: TextStyle(color: colorScheme.onSurface.withAlpha(200))),
            actions: [
              if (!read)
                TextButton(
                  onPressed: () {
                    Navigator.pop(context);
                    onRead();
                  },
                  child: const Text("Mark as read"),
                ),
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text("Close"),
              ),
            ],
          ),
        );
      },
      child: HomeSurfaceCard(
        opacity: read ? 0.82 : 1,
        borderRadius: 32,
        padding: EdgeInsets.symmetric(
          horizontal: context.rs(14, min: 12, max: 16),
          vertical: context.rs(12, min: 10, max: 14),
        ),
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            children: [
              Container(
                width: context.rs(52, min: 44, max: 56),
                height: context.rs(52, min: 44, max: 56),
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: read
                      ? colorScheme.onSurface.withAlpha(16)
                      : colorScheme.primary.withAlpha(40),
                ),
                child: Icon(
                  read
                      ? Icons.notifications_none_outlined
                      : Icons.notifications_active,
                  size: context.rs(26, min: 22, max: 28),
                  color: read ? colorScheme.onSurface.withAlpha(150) : colorScheme.primary,
                ),
              ),
              SizedBox(width: context.rs(10, min: 8, max: 12)),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: context.sp(15, min: 13, max: 16),
                        fontWeight: FontWeight.w700,
                        color: read
                            ? colorScheme.onSurface.withAlpha(185)
                            : colorScheme.onSurface,
                      ),
                    ),
                    if (body.isNotEmpty)
                      Padding(
                        padding: EdgeInsets.only(top: context.rs(3, min: 2, max: 4)),
                        child: Text(
                          body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: context.sp(12, min: 11, max: 13),
                            color: colorScheme.onSurface.withAlpha(158),
                          ),
                        ),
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
}
