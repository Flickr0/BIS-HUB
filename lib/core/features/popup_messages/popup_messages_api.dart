import "dart:convert";

import "package:dio/dio.dart";

import "../../api/api_client.dart";
import "../../api/endpoints.dart";

class PopupMessagesApi {
  static Future<List<Map<String, dynamic>>> getUnreadPopupMessages() async {
    final res = await ApiClient.dio.get(Endpoints.popupMessages);
    final data = res.data;
    if (data is! Map || data["items"] is! List) return const [];
    return (data["items"] as List)
        .whereType<Map>()
        .map((e) => Map<String, dynamic>.from(e))
        .toList(growable: false);
  }

  static Stream<Map<String, dynamic>> streamPopupMessages() async* {
    final res = await ApiClient.dio.get<ResponseBody>(
      Endpoints.popupMessagesStream,
      options: Options(
        responseType: ResponseType.stream,
        receiveTimeout: const Duration(minutes: 2),
      ),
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
        if (eventName == "popup" && dataLines.isNotEmpty) {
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

  static Future<void> markRead({required int messageId}) async {
    await ApiClient.dio.post("${Endpoints.popupMessages}/$messageId/read");
  }
}
