import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

import '../config/api_config.dart';

class ApiException implements Exception {
  final int? statusCode;
  final String message;
  final bool isUnauthorized;

  const ApiException({
    required this.message,
    this.statusCode,
    this.isUnauthorized = false,
  });

  @override
  String toString() => message;
}

class ApiClient {
  static const String _tokenKey = 'tv3_jwt_token';

  final http.Client _client;

  ApiClient({http.Client? client}) : _client = client ?? http.Client();

  Future<String?> getToken() async {
    final prefs = await SharedPreferences.getInstance();
    final token = prefs.getString(_tokenKey);
    if (token == null || token.trim().isEmpty) return null;
    return token.trim();
  }

  Future<void> saveToken(String token) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_tokenKey, token.trim());
  }

  Future<void> clearToken() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_tokenKey);
  }

  Future<dynamic> get(
    String path, {
    Map<String, String>? queryParameters,
    bool requiresAuth = false,
  }) {
    return _request(
      method: 'GET',
      path: path,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
    );
  }

  Future<dynamic> post(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool requiresAuth = false,
  }) {
    return _request(
      method: 'POST',
      path: path,
      body: body,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
    );
  }

  Future<dynamic> patch(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool requiresAuth = false,
  }) {
    return _request(
      method: 'PATCH',
      path: path,
      body: body,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
    );
  }

  Future<dynamic> delete(
    String path, {
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    bool requiresAuth = false,
  }) {
    return _request(
      method: 'DELETE',
      path: path,
      body: body,
      queryParameters: queryParameters,
      requiresAuth: requiresAuth,
    );
  }

  Future<dynamic> _request({
    required String method,
    required String path,
    Map<String, dynamic>? body,
    Map<String, String>? queryParameters,
    required bool requiresAuth,
  }) async {
    final uri = ApiConfig.uri(path, queryParameters);

    final headers = <String, String>{
      'Content-Type': 'application/json; charset=utf-8',
      'Accept': 'application/json',
    };

    if (requiresAuth) {
      final token = await getToken();
      if (token != null) {
        headers['Authorization'] = 'Bearer $token';
      }
    }

    final encodedBody = body == null ? null : jsonEncode(body);

    try {
      late http.Response response;

      switch (method) {
        case 'GET':
          response = await _client
              .get(uri, headers: headers)
              .timeout(ApiConfig.requestTimeout);
          break;
        case 'POST':
          response = await _client
              .post(uri, headers: headers, body: encodedBody)
              .timeout(ApiConfig.requestTimeout);
          break;
        case 'PATCH':
          response = await _client
              .patch(uri, headers: headers, body: encodedBody)
              .timeout(ApiConfig.requestTimeout);
          break;
        case 'DELETE':
          response = await _client
              .delete(uri, headers: headers, body: encodedBody)
              .timeout(ApiConfig.requestTimeout);
          break;
        default:
          throw const ApiException(message: 'Phương thức HTTP không hỗ trợ.');
      }

      final text = utf8.decode(response.bodyBytes);
      final dynamic data = text.isEmpty ? null : jsonDecode(text);

      if (response.statusCode >= 200 && response.statusCode < 300) {
        return data;
      }

      final serverMessage = _extractMessage(data);

      switch (response.statusCode) {
        case 401:
          if (requiresAuth) {
            await clearToken();
          }
          throw ApiException(
            statusCode: 401,
            isUnauthorized: true,
            message: serverMessage ??
                'Phiên đăng nhập hết hạn hoặc không hợp lệ. Vui lòng đăng nhập lại.',
          );
        case 403:
          throw ApiException(
            statusCode: 403,
            message: serverMessage ??
                'Tài khoản không có quyền thực hiện thao tác này.',
          );
        case 404:
          throw ApiException(
            statusCode: 404,
            message: serverMessage ?? 'Không tìm thấy dữ liệu yêu cầu.',
          );
        case 409:
          throw ApiException(
            statusCode: 409,
            message: serverMessage ?? 'Dữ liệu bị trùng lặp.',
          );
        default:
          if (response.statusCode >= 500) {
            throw ApiException(
              statusCode: response.statusCode,
              message: serverMessage ??
                  'Máy chủ đang gặp sự cố, vui lòng thử lại sau.',
            );
          }
          throw ApiException(
            statusCode: response.statusCode,
            message: serverMessage ??
                'Yêu cầu không hợp lệ (HTTP ${response.statusCode}).',
          );
      }
    } on SocketException catch (e) {
      final detail = (e.osError?.message ?? e.message).trim();
      throw ApiException(
        message: detail.isNotEmpty
            ? 'Mất kết nối mạng ($detail).'
            : 'Mất kết nối mạng. Vui lòng kiểm tra Wi-Fi/4G và thử lại.',
      );
    } on TimeoutException {
      throw const ApiException(
        message:
            'Kết nối quá thời gian (Render có thể đang khởi động). Hãy thử lại.',
      );
    } on FormatException {
      throw const ApiException(
        message: 'Phản hồi từ máy chủ không đúng định dạng JSON.',
      );
    } on ApiException {
      rethrow;
    } catch (e) {
      throw ApiException(
        message: 'Lỗi gọi API: $e',
      );
    }
  }

  String? _extractMessage(dynamic data) {
    if (data is Map<String, dynamic>) {
      final msg = data['message'] ?? data['error'];
      if (msg != null && msg.toString().trim().isNotEmpty) {
        return msg.toString().trim();
      }
    }
    return null;
  }
}