import '../models/category.dart';
import '../models/product.dart';
import 'api_client.dart';

class CatalogService {
  final ApiClient _apiClient;

  CatalogService({ApiClient? apiClient})
      : _apiClient = apiClient ?? ApiClient();

  Future<List<CategoryModel>> getCategories({
    String trangThai = 'HOAT_DONG',
  }) async {
    final data = await _apiClient.get(
      '/danh-muc',
      queryParameters: {'trangThai': trangThai},
    );

    final rawList = _extractList(
      data,
      keys: ['data', 'items', 'danhMuc', 'danh_muc'],
    );
    final result = <CategoryModel>[];
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        result.add(CategoryModel.fromJson(item));
      }
    }
    return result;
  }

  Future<List<ProductModel>> getProducts({
    String? danhMuc,
    String? tuKhoa,
    String trangThai = 'DANG_BAN',
    int limit = 50,
    int offset = 0,
  }) async {
    final query = <String, String>{
      'trangThai': trangThai,
      'limit': limit.toString(),
      'offset': offset.toString(),
    };

    final cleanCategory = danhMuc?.trim() ?? '';
    if (cleanCategory.isNotEmpty) {
      query['danhMuc'] = cleanCategory;
    }

    final cleanSearch = tuKhoa?.trim() ?? '';
    if (cleanSearch.isNotEmpty) {
      query['tuKhoa'] = cleanSearch;
    }

    final data = await _apiClient.get(
      '/san-pham',
      queryParameters: query,
    );

    final rawList = _extractList(
      data,
      keys: ['data', 'items', 'sanPham', 'san_pham', 'products'],
    );
    final result = <ProductModel>[];
    for (final item in rawList) {
      if (item is Map<String, dynamic>) {
        result.add(ProductModel.fromJson(item));
      }
    }
    return result;
  }

  Future<ProductModel> getProductDetail(int id) async {
    final data = await _apiClient.get('/san-pham/$id');
    if (data is Map<String, dynamic>) {
      final raw = data['data'] ?? data['sanPham'] ?? data['san_pham'] ?? data;
      if (raw is Map<String, dynamic>) {
        return ProductModel.fromJson(raw);
      }
    }
    throw const ApiException(message: 'Không đọc được chi tiết sản phẩm.');
  }

  List<dynamic> _extractList(dynamic data, {required List<String> keys}) {
    if (data is List) return data;
    if (data is Map<String, dynamic>) {
      for (final key in keys) {
        final value = data[key];
        if (value is List) return value;
      }
    }
    return const [];
  }
}