import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import '../core/api_client.dart';
import '../models/app_user.dart';
import '../core/push_service.dart';

class AuthProvider extends ChangeNotifier {
  final ApiClient _api = ApiClient.instance;

  AppUser? user;
  bool initializing = true;

  /// Runs at app start: if a saved token is still valid, log in silently
  Future<void> tryAutoLogin() async {
    final token = await _api.readToken();
    if (token != null) {
      try {
        final res = await _api.dio.get('/auth/me');
        user = AppUser.fromJson(res.data['user']);
      } on DioException catch (e) {
        // Only discard the token if the server says it is invalid
        if (e.response?.statusCode == 401) await _api.clearToken();
      }
    }
    initializing = false;
    notifyListeners();
  }

  /// Each method returns null on success, or an error message on failure
  Future<String?> login(String email, String password) =>
      _authenticate('/auth/login', {'email': email, 'password': password});

  Future<String?> register(String name, String email, String password) =>
      _authenticate('/auth/register', {'name': name, 'email': email, 'password': password});

  Future<String?> _authenticate(String path, Map<String, dynamic> body) async {
    try {
      final res = await _api.dio.post(path, data: body);
      await _api.saveToken(res.data['token'] as String);
      user = AppUser.fromJson(res.data['user']);
      notifyListeners();
      return null;
    } catch (e) {
      return apiErrorMessage(e);
    }
  }

  Future<void> logout() async {
    await PushService.instance.unregister(); // needs the login token, so do it first
    await _api.clearToken();
    user = null;
    notifyListeners();
  }
}