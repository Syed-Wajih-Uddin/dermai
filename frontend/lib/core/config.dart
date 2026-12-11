class Config {
  /// Override at run time:  flutter run -d chrome --dart-define=API_URL=https://api.example.com/api
  static const apiUrl = String.fromEnvironment('API_URL', defaultValue: 'http://localhost:5000/api');
  static String get fileBase => apiUrl.replaceFirst(RegExp(r'/api/?$'), '');
  static String url(String? path) {
    if (path == null || path.isEmpty) return '';
    return path.startsWith('http') ? path : '$fileBase$path';
  }

  static const disclaimer = 'AI-generated information is for assistance only and does not replace professional medical advice.';
}
