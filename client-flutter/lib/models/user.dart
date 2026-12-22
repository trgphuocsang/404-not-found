class UserModel {
  final int id;
  final String hoTen;
  final String soDienThoai;
  final String? email;
  final String vaiTro;
  final String? trangThai;

  const UserModel({
    required this.id,
    required this.hoTen,
    required this.soDienThoai,
    this.email,
    required this.vaiTro,
    this.trangThai,
  });

  factory UserModel.fromJson(Map<String, dynamic> json) {
    final rawId = json['id'];
    final id = rawId is int ? rawId : int.tryParse(rawId?.toString() ?? '') ?? 0;

    return UserModel(
      id: id,
      hoTen: (json['ho_ten'] ?? json['hoTen'] ?? '').toString(),
      soDienThoai:
          (json['so_dien_thoai'] ?? json['soDienThoai'] ?? '').toString(),
      email: json['email']?.toString(),
      vaiTro: (json['vai_tro'] ?? json['vaiTro'] ?? 'KHACH_HANG').toString(),
      trangThai: (json['trang_thai'] ?? json['trangThai'])?.toString(),
    );
  }
}