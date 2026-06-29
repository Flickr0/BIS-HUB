import "package:bis_alazhar/app/theme_tokens.dart";
import "dart:async";

import "package:flutter/material.dart";
import "package:provider/provider.dart";
import "package:url_launcher/url_launcher.dart";

import "../../storage/token_storage.dart";
import "controllers/popup_messages_controller.dart";

class PopupMessageHost extends StatefulWidget {
  final Widget child;
  final GlobalKey<NavigatorState> navigatorKey;

  const PopupMessageHost({
    super.key,
    required this.child,
    required this.navigatorKey,
  });

  @override
  State<PopupMessageHost> createState() => _PopupMessageHostState();
}

class _PopupMessageHostState extends State<PopupMessageHost> {
  final Set<int> _shownIds = <int>{};
  final List<Map<String, dynamic>> _queue = <Map<String, dynamic>>[];
  bool _started = false;
  bool _showing = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncListener();
  }

  @override
  Widget build(BuildContext context) {
    _syncListener();
    return widget.child;
  }

  void _syncListener() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final hasToken = (TokenStorage.peekToken() ?? "").isNotEmpty;
      final controller = context.read<PopupMessagesController>();

      if (!hasToken) {
        if (_started) {
          controller.stop();
          _started = false;
          _shownIds.clear();
          _queue.clear();
        }
        return;
      }

      if (_started) return;
      _started = true;
      controller.start(onPopupMessage: _enqueue);
    });
  }

  void _enqueue(Map<String, dynamic> message) {
    final id = (message["id"] as num?)?.toInt();
    if (id == null || !_shownIds.add(id)) return;
    _queue.add(message);
    unawaited(_drain());
  }

  Future<void> _drain() async {
    if (_showing || !mounted || _queue.isEmpty) return;
    final message = _queue.removeAt(0);
    _showing = true;
    try {
      await _showPopup(message);
    } finally {
      _showing = false;
      if (_queue.isNotEmpty) {
        unawaited(_drain());
      }
    }
  }

  Future<void> _showPopup(Map<String, dynamic> message) {
    final id = (message["id"] as num?)?.toInt();
    final text = message["message"]?.toString() ?? "";
    final linkUrl = message["link_url"]?.toString().trim() ?? "";
    final linkLabel = message["link_label"]?.toString().trim() ?? "";
    final navigatorContext = widget.navigatorKey.currentContext;
    if (navigatorContext == null) return Future.value();

    final isDark = navigatorContext != null && Theme.of(navigatorContext).brightness == Brightness.dark;

    return showGeneralDialog<void>(
      context: navigatorContext!,
      barrierDismissible: false,
      barrierLabel: "Popup Message",
      barrierColor: Colors.black.withAlpha(isDark ? 200 : 150),
      transitionDuration: const Duration(milliseconds: 240),
      pageBuilder: (dialogContext, _, __) {
        final colorScheme = Theme.of(dialogContext).colorScheme;
        return Center(
          child: Material(
            color: Colors.transparent,
            child: Container(
              width: MediaQuery.of(dialogContext)
                  .size
                  .width
                  .clamp(280, 420)
                  .toDouble(),
              margin: const EdgeInsets.symmetric(horizontal: 24),
              padding: const EdgeInsets.fromLTRB(22, 22, 22, 16),
              decoration: BoxDecoration(
                color: colorScheme.surface,
                borderRadius: BorderRadius.circular(AppRadius.card),
                border: Border.all(color: isDark ? AppColors.border : Colors.transparent),
                boxShadow: isDark ? AppShadows.cardShadow : [
                  BoxShadow(
                    color: Colors.black.withAlpha(102),
                    blurRadius: 28,
                    offset: const Offset(0, 16),
                  ),
                ],
              ),
              child: Directionality(
                textDirection: TextDirection.rtl,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Icon(
                      Icons.info_rounded,
                      color: colorScheme.primary,
                      size: 38,
                    ),
                    const SizedBox(height: 14),
                    Text(
                      "رسالة مهمة",
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.onSurface,
                        fontSize: 19,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: colorScheme.onSurface.withAlpha(200),
                        height: 1.45,
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (linkUrl.isNotEmpty && linkLabel.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      TextButton(
                        onPressed: () async {
                          final uri = Uri.tryParse(linkUrl);
                          if (uri == null) return;
                          await launchUrl(
                            uri,
                            mode: LaunchMode.externalApplication,
                          );
                        },
                        style: TextButton.styleFrom(
                          foregroundColor: colorScheme.primary,
                          textStyle: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            decoration: TextDecoration.underline,
                          ),
                        ),
                        child: Text(linkLabel),
                      ),
                    ],
                    const SizedBox(height: 20),
                    Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(AppRadius.button),
                        gradient: isDark ? AppGradients.blueButton : null,
                      ),
                      child: FilledButton(
                        onPressed: () async {
                          try {
                            if (id != null) {
                              await dialogContext
                                  .read<PopupMessagesController>()
                                  .markRead(messageId: id);
                            }
                          } finally {
                            if (dialogContext.mounted) {
                              Navigator.of(dialogContext).pop();
                            }
                          }
                        },
                        style: FilledButton.styleFrom(
                          backgroundColor: colorScheme.primary,
                          foregroundColor: Colors.white,
                          shadowColor: Colors.transparent,
                          minimumSize: const Size.fromHeight(46),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.button),
                          ),
                        ),
                        child: const Text(
                          "OK",
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (_, animation, __, child) {
        final curved = CurvedAnimation(
          parent: animation,
          curve: Curves.easeOutCubic,
          reverseCurve: Curves.easeInCubic,
        );
        return FadeTransition(
          opacity: curved,
          child: ScaleTransition(
            scale: Tween<double>(begin: 0.94, end: 1).animate(curved),
            child: child,
          ),
        );
      },
    );
  }
}
