import '../models/user.dart';
import 'api_client.dart';

class AuthService {
  final ApiClient _apiClient;

  AuthService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  Future<void> register({
    required String hoTen,
    required String soDienThoai,
    String? email,
    required String matKhau,
  }) async {
    final body = <String, dynamic>{
      'hoTen': hoTen.trim(),
      'soDienThoai': soDienThoai.trim(),
      'matKhau': matKhau,
    };

    final cleanEmail = email?.trim() ?? '';
    if (cleanEmail.isNotEmpty) {
      body['email'] = cleanEmail;
    }

    await _apiClient.post('/auth/dang-ky', body: body);
  }

  Future<UserModel> login({
    required String soDienThoai,
    required String matKhau,
  }) async {
    final data = await _apiClient.post(
      '/auth/dang-nhap',
      body: {
        'soDienThoai': soDienThoai.trim(),
        'matKhau': matKhau,
      },
    );

    if (data is! Map<String, dynamic>) {
      throw const ApiException(message: 'Phản hồi đăng nhập không hợp lệ.');
    }

    final token = data['token']?.toString() ?? '';
    if (token.isEmpty) {
      throw const ApiException(message: 'Không nhận được token từ máy chủ.');
    }

    await _apiClient.saveToken(token);

    final rawUser = data['nguoiDung'] ?? data['nguoi_dung'] ?? data['user'];
    if (rawUser is Map<String, dynamic>) {
      return UserModel.fromJson(rawUser);
    }

    return getCurrentUser();
  }

  Future<UserModel?> tryRestoreSession() async {
    final token = await _apiClient.getToken();
    if (token == null) return null;

    try {
      return await getCurrentUser();
    } on ApiException catch (e) {
      if (e.isUnauthorized || e.statusCode == 401) {
        await _apiClient.clearToken();
        return null;
      }
      rethrow;
    }
  }

  Future<UserModel> getCurrentUser() async {
    final data = await _apiClient.get('/auth/toi', requiresAuth: true);
    if (data is Map<String, dynamic>) {
      final rawUser = data['nguoiDung'] ?? data['nguoi_dung'] ?? data;
      if (rawUser is Map<String, dynamic>) {
        return UserModel.fromJson(rawUser);
      }
    }
    throw const ApiException(message: 'Không đọc được hồ sơ tài khoản.');
  }

  Future<void> logout() async {
    await _apiClient.clearToken();
  }
}