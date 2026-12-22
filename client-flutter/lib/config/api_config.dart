class ApiConfig {
  ApiConfig._();

  // Base URL cố định của Backend (không thêm /api)
  static const String baseUrl = 'https://four04-not-found-4m1b.onrender.com';

  // Timeout dự phòng cho Render gói Free (lần đầu có thể đánh thức server)
  static const Duration requestTimeout = Duration(seconds: 35);

  static Uri uri(String path, [Map<String, String>? queryParameters]) {
    final cleanPath = path.startsWith('/') ? path : '/$path';
    final baseUri = Uri.parse('$baseUrl$cleanPath');
    if (queryParameters == null || queryParameters.isEmpty) {
      return baseUri;
    }
    return baseUri.replace(
      queryParameters: {
        ...baseUri.queryParameters,
        ...queryParameters,
      },
    );
  }
}