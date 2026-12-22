class CategoryModel {
  final int id;
  final String tenDanhMuc;
  final String? moTa;
  final String? trangThai;

  const CategoryModel({
    required this.id,
    required this.tenDanhMuc,
    this.moTa,
    this.trangThai,
  });

  factory CategoryModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    return CategoryModel(
      id: id,
      tenDanhMuc:
          (json['ten_danh_muc'] ?? json['tenDanhMuc'] ?? '').toString(),
      moTa: json['mo_ta']?.toString() ?? json['moTa']?.toString(),
      trangThai:
          json['trang_thai']?.toString() ?? json['trangThai']?.toString(),
    );
  }
}