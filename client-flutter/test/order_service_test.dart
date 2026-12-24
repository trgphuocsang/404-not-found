import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:tv3_client/models/delivery_route.dart';
import 'package:tv3_client/services/api_client.dart';
import 'package:tv3_client/services/order_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('maps legacy ShopeePay selections to COD', () async {
    SharedPreferences.setMockInitialValues({});
    late Map<String, dynamic> requestBody;
    final httpClient = MockClient((request) async {
      requestBody = jsonDecode(request.body) as Map<String, dynamic>;
      return http.Response('{}', 200);
    });
    final service = OrderService(
      apiClient: ApiClient(client: httpClient),
    );
    final now = DateTime(2026, 12, 23, 12);

    try {
      await service.createOrder(
        nguoiNhan: 'Người nhận',
        soDienThoaiNhan: '0900000000',
        diaChiGiao: 'Quận 1, TP.HCM',
        ngayGiaoDuKien: now,
        khungGioGiao: 'Buổi sáng',
        donViVanChuyen: 'GHN',
        donViVanChuyenTen: 'GHN',
        deliveryEstimate: DeliveryRouteEstimate(
          type: DeliveryRouteType.innerCity,
          earliestDelivery: now,
          estimatedDelivery: now,
        ),
        phuongThucThanhToan: 'shopeepay',
        maThamChieuThanhToan: 'BH404-123',
        tienHang: 100000,
        tienGiamGia: 0,
        phiGiaoHang: 20000,
        shippingDiscountAmount: 0,
        tongThanhToan: 120000,
        items: const [],
      );

      expect(requestBody['phuongThucThanhToan'], 'TIEN_MAT');
      expect(requestBody['ghiChu'], contains('[PTTT=COD]'));
      expect(requestBody['ghiChu'], isNot(contains('[REF=BH404-123]')));
    } finally {
      httpClient.close();
    }
  });
}
