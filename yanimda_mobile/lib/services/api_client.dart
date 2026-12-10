import 'package:dio/dio.dart';

import 'token_storage.dart';

class ApiClient {
  static const String baseUrl = String.fromEnvironment(
    'API_BASE_URL',
    defaultValue: 'http://10.0.2.2:8000',
  );

  final TokenStorage _tokenStorage = TokenStorage();

  late final Dio dio;

  final Dio _refreshDio = Dio(
    BaseOptions(
      baseUrl: baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  ApiClient() {
    dio = Dio(
      BaseOptions(
        baseUrl: baseUrl,
        connectTimeout: const Duration(seconds: 10),
        receiveTimeout: const Duration(seconds: 10),
        headers: {'Content-Type': 'application/json'},
      ),
    );

    dio.interceptors.add(
      InterceptorsWrapper(
        onRequest: (options, handler) async {
          final accessToken = await _tokenStorage.getAccessToken();
          if (accessToken != null) {
            options.headers['Authorization'] = 'Bearer $accessToken';
          }
          handler.next(options);
        },
        onError: (error, handler) async {
          final request = error.requestOptions;
          final isUnauthorized = error.response?.statusCode == 401;
          final alreadyRetried = request.extra['retried'] == true;
          final isAuthEndpoint =
              request.path == '/auth/login' || request.path == '/auth/refresh';

          if (!isUnauthorized || alreadyRetried || isAuthEndpoint) {
            handler.next(error);
            return;
          }

          bool refreshed;
          try {
            refreshed = await _refreshSession();
          } on DioException catch (refreshError) {
            // Keep credentials and surface the NETWORK failure instead of the
            // original 401 when refresh could not reach the server.
            handler.next(refreshError);
            return;
          }

          if (!refreshed) {
            handler.next(error);
            return;
          }

          final newAccessToken = await _tokenStorage.getAccessToken();
          if (newAccessToken == null) {
            handler.next(error);
            return;
          }

          request.headers['Authorization'] = 'Bearer $newAccessToken';
          request.extra['retried'] = true;

          try {
            final response = await dio.fetch(request);
            handler.resolve(response);
          } on DioException catch (retryError) {
            handler.next(retryError);
          }
        },
      ),
    );
  }

  Future<bool> _refreshSession() async {
    final refreshToken = await _tokenStorage.getRefreshToken();
    if (refreshToken == null) {
      await _tokenStorage.clearTokens();
      return false;
    }

    try {
      final response = await _refreshDio.post(
        '/auth/refresh',
        data: {'refresh_token': refreshToken},
      );
      final data = Map<String, dynamic>.from(response.data as Map);
      final accessToken = data['access_token'] as String?;
      final newRefreshToken = data['refresh_token'] as String?;
      if (accessToken == null || newRefreshToken == null) {
        await _tokenStorage.clearTokens();
        return false;
      }

      // Refresh is NOT a new login: retain the previously verified user ID.
      await _tokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: newRefreshToken,
      );
      return true;
    } on DioException catch (error) {
      final status = error.response?.statusCode;
      if (status == 400 || status == 401 || status == 403) {
        await _tokenStorage.clearTokens();
        return false;
      }
      // Timeout, airplane mode and server errors must not erase credentials.
      rethrow;
    }
  }
}
