import "dart:async";
import "dart:convert";

import "package:flutter/foundation.dart";
import "package:hive/hive.dart";

import "../../../storage/token_storage.dart";
import "../profile_api.dart";

class ProfileController extends ChangeNotifier {
  ProfileController();

  static const String _boxName = "profile_cache_box";
  static const Duration _minSyncInterval = Duration(seconds: 20);

  bool _initialized = false;
  bool _loading = false;
  bool _refreshing = false;
  String? _error;
  Map<String, dynamic>? _me;
  String? _activeToken;
  DateTime? _lastSyncAt;
  Future<void>? _inFlight;

  bool get loading => _loading;
  bool get refreshing => _refreshing;
  String? get error => _error;
  Map<String, dynamic>? get me =>
      _me == null ? null : Map<String, dynamic>.from(_me!);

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

  bool _setMe(Map<String, dynamic>? value) {
    if (_me == null && value == null) return false;
    if (_me != null && value != null && _normalize(_me!) == _normalize(value)) {
      return false;
    }
    _me = value == null ? null : Map<String, dynamic>.from(value);
    return true;
  }

  Future<void> preload() async {
    if (_initialized) return;
    _initialized = true;
    final token = await TokenStorage.getToken();
    if (token == null || token.isEmpty) return;
    _activeToken = token;
    await _hydrateFromCache(token: token);
  }

  Future<void> ensureLoaded({
    required String token,
    required ProfileApi api,
    bool force = false,
  }) async {
    if (!_initialized) _initialized = true;

    if (_activeToken != token) {
      var changed = false;
      _activeToken = token;
      _lastSyncAt = null;
      changed |= _setError(null);
      final previous = _me == null ? null : _normalize(_me!);
      await _hydrateFromCache(token: token);
      final current = _me == null ? null : _normalize(_me!);
      if (previous != current) {
        changed = true;
      }
      _notifyIfChanged(changed);
    }

    if (force) {
      await refresh(token: token, api: api);
      return;
    }

    if (_me == null) {
      _notifyIfChanged(_setLoading(true));
    }

    unawaited(_syncInBackground(token: token, api: api));
  }

  Future<void> refresh({required String token, required ProfileApi api}) {
    return _sync(token: token, api: api, force: true);
  }

  Future<void> clearAll() async {
    var changed = false;
    _initialized = false;
    changed |= _setLoading(false);
    changed |= _setRefreshing(false);
    changed |= _setError(null);
    changed |= _setMe(null);
    _activeToken = null;
    _lastSyncAt = null;
    _notifyIfChanged(changed);
    final box = await _openBox();
    await box.clear();
  }

  Future<void> _syncInBackground({
    required String token,
    required ProfileApi api,
  }) async {
    final lastSyncAt = _lastSyncAt;
    if (lastSyncAt != null &&
        DateTime.now().difference(lastSyncAt) < _minSyncInterval) {
      // WHY: Skip rebuilds while data is still fresh inside cooldown window.
      _notifyIfChanged(_setLoading(false));
      return;
    }
    await _sync(token: token, api: api);
  }

  Future<void> _sync({
    required String token,
    required ProfileApi api,
    bool force = false,
  }) {
    if (!force && _inFlight != null) return _inFlight!;

    var startChanged = false;
    if (_me == null) {
      startChanged |= _setLoading(true);
    } else {
      startChanged |= _setRefreshing(true);
    }
    startChanged |= _setError(null);
    _notifyIfChanged(startChanged);

    final future = () async {
      var shouldNotify = false;
      try {
        final data = await api.getMe(token: token);
        _lastSyncAt = DateTime.now();
        final next = Map<String, dynamic>.from(data);
        if (_setMe(next) || force) {
          shouldNotify = true;
          await _saveCache(token: token, data: next);
        }
      } catch (_) {
        if (_me == null) {
          shouldNotify |= _setError("ÙØ´Ù„ ÙÙŠ ØªØ­Ù…ÙŠÙ„ Ø§Ù„Ù…Ù„Ù Ø§Ù„Ø´Ø®ØµÙŠ");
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

  Future<Box<dynamic>> _openBox() async {
    if (Hive.isBoxOpen(_boxName)) return Hive.box<dynamic>(_boxName);
    return Hive.openBox<dynamic>(_boxName);
  }

  String _cacheKey(String token) => "profile:${token.hashCode}";

  Future<void> _hydrateFromCache({required String token}) async {
    try {
      final box = await _openBox();
      final raw = box.get(_cacheKey(token));
      if (raw is Map) {
        final dataRaw = raw["data"];
        if (dataRaw is Map) {
          _setMe(Map<String, dynamic>.from(dataRaw));
        } else {
          _setMe(null);
        }
      } else {
        _setMe(null);
      }
    } catch (_) {
      _setMe(null);
    }
  }

  Future<void> _saveCache({
    required String token,
    required Map<String, dynamic> data,
  }) async {
    final box = await _openBox();
    await box.put(_cacheKey(token), {
      "updated_at": DateTime.now().millisecondsSinceEpoch,
      "data": data,
    });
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
