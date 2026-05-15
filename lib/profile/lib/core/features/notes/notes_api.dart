import "../../api/api_client.dart";
import "../../api/endpoints.dart";


class NotesApi {
  static const int _pageSize = 50;

  static Future<List<dynamic>> getNotes() async {
    // WHY: Backend now paginates notes; keep old UI behavior by stitching pages.
    var page = 1;
    final all = <dynamic>[];

    while (true) {
      final res = await ApiClient.dio.get(
        Endpoints.notesList,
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

  static Future<Map<String, dynamic>> orderNote({
    required int noteId,
    required String name,
    required String mobile,
    required String seatNumber,
    String? universityId,
  }) async {
    final res = await ApiClient.dio.post(
      Endpoints.notesOrder,
      data: {
        "note_id": noteId,
        "full_name": name,
        "phone": mobile,
        "seat_number": seatNumber,
        "university_id": universityId, // optional
      },
    );
    return Map<String, dynamic>.from(res.data);
  }
}
