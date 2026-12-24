import 'api_client.dart';

class FrequentService {
  final ApiClient _apiClient;

  FrequentService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<dynamic> listItems() =>
      _apiClient.get('/mua-thuong-xuyen', requiresAuth: true);

  Future<dynamic> addItem({
    required int sanPhamId,
    int soLuongMacDinh = 1,
    bool nhanThongBaoKm = true,
  }) {
    return _apiClient.post(
      '/mua-thuong-xuyen',
      requiresAuth: true,
      body: {
        'sanPhamId': sanPhamId,
        'soLuongMacDinh': soLuongMacDinh,
        'nhanThongBaoKm': nhanThongBaoKm,
      },
    );
  }

  Future<dynamic> updateItem(
    int id, {
    int? soLuongMacDinh,
    bool? nhanThongBaoKm,
  }) {
    final body = <String, dynamic>{};
    if (soLuongMacDinh != null) body['soLuongMacDinh'] = soLuongMacDinh;
    if (nhanThongBaoKm != null) body['nhanThongBaoKm'] = nhanThongBaoKm;
    return _apiClient.patch(
      '/mua-thuong-xuyen/$id',
      requiresAuth: true,
      body: body,
    );
  }

  Future<dynamic> deleteItem(int id) =>
      _apiClient.delete('/mua-thuong-xuyen/$id', requiresAuth: true);
}

class NotificationService {
  final ApiClient _apiClient;

  NotificationService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<dynamic> getNotifications({int limit = 50, int offset = 0}) {
    return _apiClient.get(
      '/thong-bao',
      requiresAuth: true,
      queryParameters: {
        'limit': limit.toString(),
        'offset': offset.toString(),
      },
    );
  }

  Future<dynamic> getUnreadCount() =>
      _apiClient.get('/thong-bao/chua-doc', requiresAuth: true);

  Future<dynamic> markAsRead(int id) =>
      _apiClient.patch('/thong-bao/$id/da-doc', requiresAuth: true);

  Future<dynamic> markAllAsRead() =>
      _apiClient.patch('/thong-bao/doc-tat-ca', requiresAuth: true);
}