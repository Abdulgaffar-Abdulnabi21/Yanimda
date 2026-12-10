import 'package:dio/dio.dart';

import 'api_client.dart';

class RegistrationException implements Exception {
  const RegistrationException(this.message);
  final String message;

  @override
  String toString() => message;
}

class RegistrationService {
  final Dio _dio = Dio(
    BaseOptions(
      baseUrl: ApiClient.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ),
  );

  Future<void> register({
    required String fullName,
    required String email,
    required String password,
  }) async {
    try {
      await _dio.post(
        '/users/register',
        data: {'full_name': fullName, 'email': email, 'password': password},
      );
    } on DioException catch (error) {
      switch (error.response?.statusCode) {
        case 409:
          throw const RegistrationException(
            'Bu e-posta adresi zaten kayıtlı. Giriş Yap bölümünü kullanın.',
          );
        case 503:
          throw const RegistrationException('E-posta gönderim servisi henüz hazır değil. Yöneticiyle iletişime geçin.');
        case 422:
          throw const RegistrationException(
            'Kayıt bilgileri geçersiz. E-posta, ad-soyad ve şifreyi kontrol edin.',
          );
        default:
          throw const RegistrationException(
            'Kayıt sunucusuna ulaşılamadı veya bir sunucu hatası oluştu.',
          );
      }
    }

  }
}
