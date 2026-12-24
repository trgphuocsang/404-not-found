import 'package:flutter_test/flutter_test.dart';
import 'package:tv3_client/models/shipping_voucher.dart';

void main() {
  group('shipping vouchers', () {
    test(
      'requires subtotal to reach 300000 before opening the first voucher',
      () {
        expect(bestShippingVoucher(299999), isNull);
        expect(amountToNextShippingVoucher(299999), 1);
        expect(bestShippingVoucher(300000)?.code, 'FREESHIP15');
      },
    );

    test('uses the single best eligible voucher at 500000', () {
      expect(bestShippingVoucher(500000)?.code, 'FREESHIP20');
      expect(bestShippingVoucher(499999)?.code, 'FREESHIP15');
      expect(
        shippingVoucherDiscount(
          subtotal: 500000,
          shippingFee: 20000,
          voucherCode: 'FREESHIP20',
        ),
        20000,
      );
      expect(
        shippingVoucherDiscount(
          subtotal: 500000,
          shippingFee: 20000,
          voucherCode: 'FREESHIP15',
        ),
        0,
      );
    });

    test('caps discount at the current shipping fee', () {
      expect(
        shippingVoucherDiscount(
          subtotal: 300000,
          shippingFee: 10000,
          voucherCode: 'FREESHIP15',
        ),
        10000,
      );
      expect(
        shippingVoucherDiscount(
          subtotal: 500000,
          shippingFee: 0,
          voucherCode: 'FREESHIP20',
        ),
        0,
      );
    });
  });
}
