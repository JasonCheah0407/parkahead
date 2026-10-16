import 'package:dio/dio.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'constants.dart';

class ApiClient {
  ApiClient._() {
    dio = Dio(BaseOptions(
      baseUrl: AppConfig.baseUrl,
      connectTimeout: const Duration(seconds: 10),
      receiveTimeout: const Duration(seconds: 10),
      headers: {'Content-Type': 'application/json'},
    ));

    // Attach the saved token to every request automatically
    dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        final token = await storage.read(key: _tokenKey);
        if (token != null) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      },
    ));
  }

  static final ApiClient instance = ApiClient._();
  static const _tokenKey = 'auth_token';

  final FlutterSecureStorage storage = const FlutterSecureStorage();
  late final Dio dio;

  Future<void> saveToken(String token) => storage.write(key: _tokenKey, value: token);
  Future<String?> readToken() => storage.read(key: _tokenKey);
  Future<void> clearToken() => storage.delete(key: _tokenKey);
}

/// Turns any error into a message that is safe to show the user
String apiErrorMessage(Object e) {
  if (e is DioException) {
    final data = e.response?.data;
    if (data is Map && data['error'] != null) {
      final details = data['details'];
      if (details is List && details.isNotEmpty) return details.join('\n');
      return data['error'].toString();
    }
    if (e.type == DioExceptionType.connectionTimeout ||
        e.type == DioExceptionType.receiveTimeout ||
        e.type == DioExceptionType.connectionError) {
      return 'Cannot reach the server. Check that the API is running.';
    }
  }
  return 'Something went wrong. Please try again.';
}