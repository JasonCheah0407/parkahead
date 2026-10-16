class AppConfig {
  // 10.0.2.2 is how the Android emulator reaches your PC's localhost
  static const String baseUrl =
      String.fromEnvironment('API_URL', defaultValue: 'http://10.0.2.2:3000');
}