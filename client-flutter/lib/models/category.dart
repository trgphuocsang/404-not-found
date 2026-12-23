class CategoryModel {
  final int id;
  final String? maDanhMuc;
  final String tenDanhMuc;
  final String? moTa;
  final String? hinhAnh;
  final String? trangThai;
  final int? soSanPham;

  const CategoryModel({
    required this.id,
    this.maDanhMuc,
    required this.tenDanhMuc,
    this.moTa,
    this.hinhAnh,
    this.trangThai,
    this.soSanPham,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    final rawCount = json['so_san_pham'] ?? json['soSanPham'];
    final soSanPham = rawCount == null
        ? null
        : (rawCount is int ? rawCount : int.tryParse(rawCount.toString()));

    return CategoryModel(
      id: id,
      maDanhMuc: (json['ma_danh_muc'] ?? json['maDanhMuc'])?.toString(),
      tenDanhMuc:
          (json['ten_danh_muc'] ?? json['tenDanhMuc'] ?? '').toString(),
      moTa: (json['mo_ta'] ?? json['moTa'])?.toString(),
      hinhAnh: (json['hinh_anh'] ?? json['hinhAnh'])?.toString(),
      trangThai: (json['trang_thai'] ?? json['trangThai'])?.toString(),
      soSanPham: soSanPham,
    );
  }
}