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
    int? danhMucId,
    String? search,
    String trangThai = 'DANG_BAN',
    int limit = 15,
    int offset = 0,
  }) async {
    final query = <String, String>{
      'trangThai': trangThai,
      'limit': limit.toString(),
      'offset': offset.toString(),
    };

    if (danhMucId != null) {
      query['danhMucId'] = danhMucId.toString();
    }

    final cleanSearch = search?.trim() ?? '';
    if (cleanSearch.isNotEmpty) {
      query['q'] = cleanSearch;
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
