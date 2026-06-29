import "package:shared_preferences/shared_preferences.dart";

class TokenStorage {
  static const _kTokenKey = "access_token";
  static const _universityIdKey = "university_id";
  static const _scheduleGroupKeyPrefix = "schedule_group";
  static const _scheduleGroupsKeyPrefix = "schedule_groups";
  static const _studyYearKey = "study_year";
  static const _studyGroupKey = "study_group";

  static SharedPreferences? _prefs;
  static Future<SharedPreferences>? _prefsInFlight;

  static String? _cachedToken;
  static bool _tokenLoaded = false;

  static String? _cachedUniversityId;
  static bool _universityIdLoaded = false;
  static final Map<String, String?> _cachedScheduleGroupByScope = {};
  static final Set<String> _loadedScheduleGroupScopes = <String>{};
  static final Map<String, List<String>?> _cachedScheduleGroupsByScope = {};
  static final Set<String> _loadedScheduleGroupsScopes = <String>{};

  static int? _cachedStudyYear;
  static bool _studyYearLoaded = false;
  static String? _cachedStudyGroup;
  static bool _studyGroupLoaded = false;

  static String _normalizeScope(String scope) {
    final trimmed = scope.trim();
    return trimmed.isEmpty ? "guest" : trimmed;
  }

  static String _scheduleGroupKey(String scope) {
    return "$_scheduleGroupKeyPrefix:${_normalizeScope(scope)}";
  }

  static String _scheduleGroupsKey(String scope) {
    return "$_scheduleGroupsKeyPrefix:${_normalizeScope(scope)}";
  }

  static Future<SharedPreferences> _getPrefs() {
    final existing = _prefs;
    if (existing != null) return Future.value(existing);

    final inFlight = _prefsInFlight;
    if (inFlight != null) return inFlight;

    final future = SharedPreferences.getInstance()
        .then((prefs) {
          _prefs = prefs;
          return prefs;
        })
        .whenComplete(() => _prefsInFlight = null);
    _prefsInFlight = future;
    return future;
  }

  static String? peekToken() {
    if (!_tokenLoaded) return null;
    return _cachedToken;
  }

  static Future<void> saveToken(String token) async {
    final prefs = await _getPrefs();
    await prefs.setString(_kTokenKey, token);
    _cachedToken = token;
    _tokenLoaded = true;
  }

  static Future<String?> getToken() async {
    if (_tokenLoaded) return _cachedToken;
    final prefs = await _getPrefs();
    _cachedToken = prefs.getString(_kTokenKey);
    _tokenLoaded = true;
    return _cachedToken;
  }

  static Future<void> saveUniversityId(String id) async {
    final prefs = await _getPrefs();
    await prefs.setString(_universityIdKey, id);
    _cachedUniversityId = id;
    _universityIdLoaded = true;
  }

  static Future<String?> getUniversityId() async {
    if (_universityIdLoaded) return _cachedUniversityId;
    final prefs = await _getPrefs();
    _cachedUniversityId = prefs.getString(_universityIdKey);
    _universityIdLoaded = true;
    return _cachedUniversityId;
  }

  static Future<void> saveScheduleGroup({
    required String scope,
    required String group,
  }) async {
    final normalizedScope = _normalizeScope(scope);
    final normalizedGroup = group.trim().toUpperCase();
    final prefs = await _getPrefs();
    await prefs.setString(_scheduleGroupKey(normalizedScope), normalizedGroup);
    _cachedScheduleGroupByScope[normalizedScope] = normalizedGroup;
    _loadedScheduleGroupScopes.add(normalizedScope);
  }

  static Future<String?> getScheduleGroup({required String scope}) async {
    final normalizedScope = _normalizeScope(scope);
    if (_loadedScheduleGroupScopes.contains(normalizedScope)) {
      return _cachedScheduleGroupByScope[normalizedScope];
    }
    final prefs = await _getPrefs();
    final stored = prefs.getString(_scheduleGroupKey(normalizedScope));
    _cachedScheduleGroupByScope[normalizedScope] = stored;
    _loadedScheduleGroupScopes.add(normalizedScope);
    return stored;
  }

  static Future<void> saveScheduleGroups({
    required String scope,
    required List<String> groups,
  }) async {
    final normalizedScope = _normalizeScope(scope);
    final normalizedGroups = groups
        .map((g) => g.trim().toUpperCase())
        .where((g) => g.isNotEmpty)
        .toSet()
        .toList();
    final prefs = await _getPrefs();
    await prefs.setStringList(
      _scheduleGroupsKey(normalizedScope),
      normalizedGroups,
    );
    _cachedScheduleGroupsByScope[normalizedScope] = List<String>.from(
      normalizedGroups,
    );
    _loadedScheduleGroupsScopes.add(normalizedScope);
  }

  static Future<List<String>?> getScheduleGroups({required String scope}) async {
    final normalizedScope = _normalizeScope(scope);
    if (_loadedScheduleGroupsScopes.contains(normalizedScope)) {
      final cached = _cachedScheduleGroupsByScope[normalizedScope];
      return cached == null ? null : List<String>.from(cached);
    }
    final prefs = await _getPrefs();
    final stored = prefs.getStringList(_scheduleGroupsKey(normalizedScope));
    _cachedScheduleGroupsByScope[normalizedScope] =
        stored == null ? null : List<String>.from(stored);
    _loadedScheduleGroupsScopes.add(normalizedScope);
    return stored == null ? null : List<String>.from(stored);
  }

  static Future<void> saveStudyYear(int year) async {
    final prefs = await _getPrefs();
    await prefs.setInt(_studyYearKey, year);
    _cachedStudyYear = year;
    _studyYearLoaded = true;
  }

  static Future<int?> getStudyYear() async {
    if (_studyYearLoaded) return _cachedStudyYear;
    final prefs = await _getPrefs();
    _cachedStudyYear = prefs.getInt(_studyYearKey);
    _studyYearLoaded = true;
    return _cachedStudyYear;
  }

  static Future<void> saveStudyGroup(String group) async {
    final normalized = group.trim().toUpperCase();
    final prefs = await _getPrefs();
    await prefs.setString(_studyGroupKey, normalized);
    _cachedStudyGroup = normalized;
    _studyGroupLoaded = true;
  }

  static Future<String?> getStudyGroup() async {
    if (_studyGroupLoaded) return _cachedStudyGroup;
    final prefs = await _getPrefs();
    _cachedStudyGroup = prefs.getString(_studyGroupKey);
    _studyGroupLoaded = true;
    return _cachedStudyGroup;
  }

  static Future<void> clear() async {
    final prefs = await _getPrefs();
    await prefs.remove(_kTokenKey);
    _cachedToken = null;
    _tokenLoaded = true;
  }
}
