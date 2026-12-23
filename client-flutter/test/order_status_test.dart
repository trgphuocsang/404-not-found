import 'package:flutter_test/flutter_test.dart';
import 'package:tv3_client/models/order_status.dart';

void main() {
  group('orderStatusStage', () {
    test('groups newly placed aliases as pending', () {
      expect(orderStatusStage('DA_DAT'), OrderStatusStage.pending);
      expect(orderStatusStage('Chờ xác nhận'), OrderStatusStage.pending);
      expect(orderStatusStage('pending'), OrderStatusStage.pending);
    });

    test('groups confirmed and preparing aliases together', () {
      expect(orderStatusStage('DA_XAC_NHAN'), OrderStatusStage.preparing);
      expect(orderStatusStage('Chờ lấy hàng'), OrderStatusStage.preparing);
      expect(orderStatusStage('preparing'), OrderStatusStage.preparing);
    });

    test('classifies delivery, completion, and cancellation aliases', () {
      expect(orderStatusStage('shipping'), OrderStatusStage.delivering);
      expect(orderStatusStage('Đã giao'), OrderStatusStage.delivered);
      expect(orderStatusStage('completed'), OrderStatusStage.delivered);
      expect(orderStatusStage('canceled'), OrderStatusStage.cancelled);
    });
  });
}
