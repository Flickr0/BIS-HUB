import "dart:async";
import "dart:convert";
import "package:flutter/foundation.dart";
import "package:flutter/services.dart";
import "package:shared_preferences/shared_preferences.dart";

class BlockedAppInfo {
  const BlockedAppInfo({
    required this.packageName,
    required this.label,
    this.iconBytes,
  });

  final String packageName;
  final String label;
  final Uint8List? iconBytes;
}

class FocusBlockerCache {
  static const _keyBlockedApps = "focus_blocked_apps";

  static Future<Set<String>> loadBlockedApps() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getStringList(_keyBlockedApps)?.toSet() ?? <String>{};
  }

  static Future<void> saveBlockedApps(Set<String> packages) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(_keyBlockedApps, packages.toList()..sort());
  }
}

class FocusBlockerService {
  FocusBlockerService._();

  static final FocusBlockerService instance = FocusBlockerService._();

  static const MethodChannel _methodChannel =
      MethodChannel("focus_blocker/method");
  static const EventChannel _eventChannel =
      EventChannel("focus_blocker/events");

  Stream<String>? _blockedStream;
  bool get _isAndroid =>
      !kIsWeb && defaultTargetPlatform == TargetPlatform.android;

  Stream<String> get blockedAppStream {
    if (!_isAndroid) return const Stream<String>.empty();
    _blockedStream ??=
        _eventChannel.receiveBroadcastStream().map((event) {
      if (event is Map) {
        final pkg = event["package"]?.toString();
        if (pkg != null) return pkg;
      }
      if (event is String) return event;
      return "";
    }).where((pkg) => pkg.isNotEmpty);
    return _blockedStream!;
  }

  Future<List<BlockedAppInfo>> fetchInstalledApps() async {
    if (!_isAndroid) return const [];
    final raw = await _methodChannel.invokeMethod<List<dynamic>>(
      "getInstalledApps",
    );
    if (raw == null) return const [];
    return raw.map((item) {
      final map = item as Map;
      final label = map["label"]?.toString() ?? "";
      final packageName = map["package"]?.toString() ?? "";
      final iconBase64 = map["icon"]?.toString();
      final iconBytes = iconBase64 == null
          ? null
          : base64Decode(iconBase64);
      return BlockedAppInfo(
        packageName: packageName,
        label: label,
        iconBytes: iconBytes,
      );
    }).where((app) => app.packageName.isNotEmpty).toList();
  }

  Future<void> setBlockedApps(Set<String> packages) async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod("setBlockedApps", packages.toList());
  }

  Future<void> setSessionActive(bool active) async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod(
      "setSessionActive",
      active,
    );
  }

  Future<bool> isAccessibilityEnabled() async {
    if (!_isAndroid) return false;
    final enabled =
        await _methodChannel.invokeMethod<bool>("isAccessibilityEnabled");
    return enabled ?? false;
  }

  Future<bool> isAccessibilityConnected() async {
    if (!_isAndroid) return false;
    final connected =
        await _methodChannel.invokeMethod<bool>("isAccessibilityConnected");
    return connected ?? false;
  }

  Future<void> openAccessibilitySettings() async {
    if (!_isAndroid) return;
    await _methodChannel.invokeMethod("openAccessibilitySettings");
  }

  Future<String?> consumeLastBlockedApp() async {
    if (!_isAndroid) return null;
    return _methodChannel.invokeMethod<String>("consumeLastBlockedApp");
  }
}
