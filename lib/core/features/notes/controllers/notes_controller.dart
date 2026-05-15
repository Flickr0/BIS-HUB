import "dart:async";
import "dart:convert";

import "package:flutter/foundation.dart";
import "package:hive/hive.dart";

import "../notes_api.dart";

class NotesController extends ChangeNotifier {
  NotesController();

  static const String _boxName = "notes_cache_box";
  static const String _entryKey = "notes:list";
  static const Duration _minSyncInterval = Duration(seconds: 20);

  bool _initialized = false;
  bool _loading = false;
  bool _refreshing = false;
  String? _error;
  List<Map<String, dynamic>> _items = const [];
  DateTime? _lastSyncAt;
  Future<void>? _inFlight;

  bool get loading => _loading;
  bool get refreshing => _refreshing;
  String? get error => _error;
  List<Map<String, dynamic>> get items => List.unmodifiable(_items);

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

  Future<void> clearAll() async {
    var changed = false;
    _initialized = false;
    changed |= _setLoading(false);
    changed |= _setRefreshing(false);
    changed |= _setError(null);
    if (_items.isNotEmpty) {
      _items = const [];
      changed = true;
    }
    _lastSyncAt = null;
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
      // WHY: Skip rebuilds in cooldown windows when nothing changed.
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
        final data = await NotesApi.getNotes();
        final next = data
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList(growable: false);
        _lastSyncAt = DateTime.now();

        if (_isDifferent(_items, next) || force) {
          _items = next;
          shouldNotify = true;
          await _saveCache();
        }
      } catch (_) {
        if (_items.isEmpty) {
          shouldNotify |= _setError("ÙØ´Ù„ ØªØ­Ù…ÙŠÙ„ Ø§Ù„Ù…Ø°ÙƒØ±Ø§Øª");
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
