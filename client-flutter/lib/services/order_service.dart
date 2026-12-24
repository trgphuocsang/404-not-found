import 'api_client.dart';
import '../models/delivery_route.dart';

class OrderDraftItem {
  final int sanPhamId;
  final int soLuong;

  const OrderDraftItem({required this.sanPhamId, required this.soLuong});

  Map<String, dynamic> toJson() => {'sanPhamId': sanPhamId, 'soLuong': soLuong};
}

class OrderService {
  final ApiClient _apiClient;
  static const Map<String, String> _paymentApiCodes = {
    'COD': 'TIEN_MAT',
    'BANK_QR': 'CHUYEN_KHOAN',
    'MOMO': 'VI_DIEN_TU',
    'ZALOPAY': 'VI_DIEN_TU',
    'CARD': 'CHUYEN_KHOAN',
  };

  OrderService({ApiClient? apiClient}) : _apiClient = apiClient ?? ApiClient();

  Future<dynamic> createOrder({
    required String nguoiNhan,
    required String soDienThoaiNhan,
    required String diaChiGiao,
    required DateTime ngayGiaoDuKien,
    required String khungGioGiao,
    required String donViVanChuyen,
    required String donViVanChuyenTen,
    required DeliveryRouteEstimate deliveryEstimate,
    required String phuongThucThanhToan,
    required String maThamChieuThanhToan,
    required int tienHang,
    required int tienGiamGia,
    required int phiGiaoHang,
    required int shippingDiscountAmount,
    String? maVoucherPhiShip,
    required int tongThanhToan,
    int? tyLeVoucher,
    required List<OrderDraftItem> items,
    String? maVoucher,
    int? khuyenMaiId,
    String? ghiChu,
  }) async {
    final requestedPaymentMethod = phuongThucThanhToan.trim().toUpperCase();
    final paymentMethod = requestedPaymentMethod == 'SHOPEEPAY'
        ? 'COD'
        : requestedPaymentMethod;
    final apiPaymentCode = _paymentApiCodes[paymentMethod];
    if (apiPaymentCode == null) {
      throw ArgumentError.value(
        phuongThucThanhToan,
        'phuongThucThanhToan',
        'Phương thức thanh toán không được hỗ trợ.',
      );
    }

    final body = <String, dynamic>{
      'nguoiNhan': nguoiNhan.trim(),
      'soDienThoaiNhan': soDienThoaiNhan.trim(),
      'diaChiGiao': diaChiGiao.trim(),
      'ngayGiaoDuKien':
          '${ngayGiaoDuKien.year.toString().padLeft(4, '0')}-'
          '${ngayGiaoDuKien.month.toString().padLeft(2, '0')}-'
          '${ngayGiaoDuKien.day.toString().padLeft(2, '0')}',
      'khungGioGiao': khungGioGiao.trim(),
      'donViVanChuyen': donViVanChuyen,
      'phuongThucThanhToan': apiPaymentCode,
      'khuyenMaiId': khuyenMaiId,
      'items': items.map((e) => e.toJson()).toList(),
    };
    final cleanVoucher = maVoucher?.trim().toUpperCase();
    if (cleanVoucher != null && cleanVoucher.isNotEmpty) {
      body['maVoucher'] = cleanVoucher;
    }
    final cleanShippingVoucher = maVoucherPhiShip?.trim().toUpperCase();
    if (cleanShippingVoucher != null && cleanShippingVoucher.isNotEmpty) {
      body['maVoucherPhiShip'] = cleanShippingVoucher;
    }

    final cleanNote = ghiChu?.trim() ?? '';
    body['ghiChu'] = [
      '[PTTT=$paymentMethod]',
      if (paymentMethod != 'COD' && maThamChieuThanhToan.trim().isNotEmpty)
        '[REF=${maThamChieuThanhToan.trim()}]',
      '[BH404_CARRIER=${donViVanChuyen.trim().toUpperCase()}]',
      '[BH404_CARRIER_NAME=${donViVanChuyenTen.trim()}]',
      '[BH404_ROUTE=${deliveryEstimate.code}]',
      '[BH404_ROUTE_LABEL=${deliveryEstimate.label}]',
      '[BH404_ESTIMATED_START=${deliveryEstimate.earliestDelivery.toIso8601String()}]',
      '[BH404_ESTIMATED_DELIVERY=${deliveryEstimate.estimatedDelivery.toIso8601String()}]',
      '[BH404_ESTIMATED_WINDOW=${deliveryEstimate.windowLabel}]',
      '[BH404_SUBTOTAL=$tienHang]',
      '[BH404_DISCOUNT=$tienGiamGia]',
      '[BH404_SHIPPING_FEE=$phiGiaoHang]',
      '[BH404_SHIPPING_DISCOUNT=$shippingDiscountAmount]',
      '[BH404_NET_SHIPPING_FEE=${(phiGiaoHang - shippingDiscountAmount).clamp(0, phiGiaoHang)}]',
      '[BH404_GRAND_TOTAL=$tongThanhToan]',
      if (cleanVoucher != null && cleanVoucher.isNotEmpty)
        '[BH404_VOUCHER=$cleanVoucher]',
      if (cleanVoucher != null &&
          cleanVoucher.isNotEmpty &&
          tyLeVoucher != null)
        '[BH404_VOUCHER_RATE=$tyLeVoucher]',
      if (cleanShippingVoucher != null && cleanShippingVoucher.isNotEmpty)
        '[BH404_SHIPPING_VOUCHER=$cleanShippingVoucher]',
      if (cleanNote.isNotEmpty) cleanNote,
    ].join(' · ');

    return _apiClient.post('/don-hang', requiresAuth: true, body: body);
  }

  Future<Map<String, String>> getCurrentUserContact() async {
    final data = await _apiClient.get('/auth/toi', requiresAuth: true);
    if (data is! Map<String, dynamic>) {
      throw const ApiException(
        message: 'Không đọc được thông tin liên hệ của tài khoản.',
      );
    }
    return {
      'hoTen': (data['ho_ten'] ?? data['hoTen'] ?? '').toString().trim(),
      'soDienThoai': (data['so_dien_thoai'] ?? data['soDienThoai'] ?? '')
          .toString()
          .trim(),
    };
  }

  Future<dynamic> getOrders() async {
    return _apiClient.get('/don-hang', requiresAuth: true);
  }

  Future<dynamic> getOrderDetail(int id) async {
    return _apiClient.get('/don-hang/$id', requiresAuth: true);
  }

  Future<dynamic> cancelOrder(int id, {String reason = 'Khách yêu cầu hủy'}) {
    return _apiClient.patch(
      '/don-hang/$id/trang-thai',
      requiresAuth: true,
      body: {'trangThaiMoi': 'DA_HUY', 'lyDoHuy': reason},
    );
  }

  Future<dynamic> cancelOrderItem(
    int orderId,
    int itemId, {
    required String reason,
  }) {
    return _apiClient.patch(
      '/don-hang/$orderId/chi-tiet/$itemId/huy',
      requiresAuth: true,
      body: {'lyDoHuy': reason},
    );
  }

  Future<dynamic> rescheduleOrder({
    required int orderId,
    required DateTime deliveryDate,
    required String timeSlot,
    String note = 'Khách yêu cầu đổi lịch giao',
  }) {
    final date =
        '${deliveryDate.year.toString().padLeft(4, '0')}-'
        '${deliveryDate.month.toString().padLeft(2, '0')}-'
        '${deliveryDate.day.toString().padLeft(2, '0')}';
    return _apiClient.patch(
      '/don-hang/$orderId/doi-lich',
      requiresAuth: true,
      body: {'ngayGiaoDuKien': date, 'khungGioGiao': timeSlot, 'ghiChu': note},
    );
  }
}
