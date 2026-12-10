import 'package:dio/dio.dart';

import 'api_client.dart';
import 'medication_local_cache.dart';
import 'offline_list_cache.dart';
import 'token_storage.dart';
import 'notification_service.dart';

class SessionService {
  final ApiClient _apiClient = ApiClient();
  final TokenStorage _tokenStorage = TokenStorage();

  Future<bool> hasValidSession() async {
    final accessToken = await _tokenStorage.getAccessToken();
    final refreshToken = await _tokenStorage.getRefreshToken();
    if (accessToken == null && refreshToken == null) return false;

    try {
      final response = await _apiClient.dio.get('/auth/me');
      if (response.statusCode != 200) return false;

      final data = Map<String, dynamic>.from(response.data as Map);
      final userId = data['id'] as String?;
      if (userId == null || userId.isEmpty) return false;

      // Online validation succeeds regardless of local storage availability.
      try {
        await _tokenStorage.rememberVerifiedUser(userId);
      } catch (_) {}
      return true;
    } on DioException catch (error) {
      if (!_isConnectionFailure(error)) return false;

      // Offline access is only allowed after an earlier server verification.
      // A cached medication list must exist and be decryptable for that user.
      try {
        final userId = await _tokenStorage.getFreshVerifiedUserId();
        if (userId == null) return false;
        // İlk sürümdeki ilaç önbelleğini de kabul etmeye devam ediyoruz.
        try {
          final cached = await MedicationLocalCache.instance.read(userId: userId);
          if (cached != null && _isFresh(cached.cachedAt)) return true;
        } catch (_) {
          // Bu önbellek bozulmuşsa diğer türleri de dene.
        }

        for (final category in [
          OfflineListCache.tasks,
          OfflineListCache.appointments,
          OfflineListCache.today,
        ]) {
          try {
            final cached = await OfflineListCache.instance.read(
              userId: userId,
              category: category,
            );
            if (cached != null && _isFresh(cached.cachedAt)) return true;
          } catch (_) {
            // Okunamayan yerel veri oturum yetkisi vermez.
          }
        }
        return false;
      } catch (_) {
        return false;
      }
    }
  }

  static bool _isFresh(DateTime savedAt) {
    final age = DateTime.now().toUtc().difference(savedAt.toUtc());
    return !age.isNegative && age <= const Duration(days: 7);
  }

  static bool _isConnectionFailure(DioException error) {
    return error.type == DioExceptionType.connectionError ||
        error.type == DioExceptionType.connectionTimeout ||
        error.type == DioExceptionType.receiveTimeout ||
        error.type == DioExceptionType.sendTimeout;
  }

  Future<void> logout() async {
    // Best effort server revocation. If offline, local credentials are still
    // cleared, but the remote token remains valid until expiry or revocation.
    final refreshToken = await _tokenStorage.getRefreshToken();
    try {
      if (refreshToken != null) {
        final logoutClient = Dio(
          BaseOptions(
            baseUrl: ApiClient.baseUrl,
            connectTimeout: const Duration(seconds: 4),
            receiveTimeout: const Duration(seconds: 4),
          ),
        );
        await logoutClient.post(
          '/auth/logout',
          data: {'refresh_token': refreshToken},
        );
      }
    } catch (_) {
      // Do not prevent the person from leaving the device's local session.
    } finally {
      try { await NotificationService.instance.cancelWaterReminders(); } catch (_) {}
      await _tokenStorage.clearTokens();
    }
  }
}
