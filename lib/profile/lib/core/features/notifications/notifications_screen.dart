import "package:dio/dio.dart";
import "package:flutter/material.dart";
import "package:provider/provider.dart";

import "package:bis_alazhar/app/widgets/aurora_background.dart";
import "package:bis_alazhar/app/widgets/home_list_items.dart";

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
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg, style: const TextStyle(color: Colors.white)),
        backgroundColor: const Color(0xFF122342),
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

    Widget content;
    if (controller.loading && controller.items.isEmpty) {
      content = const Center(
        child: CircularProgressIndicator(color: Colors.white),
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
                color: Colors.white.withAlpha(179),
              ),
              const SizedBox(height: 10),
              Text(
                "لا يوجد انترنت",
                style: TextStyle(
                  color: Colors.white.withAlpha(204),
                  fontWeight: FontWeight.w700,
                ),
              ),
              const SizedBox(height: 14),
              OutlinedButton(
                onPressed: () =>
                    context.read<NotificationsController>().refresh(),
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
    } else if (controller.items.isEmpty) {
      content = Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.notifications_off_outlined,
              size: 60,
              color: Colors.white.withAlpha(179),
            ),
            const SizedBox(height: 10),
            Text(
              "مفيش إشعارات دلوقتي",
              style: TextStyle(color: Colors.white.withAlpha(204)),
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
          // WHY: Avoid extra allocations while building large lists.
          final n = controller.items[i];
          final id = (n["id"] as num?)?.toInt();
          return _NotificationCard(notification: n, onRead: () => _read(id));
        },
      );
    }

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text(
          "الإشعارات",
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.transparent,
        elevation: 0,
        foregroundColor: Colors.white,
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
            const Positioned(
              left: 0,
              right: 0,
              top: 0,
              child: LinearProgressIndicator(
                minHeight: 2,
                backgroundColor: Colors.transparent,
                color: Color(0xFF2ED8B6),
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
    final cs = Theme.of(context).colorScheme;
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
            title: Text(title),
            content: Text(body),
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
        child: Directionality(
          textDirection: TextDirection.rtl,
          child: Row(
            children: [
              Container(
                width: 62,
                height: 62,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: read
                      ? Colors.white.withAlpha(16)
                      : const Color(0xFF53D8FF),
                ),
                child: Icon(
                  read
                      ? Icons.notifications_none_outlined
                      : Icons.notifications_active,
                  size: 30,
                  color: read ? Colors.white70 : const Color(0xFF0B1732),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.right,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: read
                            ? Colors.white.withAlpha(185)
                            : Colors.white,
                      ),
                    ),
                    if (body.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.only(top: 4),
                        child: Text(
                          body,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          textAlign: TextAlign.right,
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.white.withAlpha(158),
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
