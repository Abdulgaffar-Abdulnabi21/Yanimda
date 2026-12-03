import 'package:dio/dio.dart';

import '../models/profile_models.dart';
import 'api_client.dart';

class ProfileService {
  final ApiClient _apiClient = ApiClient();

  String _dateOnly(DateTime date) {
    final year = date.year.toString().padLeft(4, '0');

    final month = date.month.toString().padLeft(2, '0');

    final day = date.day.toString().padLeft(2, '0');

    return '$year-$month-$day';
  }

  Future<UserAccount> getAccount() async {
    final response = await _apiClient.dio.get('/auth/me');

    return UserAccount.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }

  Future<UserProfile?> getProfile() async {
    try {
      final response = await _apiClient.dio.get('/profile');

      return UserProfile.fromJson(
        Map<String, dynamic>.from(response.data as Map),
      );
    } on DioException catch (e) {
      if (e.response?.statusCode == 404) {
        return null;
      }

      rethrow;
    }
  }

  Future<UserProfile> saveProfile({DateTime? birthDate, String? phone}) async {
    final response = await _apiClient.dio.put(
      '/profile',
      data: {
        'birth_date': birthDate != null ? _dateOnly(birthDate) : null,
        'phone': phone,
      },
    );

    return UserProfile.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  }
}
