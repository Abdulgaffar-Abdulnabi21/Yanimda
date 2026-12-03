import 'package:dio/dio.dart';

import 'api_client.dart';
import 'auth_service.dart';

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

  Future<void> registerAndLogin({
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

    // Kaydı oluştuktan sonra mevcut JWT/token saklama akışını kullan.
    try {
      await AuthService().login(email: email, password: password);
    } catch (_) {
      throw const RegistrationException(
        'Hesabınız oluşturuldu ancak otomatik giriş yapılamadı. '
        'Giriş Yap ekranından e-posta ve şifrenizle giriş yapın.',
      );
    }
  }
}
