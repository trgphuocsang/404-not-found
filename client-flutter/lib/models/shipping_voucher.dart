class ShippingVoucherOffer {
  final String code;
  final String title;
  final int minimumSubtotal;
  final int discountAmount;

  const ShippingVoucherOffer({
    required this.code,
    required this.title,
    required this.minimumSubtotal,
    required this.discountAmount,
  });
}

const shippingVoucher15k = ShippingVoucherOffer(
  code: 'FREESHIP15',
  title: 'Giảm 15.000đ phí vận chuyển',
  minimumSubtotal: 300000,
  discountAmount: 15000,
);

const shippingVoucher20k = ShippingVoucherOffer(
  code: 'FREESHIP20',
  title: 'Giảm 20.000đ phí vận chuyển',
  minimumSubtotal: 500000,
  discountAmount: 20000,
);

ShippingVoucherOffer? bestShippingVoucher(double subtotal) {
  final amount = subtotal.round();
  if (amount >= shippingVoucher20k.minimumSubtotal) {
    return shippingVoucher20k;
  }
  if (amount >= shippingVoucher15k.minimumSubtotal) {
    return shippingVoucher15k;
  }
  return null;
}

int shippingVoucherDiscount({
  required double subtotal,
  required int shippingFee,
  required String? voucherCode,
}) {
  final offer = bestShippingVoucher(subtotal);
  if (offer == null || offer.code != voucherCode) return 0;
  return offer.discountAmount.clamp(0, shippingFee).toInt();
}

int amountToNextShippingVoucher(double subtotal) {
  final amount = subtotal.round();
  if (amount >= shippingVoucher15k.minimumSubtotal) return 0;
  return shippingVoucher15k.minimumSubtotal - amount;
}
