import 'package:flutter_test/flutter_test.dart';
import 'package:tv3_client/models/delivery_route.dart';

void main() {
  group('delivery route classification', () {
    test('recognizes Ho Chi Minh City districts and aliases', () {
      expect(
        classifyDeliveryRoute('12 Nguyễn Huệ, Q.1, TP.HCM'),
        DeliveryRouteType.innerCity,
      );
      expect(
        classifyDeliveryRoute('Phường Linh Trung, Thủ Đức'),
        DeliveryRouteType.innerCity,
      );
      expect(
        classifyDeliveryRoute('Hóc Môn, Hồ Chí Minh'),
        DeliveryRouteType.innerCity,
      );
    });

    test('classifies a district in another city as interprovincial', () {
      expect(
        classifyDeliveryRoute('Quận Hải Châu, Đà Nẵng'),
        DeliveryRouteType.interprovincial,
      );
      expect(
        classifyDeliveryRoute('Ninh Kiều, Cần Thơ'),
        DeliveryRouteType.interprovincial,
      );
    });

    test('recognizes a Ho Chi Minh City district keyword', () {
      expect(
        classifyDeliveryRoute('Quận 3'),
        DeliveryRouteType.innerCity,
      );
    });
  });

  group('delivery route estimates', () {
    final now = DateTime(2026, 12, 23, 10, 30);

    test('estimates inner-city arrival four hours from now', () {
      final estimate = estimateDeliveryRoute('Q12, TP.HCM', now: now);

      expect(estimate.estimatedDelivery, DateTime(2026, 12, 23, 14, 30));
      expect(estimate.displayLabel, contains('23/12/2026'));
      expect(estimate.displayLabel, contains('14:30'));
    });

    test('estimates interprovincial range two to three days from now', () {
      final estimate = estimateDeliveryRoute('Ninh Kiều, Cần Thơ', now: now);

      expect(estimate.earliestDelivery, DateTime(2026, 12, 25, 10, 30));
      expect(estimate.estimatedDelivery, DateTime(2026, 12, 26, 10, 30));
      expect(estimate.displayLabel, contains('25/12/2026 - 26/12/2026'));
    });

    test('reconstructs legacy estimates from the order creation time', () {
      final estimate = estimateDeliveryRouteForOrder(
        address: 'Ninh Kiều, Cần Thơ',
        createdAt: now,
      );

      expect(estimate.earliestDelivery, DateTime(2026, 12, 25, 10, 30));
      expect(estimate.estimatedDelivery, DateTime(2026, 12, 26, 10, 30));
    });
  });
}
