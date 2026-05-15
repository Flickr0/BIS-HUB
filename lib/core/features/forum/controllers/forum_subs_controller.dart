import "dart:async";
import "dart:collection";

import "package:flutter/foundation.dart";

import "../forum_api.dart";
import "../repositories/forum_subs_repository_impl.dart";

class ForumSubsController extends ChangeNotifier {
  ForumSubsController({ForumSubsRepositoryImpl? repository})
    : _repository = repository ?? ForumSubsRepositoryImpl();

  static const Duration cacheTtl = Duration(hours: 6);

  final ForumSubsRepositoryImpl _repository;

  bool _initialized = false;
  bool _loading = true;
  bool _refreshing = false;
  String? _error;
  List<Map<String, dynamic>> _subs = const [];
  List<Map<String, dynamic>> _subsView = const [];
  DateTime? _cacheUpdatedAt;
  Future<void>? _inFlight;

  bool get loading => _loading;
  bool get refreshing => _refreshing;
  String? get error => _error;
  List<Map<String, dynamic>> get subs => _subsView;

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

  bool _setSubs(List<Map<String, dynamic>> next) {
    if (!_isDifferent(_subs, next)) return false;
    _subs = next;
    _subsView = UnmodifiableListView(_subs);
    ForumApi.setSubsCache(_subs);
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
      unawaited(_syncIfNeeded(force: force));
      return;
    }
    if (force) {
      await refresh();
      return;
    }
    unawaited(_syncIfNeeded());
  }

  Future<void> refresh() {
    return _sync(force: true);
  }

  void updateSub(int id, void Function(Map<String, dynamic>) update) {
    final next = _subs
        .map((item) => Map<String, dynamic>.from(item))
        .toList(growable: false);
    var changed = false;
    for (var i = 0; i < next.length; i++) {
      final item = next[i];
      final itemId = (item["id"] as num?)?.toInt();
      if (itemId != id) continue;
      final before = Map<String, dynamic>.from(item);
      update(item);
      changed = !mapEquals(before, item);
      break;
    }
    if (!changed) return;
    _subs = next;
    _subsView = UnmodifiableListView(_subs);
    ForumApi.setSubsCache(_subs);
    notifyListeners();
    unawaited(_repository.saveSubs(_subs));
  }

  void applyMembershipResult(Map<String, dynamic> result) {
    final id = (result["sub_id"] as num?)?.toInt();
    if (id == null) return;
    updateSub(id, (item) {
      if (result.containsKey("is_member")) {
        item["is_member"] = result["is_member"] == true;
      }
      if (result["members_count"] is num) {
        item["members_count"] = (result["members_count"] as num).toInt();
      }
    });
  }

  Future<void> _hydrateFromCache() async {
    try {
      final cached = await _repository.getCachedSubs();
      if (cached != null) {
        var changed = false;
        final cachedSubs = cached.items.map((e) => e.toJson()).toList(growable: false);
        changed |= _setSubs(cachedSubs);
        _cacheUpdatedAt = cached.updatedAt;
        changed |= _setLoading(false);
        changed |= _setError(null);
        _notifyIfChanged(changed);
        return;
      }
    } catch (_) {}
    var changed = false;
    changed |= _setLoading(true);
    changed |= _setError(null);
    _notifyIfChanged(changed);
  }

  Future<void> _syncIfNeeded({bool force = false}) async {
    if (!force && _isCacheFresh()) return;
    await _sync(force: force);
  }

  Future<void> _sync({bool force = false}) {
    final current = _inFlight;
    if (current != null) return current;

    var startChanged = false;
    if (_subs.isEmpty) {
      startChanged |= _setLoading(true);
    } else {
      startChanged |= _setRefreshing(true);
    }
    _notifyIfChanged(startChanged);

    final future = () async {
      var shouldNotify = false;
      try {
        final result = await _repository.syncSubs();
        final next = result.items
            .map((e) => e.toJson())
            .toList(growable: false);
        _cacheUpdatedAt = DateTime.now();
        shouldNotify |= _setError(null);
        if (_setSubs(next) || force) {
          shouldNotify = true;
        }
      } catch (_) {
        if (_subs.isEmpty) {
          shouldNotify |= _setError("Failed to load groups");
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

  bool _isCacheFresh() {
    final updatedAt = _cacheUpdatedAt;
    if (updatedAt == null) return false;
    return DateTime.now().difference(updatedAt) < cacheTtl;
  }

  bool _isDifferent(
    List<Map<String, dynamic>> a,
    List<Map<String, dynamic>> b,
  ) {
    if (a.length != b.length) return true;
    for (var i = 0; i < a.length; i++) {
      if (mapEquals(a[i], b[i]) == false) return true;
    }
    return false;
  }
}
