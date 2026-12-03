import 'package:dio/dio.dart';

import 'api_client.dart';
import 'token_storage.dart';

class AuthService {
  final TokenStorage _tokenStorage = TokenStorage();

  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiClient.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  Future<void> login({required String email, required String password}) async {
    try {
      final response = await _dio.post(
        '/auth/login',
        data: {'email': email, 'password': password},
      );

      final data = Map<String, dynamic>.from(response.data as Map);

      final accessToken = data['access_token'] as String?;

      final refreshToken = data['refresh_token'] as String?;

      if (accessToken == null || refreshToken == null) {
        throw Exception('Sunucudan token bilgileri alınamadı.');
      }

      await _tokenStorage.saveTokens(
        accessToken: accessToken,
        refreshToken: refreshToken,
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        throw Exception('E-posta veya şifre hatalı.');
      }

      if (e.response?.statusCode == 403) {
        throw Exception('Kullanıcı hesabı aktif değil.');
      }

      throw Exception('Sunucuya bağlanılamadı.');
    }
  }

  Future<void> logout() async {
    await _tokenStorage.clearTokens();
  }
}
