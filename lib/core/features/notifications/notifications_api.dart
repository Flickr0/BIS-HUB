import "dart:convert";

import "package:dio/dio.dart";

import "../../api/api_client.dart";
import "../../api/endpoints.dart";


class NotificationsApi {
  static const int _pageSize = 50;
  static List<dynamic>? _cache;
  static Future<List<dynamic>>? _inFlight;

  static List<dynamic>? get cache => _cache;

  static void setCache(List<dynamic> data) {
    _cache = data;
  }

  static void clearCache() {
    _cache = null;
  }

  static Future<void> prefetch() async {
    if (_cache != null || _inFlight != null) return;
    try {
      await getNotifications();
    } catch (_) {
      // ignore prefetch errors
    }
  }

  static Future<List<dynamic>> getNotifications() async {
    if (_cache != null) return _cache!;
    if (_inFlight != null) return await _inFlight!;
    // WHY: Support paginated backend responses while keeping legacy behavior.
    final future = _fetchNotificationsAllPages().then((data) {
      _cache = data;
      return data;
    }).whenComplete(() => _inFlight = null);
    _inFlight = future;
    return await future;
  }

  static Future<List<dynamic>> getNotificationsFresh() async {
    _cache = null;
    return await getNotifications();
  }

  static Future<Map<String, dynamic>> markRead({
    required int notificationId,
  }) async {
    final res = await ApiClient.dio.post(
      Endpoints.notifRead,
      queryParameters: {"notification_id": notificationId},
    );
    return Map<String, dynamic>.from(res.data);
  }

  static Stream<Map<String, dynamic>> streamNotifications() async* {
    final res = await ApiClient.dio.get<ResponseBody>(
      Endpoints.notificationsStream,
      options: Options(responseType: ResponseType.stream),
    );
    final body = res.data;
    if (body == null) return;

    var eventName = "";
    final dataLines = <String>[];
    final lines = body.stream
        .cast<List<int>>()
        .transform(utf8.decoder)
        .transform(const LineSplitter());

    await for (final line in lines) {
      if (line.isEmpty) {
        if (eventName == "notification" && dataLines.isNotEmpty) {
          final decoded = jsonDecode(dataLines.join("\n"));
          if (decoded is Map) {
            yield Map<String, dynamic>.from(decoded);
          }
        }
        eventName = "";
        dataLines.clear();
        continue;
      }

      if (line.startsWith("event:")) {
        eventName = line.substring(6).trim();
      } else if (line.startsWith("data:")) {
        dataLines.add(line.substring(5).trimLeft());
      }
    }
  }

  static Future<List<dynamic>> _fetchNotificationsAllPages() async {
    var page = 1;
    final all = <dynamic>[];

    while (true) {
      final res = await ApiClient.dio.get(
        Endpoints.notifications,
        queryParameters: {"page": page, "page_size": _pageSize},
      );
      final data = res.data;

      if (data is List) {
        return data.map((e) => e).toList(growable: false);
      }
      if (data is! Map) {
        return const [];
      }

      final itemsRaw = data["items"];
      if (itemsRaw is! List) {
        return const [];
      }
      final items = itemsRaw.map((e) => e).toList(growable: false);
      all.addAll(items);

      final totalCount = (data["total_count"] as num?)?.toInt() ?? all.length;
      if (items.isEmpty || items.length < _pageSize || all.length >= totalCount) {
        break;
      }
      page++;
    }

    return all;
  }
}
