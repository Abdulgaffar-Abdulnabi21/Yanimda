import 'package:dio/dio.dart';
import 'api_client.dart';

class AccountService {
  final _authorized = ApiClient();
  final _public = Dio(BaseOptions(baseUrl: ApiClient.baseUrl,
    connectTimeout:const Duration(seconds:10),receiveTimeout:const Duration(seconds:10)));

  Future<void> sendVerification(String email) async {
    await _public.post('/account/send-verification',data:{'email':email});
  }
  Future<void> verifyEmail(String email,String code) async {
    await _public.post('/account/verify-email',data:{'email':email,'code':code});
  }
  Future<void> forgotPassword(String email) async {
    await _public.post('/account/forgot-password',data:{'email':email});
  }
  Future<void> resetPassword(String email,String code,String newPassword) async {
    await _public.post('/account/reset-password',data:{'email':email,'code':code,'new_password':newPassword});
  }
  Future<void> changePassword(String oldPassword,String newPassword) async {
    await _authorized.dio.post('/account/change-password',data:{'current_password':oldPassword,'new_password':newPassword});
  }
  Future<void> deleteAccount(String password) async {
    await _authorized.dio.post('/account/delete',data:{'password':password,'confirmation':'SİL'});
  }
}
