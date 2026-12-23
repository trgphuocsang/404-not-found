class ProductModel {
  final int id;
  final String tenSanPham;
  final String donViTinh;
  final double giaBan;
  final String? hinhAnhUrl;
  final int? danhMucId;
  final String? tenDanhMuc;
  final String? trangThai;
  final String? tinhTrangTon;
  final String? moTa;

  const ProductModel({
    required this.id,
    required this.tenSanPham,
    required this.donViTinh,
    required this.giaBan,
    this.hinhAnhUrl,
    this.danhMucId,
    this.tenDanhMuc,
    this.trangThai,
    this.tinhTrangTon,
    this.moTa,
  });

  factory ProductModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    final rawPrice = json['gia_ban'] ?? json['giaBan'] ?? 0;
    final giaBan = rawPrice is num
        ? rawPrice.toDouble()
        : double.tryParse(rawPrice.toString()) ?? 0;

    final rawCatId = json['danh_muc_id'] ?? json['danhMucId'];
    final danhMucId = rawCatId == null
        ? null
        : (rawCatId is int ? rawCatId : int.tryParse(rawCatId.toString()));

    return ProductModel(
      id: id,
      tenSanPham:
          (json['ten_san_pham'] ?? json['tenSanPham'] ?? '').toString(),
      donViTinh:
          (json['don_vi_tinh'] ?? json['donViTinh'] ?? 'sp').toString(),
      giaBan: giaBan,
      hinhAnhUrl: (json['hinh_anh'] ??
              json['hinh_anh_url'] ??
              json['hinhAnhUrl'] ??
              json['hinhAnh'])
          ?.toString(),
      danhMucId: danhMucId,
      tenDanhMuc:
          (json['ten_danh_muc'] ?? json['tenDanhMuc'])?.toString(),
      trangThai:
          (json['trang_thai'] ?? json['trangThai'])?.toString(),
      tinhTrangTon:
          (json['tinh_trang_ton'] ?? json['tinhTrangTon'])?.toString(),
      moTa: (json['mo_ta'] ?? json['moTa'])?.toString(),
    );
  }
}