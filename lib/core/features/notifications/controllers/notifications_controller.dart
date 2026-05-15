import "dart:async";
import "dart:convert";

import "package:flutter/foundation.dart";
import "package:hive/hive.dart";

import "../notifications_api.dart";

class NotificationsController extends ChangeNotifier {
  NotificationsController();

  static const String _boxName = "notifications_cache_box";
  static const String _entryKey = "notifications:entry";
  static const Duration _minSyncInterval = Duration(seconds: 20);

  bool _initialized = false;
  bool _loading = false;
  bool _refreshing = false;
  String? _error;
  List<Map<String, dynamic>> _items = const [];
  Future<void>? _inFlight;
  DateTime? _lastSyncAt;
  StreamSubscription<Map<String, dynamic>>? _realtimeSubscription;
  Timer? _realtimeRetryTimer;
  void Function(Map<String, dynamic>)? _onRealtimeNotification;
  final Set<int> _realtimeDeliveredIds = <int>{};

  bool get loading => _loading;
  bool get refreshing => _refreshing;
  String? get error => _error;
  List<Map<String, dynamic>> get items => List.unmodifiable(_items);

  int get unreadCount => _items.where((e) => e["is_read"] != true).length;

  @override
  void dispose() {
    stopRealtime();
    super.dispose();
  }

  void _notifyIfChanged(bool changed) {
    if (changed) notifyListeners();
  }

  bool _setLoading(bool value) {
    if (_loading == value) return false;
    _loading = value;
    return true;
  }

  bool _setRefreshing(bool value) {
    if (_refreshing == value) return false;
    _refreshing = value;
    return true;
  }

  bool _setError(String? value) {
    if (_error == value) return false;
    _error = value;
    return true;
  }

  Future<void> preload() async {
    if (_initialized) return;
    _initialized = true;
    await _hydrateFromCache();
  }

  Future<void> ensureLoaded({bool force = false}) async {
    if (!_initialized) {
      _initialized = true;
      await _hydrateFromCache();
    }
    if (force) {
      await refresh();
      return;
    }
    if (_items.isEmpty) {
      _notifyIfChanged(_setLoading(true));
    }
    unawaited(_syncInBackground());
  }

  Future<void> refresh() => _sync(force: true);

  Future<void> markRead({required int notificationId}) async {
    await NotificationsApi.markRead(notificationId: notificationId);
    final next = _items
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
    var listChanged = false;
    for (var i = 0; i < next.length; i++) {
      final id = (next[i]["id"] as num?)?.toInt();
      if (id == notificationId) {
        if (next[i]["is_read"] != true) {
          next[i]["is_read"] = true;
          listChanged = true;
        }
        break;
      }
    }
    if (listChanged) {
      _items = next;
      NotificationsApi.setCache(_items);
      notifyListeners();
      unawaited(_saveCache());
    }
    unawaited(_syncInBackground());
  }

  void startRealtime({
    required void Function(Map<String, dynamic>) onNotification,
  }) {
    _onRealtimeNotification = onNotification;
    if (_realtimeSubscription != null) return;
    _realtimeRetryTimer?.cancel();
    _realtimeRetryTimer = null;

    _realtimeSubscription = NotificationsApi.streamNotifications().listen(
      _handleRealtimeNotification,
      onError: (_) => _scheduleRealtimeReconnect(),
      onDone: _scheduleRealtimeReconnect,
      cancelOnError: true,
    );
  }

  void stopRealtime() {
    _realtimeRetryTimer?.cancel();
    _realtimeRetryTimer = null;
    unawaited(_realtimeSubscription?.cancel());
    _realtimeSubscription = null;
    _onRealtimeNotification = null;
    _realtimeDeliveredIds.clear();
  }

  Future<void> clearAll() async {
    stopRealtime();
    var changed = false;
    if (_items.isNotEmpty) {
      _items = const [];
      changed = true;
    }
    changed |= _setError(null);
    changed |= _setLoading(false);
    changed |= _setRefreshing(false);
    _initialized = false;
    _lastSyncAt = null;
    NotificationsApi.clearCache();
    _notifyIfChanged(changed);
    final box = await _openBox();
    await box.delete(_entryKey);
  }

  Future<Box<dynamic>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box<dynamic>(_boxName);
    return Hive.openBox<dynamic>(_boxName);
  }

  Future<void> _hydrateFromCache() async {
    try {
      final box = await _openBox();
      final raw = box.get(_entryKey);
      if (raw is Map) {
        final list = (raw["items"] as List? ?? const [])
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: false);
        _items = list;
        NotificationsApi.setCache(_items);
      }
    } catch (_) {}
  }

  Future<void> _saveCache() async {
    final box = await _openBox();
    await box.put(_entryKey, {
      "updated_at": DateTime.now().millisecondsSinceEpoch,
      "items": _items,
    });
  }

  Future<void> _syncInBackground() async {
    final lastSyncAt = _lastSyncAt;
    if (lastSyncAt != null &&
        DateTime.now().difference(lastSyncAt) < _minSyncInterval) {
      // WHY: Do not rebuild listeners in cooldown windows without state change.
      _notifyIfChanged(_setLoading(false));
      return;
    }
    await _sync();
  }

  Future<void> _sync({bool force = false}) {
    if (!force && _inFlight != null) return _inFlight!;

    var startChanged = false;
    if (_items.isEmpty) {
      startChanged |= _setLoading(true);
    } else {
      startChanged |= _setRefreshing(true);
    }
    startChanged |= _setError(null);
    _notifyIfChanged(startChanged);

    final future = () async {
      var shouldNotify = false;
      try {
        final data = await NotificationsApi.getNotificationsFresh();
        final next = data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: false);
        _lastSyncAt = DateTime.now();

        if (_isDifferent(_items, next) || force) {
          _items = next;
          NotificationsApi.setCache(_items);
          shouldNotify = true;
          await _saveCache();
        }
      } catch (_) {
        if (_items.isEmpty) {
          shouldNotify |= _setError("ÙØ´Ù„ ØªØ­Ù…ÙŠÙ„ Ø§Ù„Ø¥Ø´Ø¹Ø§Ø±Ø§Øª");
        }
      } finally {
        var endChanged = false;
        endChanged |= _setLoading(false);
        endChanged |= _setRefreshing(false);
        _inFlight = null;
        _notifyIfChanged(shouldNotify || endChanged);
      }
    }();

    _inFlight = future;
    return future;
  }

  void _handleRealtimeNotification(Map<String, dynamic> notification) {
    final id = (notification["id"] as num?)?.toInt();
    if (id == null || !_realtimeDeliveredIds.add(id)) return;

    final nextItem = Map<String, dynamic>.from(notification);
    final next = _items
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: true);
    final existingIndex = next.indexWhere(
      (e) => (e["id"] as num?)?.toInt() == id,
    );
    if (existingIndex >= 0) {
      next[existingIndex] = nextItem;
    } else {
      next.insert(0, nextItem);
    }
    _items = List.unmodifiable(next);
    _lastSyncAt = DateTime.now();
    NotificationsApi.setCache(_items);
    notifyListeners();
    unawaited(_saveCache());

    if (nextItem["is_read"] != true) {
      _onRealtimeNotification?.call(nextItem);
    }
  }

  void _scheduleRealtimeReconnect() {
    unawaited(_realtimeSubscription?.cancel());
    _realtimeSubscription = null;
    if (_onRealtimeNotification == null || _realtimeRetryTimer != null) return;
    _realtimeRetryTimer = Timer(const Duration(seconds: 5), () {
      final callback = _onRealtimeNotification;
      _realtimeRetryTimer = null;
      if (callback != null) {
        startRealtime(onNotification: callback);
      }
    });
    unawaited(_syncInBackground());
  }

  bool _isDifferent(
    List<Map<String, dynamic>> a,
    List<Map<String, dynamic>> b,
  ) {
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (_normalize(a[i]) != _normalize(b[i])) return true;
    }
    return false;
  }

  String _normalize(Map<String, dynamic> map) {
    dynamic norm(dynamic value) {
      if (value is Map) {
        final entries = value.entries.toList()
          ..sort((x, y) => x.key.toString().compareTo(y.key.toString()));
        return Map<String, dynamic>.fromEntries(
          entries.map((e) => MapEntry(e.key.toString(), norm(e.value))),
        );
      }
      if (value is List) {
        return value.map(norm).toList();
      }
      return value;
    }

    return jsonEncode(norm(map));
  }
}
