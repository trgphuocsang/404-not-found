import 'package:flutter_test/flutter_test.dart';
import 'package:tv3_client/models/member_tier.dart';

void main() {
  group('member tiers', () {
    test('assigns the new member offer and next-tier progress at zero orders', () {
      final tier = MemberTier.fromMonthlyOrderCount(0);

      expect(tier.name, 'Thành viên mới');
      expect(tier.voucherCode, 'NEW5');
      expect(tier.discountPercent, 5);
      expect(tier.ordersToNextTier, 1);
      expect(tier.progress, 0);
    });

    test('advances through monthly, silver, and gold thresholds', () {
      expect(
        MemberTier.fromMonthlyOrderCount(2).nextTierName,
        'Thân thiết Bạc',
      );
      final silver = MemberTier.fromMonthlyOrderCount(3);
      expect(silver.name, 'Thân thiết Bạc');
      expect(silver.discountPercent, 8);
      expect(silver.ordersToNextTier, 3);

      final gold = MemberTier.fromMonthlyOrderCount(6);
      expect(gold.name, 'Thân thiết Vàng');
      expect(gold.discountPercent, 10);
      expect(gold.nextTierName, isNull);
      expect(gold.progress, 1);
    });
  });
}
