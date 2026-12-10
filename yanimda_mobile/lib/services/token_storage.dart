import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class TokenStorage {
  static const String _accessTokenKey = 'access_token';
  static const String _refreshTokenKey = 'refresh_token';
  static const String _verifiedUserIdKey = 'offline_verified_user_id_v1';
  static const String _verifiedAtKey = 'offline_verified_at_v1';
  static const Duration _offlineVerificationLifetime = Duration(hours: 24);

  final FlutterSecureStorage _storage = const FlutterSecureStorage();

  Future<void> saveTokens({
    required String accessToken,
    required String refreshToken,
  }) async {
    await _storage.write(key: _accessTokenKey, value: accessToken);
    await _storage.write(key: _refreshTokenKey, value: refreshToken);
  }

  Future<String?> getAccessToken() {
    return _storage.read(key: _accessTokenKey);
  }

  Future<String?> getRefreshToken() {
    return _storage.read(key: _refreshTokenKey);
  }

  /// Only call this after a successful authenticated /auth/me response.
  Future<void> rememberVerifiedUser(String userId) async {
    if (userId.trim().isEmpty) {
      throw ArgumentError.value(userId, 'userId', 'Boş kullanıcı kimliği.');
    }
    await _storage.write(key: _verifiedUserIdKey, value: userId);
    await _storage.write(
      key: _verifiedAtKey,
      value: DateTime.now().toUtc().toIso8601String(),
    );
  }

  /// A previously VERIFIED identity, usable only for short-lived offline read.
  /// This is not a replacement for online authentication.
  Future<String?> getFreshVerifiedUserId() async {
    final accessToken = await getAccessToken();
    final refreshToken = await getRefreshToken();
    if (accessToken == null && refreshToken == null) return null;

    final userId = await _storage.read(key: _verifiedUserIdKey);
    final timeText = await _storage.read(key: _verifiedAtKey);
    if (userId == null || userId.isEmpty || timeText == null) return null;

    final verifiedAt = DateTime.tryParse(timeText)?.toUtc();
    if (verifiedAt == null) return null;
    final age = DateTime.now().toUtc().difference(verifiedAt);
    if (age.isNegative || age > _offlineVerificationLifetime) return null;
    return userId;
  }

  /// Call before storing tokens from a NEW login (not token refresh).
  Future<void> clearVerifiedUser() async {
    await _storage.delete(key: _verifiedUserIdKey);
    await _storage.delete(key: _verifiedAtKey);
  }

  Future<void> clearTokens() async {
    await clearVerifiedUser();
    await _storage.delete(key: _accessTokenKey);
    await _storage.delete(key: _refreshTokenKey);
  }
}
