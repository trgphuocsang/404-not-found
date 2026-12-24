import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;

import '../config/api_config.dart';
import 'api_client.dart';
import 'security_local_store.dart';

class PasskeyRegistration {
  final String credentialId;
  final DateTime registeredAt;

  const PasskeyRegistration({
    required this.credentialId,
    required this.registeredAt,
  });
}

class PasskeyService {
  final ApiClient _apiClient;
  final http.Client _httpClient;

  PasskeyService({ApiClient? apiClient, http.Client? httpClient})
    : _apiClient = apiClient ?? ApiClient(),
      _httpClient = httpClient ?? http.Client();

  void dispose() => _httpClient.close();

  Future<PasskeyRegistration> register() async {
    final requestedAt = DateTime.now().toUtc();
    final response = await _send(
      'POST',
      '/auth/passkeys/register',
      body: {
        'deviceName': SecurityLocalStore.currentDeviceName,
        'platform': _platform,
        'requestedAt': requestedAt.toIso8601String(),
      },
    );
    if (response.statusCode != 200 && response.statusCode != 201) {
      throw _responseError(response);
    }

    final data = _decodeBody(response.body);
    if (data is! Map) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Phản hồi đăng ký Passkey không hợp lệ: thiếu credentialId.',
      );
    }

    final credentialId =
        data['credentialId']?.toString() ??
        data['credential_id']?.toString() ??
        '';
    if (credentialId.trim().isEmpty) {
      throw ApiException(
        statusCode: response.statusCode,
        message: 'Máy chủ không trả về credentialId cho Passkey.',
      );
    }

    final rawRegisteredAt = data['registeredAt'] ?? data['registered_at'];
    final registeredAt = DateTime.tryParse(
      rawRegisteredAt?.toString() ?? '',
    );
    return PasskeyRegistration(
      credentialId: credentialId.trim(),
      registeredAt: registeredAt ?? requestedAt,
    );
  }

  Future<void> revoke({required String credentialId}) async {
    final response = await _send(
      'DELETE',
      '/auth/passkeys/revoke',
      body: {
        'credentialId': credentialId,
        'deviceName': SecurityLocalStore.currentDeviceName,
        'platform': _platform,
        'requestedAt': DateTime.now().toUtc().toIso8601String(),
      },
    );
    if (response.statusCode != 200 && response.statusCode != 204) {
      throw _responseError(response);
    }
  }

  Future<http.Response> _send(
    String method,
    String path, {
    required Map<String, dynamic> body,
  }) async {
    final token = await _apiClient.getToken();
    if (token == null) {
      throw const ApiException(
        statusCode: 401,
        isUnauthorized: true,
        message: 'Phiên đăng nhập không hợp lệ hoặc đã hết hạn.',
      );
    }
    final headers = {
      'Accept': 'application/json',
      'Content-Type': 'application/json; charset=utf-8',
      'Authorization': 'Bearer $token',
    };

    try {
      final requestBody = jsonEncode(body);
      final uri = ApiConfig.uri(path);
      final response = switch (method) {
        'POST' => await _httpClient
            .post(uri, headers: headers, body: requestBody)
            .timeout(ApiConfig.requestTimeout),
        'DELETE' => await _httpClient
            .delete(uri, headers: headers, body: requestBody)
            .timeout(ApiConfig.requestTimeout),
        _ => throw ArgumentError.value(method, 'method'),
      };
      if (response.statusCode == 401) {
        await _apiClient.clearToken();
      }
      return response;
    } on SocketException catch (error) {
      throw ApiException(
        message: 'Lỗi mạng khi gọi API Passkey: ${error.message}',
      );
    } on TimeoutException {
      throw const ApiException(
        message: 'Hết thời gian chờ phản hồi API Passkey.',
      );
    } on ApiException {
      rethrow;
    } catch (error) {
      throw ApiException(message: 'Lỗi gọi API Passkey: $error');
    }
  }

  ApiException _responseError(http.Response response) {
    final data = _decodeBody(response.body);
    final message = data is Map
        ? (data['message'] ?? data['error'] ?? data['detail'])?.toString()
        : null;
    return ApiException(
      statusCode: response.statusCode,
      isUnauthorized: response.statusCode == 401,
      message: message ?? 'API Passkey trả về HTTP ${response.statusCode}.',
    );
  }

  dynamic _decodeBody(String body) {
    if (body.trim().isEmpty) return null;
    try {
      return jsonDecode(body);
    } on FormatException {
      return null;
    }
  }

  String get _platform {
    if (kIsWeb) return 'web';
    return Platform.operatingSystem;
  }
}
