import "dart:async";

import "package:flutter/foundation.dart";

import "../popup_messages_api.dart";

class PopupMessagesController extends ChangeNotifier {
  void Function(Map<String, dynamic>)? _onPopupMessage;
  final Set<int> _deliveredIds = <int>{};

  // behavior: fetch once on startup/login as requested by the user.
  // Real-time polling and SSE streaming have been removed to save battery and server resources.
  bool get isListening => _onPopupMessage != null;

  void start({required void Function(Map<String, dynamic>) onPopupMessage}) {
    _onPopupMessage = onPopupMessage;
    // Perform a single check for unread messages.
    unawaited(_loadUnreadPopupMessages());
  }

  void stop() {
    _onPopupMessage = null;
    _deliveredIds.clear();
  }

  Future<void> markRead({required int messageId}) async {
    await PopupMessagesApi.markRead(messageId: messageId);
  }

  @override
  void dispose() {
    stop();
    super.dispose();
  }

  Future<void> _loadUnreadPopupMessages() async {
    try {
      final messages = await PopupMessagesApi.getUnreadPopupMessages();
      for (final message in messages) {
        _handlePopupMessage(message);
      }
    } catch (_) {
      // Best-effort fetch on startup.
    }
  }

  void _handlePopupMessage(Map<String, dynamic> message) {
    if (message["type"] != "popup") return;
    if ((message["status"]?.toString() ?? "unread") == "read") return;

    final id = (message["id"] as num?)?.toInt();
    if (id == null || !_deliveredIds.add(id)) return;

    _onPopupMessage?.call(Map<String, dynamic>.from(message));
  }
}
