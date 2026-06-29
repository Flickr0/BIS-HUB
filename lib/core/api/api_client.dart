import "package:dio/dio.dart";
import "package:flutter/foundation.dart";
import "../storage/token_storage.dart";
import "endpoints.dart";

class ApiClient {
  static const _webTimeout = Duration(seconds: 30);
  static const _defaultTimeout = Duration(seconds: 10);

  static final Dio dio = Dio(
    BaseOptions(
      baseUrl: Endpoints.baseUrl,
      connectTimeout: kIsWeb ? _webTimeout : _defaultTimeout,
      receiveTimeout: kIsWeb ? _webTimeout : _defaultTimeout,
      headers: {"Content-Type": "application/json"},
    ),
  )..interceptors.addAll(
    [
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
      if (kIsWeb) _WebRetryInterceptor(),
    ],
  );
}

class _WebRetryInterceptor extends Interceptor {
  static const _maxRetries = 2;

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final request = err.requestOptions;
    final retryCount = (request.extra["webRetryCount"] as int?) ?? 0;
    if (!_shouldRetry(err) || retryCount >= _maxRetries) {
      handler.next(err);
      return;
    }

    request.extra["webRetryCount"] = retryCount + 1;
    await Future<void>.delayed(Duration(milliseconds: 350 * (retryCount + 1)));

    try {
      final response = await ApiClient.dio.fetch<dynamic>(request);
      handler.resolve(response);
    } on DioException catch (e) {
      handler.next(e);
    }
  }

  bool _shouldRetry(DioException err) {
    final statusCode = err.response?.statusCode;
    final method = err.requestOptions.method.toUpperCase();
    if (method != "GET" && method != "HEAD") return false;

    return err.type == DioExceptionType.connectionTimeout ||
        err.type == DioExceptionType.receiveTimeout ||
        err.type == DioExceptionType.connectionError ||
        statusCode == 502 ||
        statusCode == 503 ||
        statusCode == 504;
  }
}
