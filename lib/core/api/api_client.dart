import "package:dio/dio.dart";
import "../storage/token_storage.dart";
import "endpoints.dart";

class ApiClient {
  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: Endpoints.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {"Content-Type": "application/json"},
    ),
  )..interceptors.add(
    InterceptorsWrapper(
      onRequest: (options, handler) async {
        final cachedToken = TokenStorage.peekToken();
        if (cachedToken != null && cachedToken.isNotEmpty) {
          options.headers["Authorization"] = "Bearer $cachedToken";
          handler.next(options);
          return;
        }

        final token = await TokenStorage.getToken();
        if (token != null && token.isNotEmpty) {
          options.headers["Authorization"] = "Bearer $token";
        }
        handler.next(options);
      },
    ),
  );
}
