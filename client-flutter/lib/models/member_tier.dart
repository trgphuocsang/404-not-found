class MemberTier {
  final int monthlyOrderCount;
  final String name;
  final String voucherCode;
  final int discountPercent;
  final int? nextTierOrderCount;
  final String? nextTierName;

  const MemberTier({
    required this.monthlyOrderCount,
    required this.name,
    required this.voucherCode,
    required this.discountPercent,
    required this.nextTierOrderCount,
    required this.nextTierName,
  });

  factory MemberTier.fromMonthlyOrderCount(int orderCount) {
    final count = orderCount < 0 ? 0 : orderCount;
    if (count == 0) {
      return const MemberTier(
        monthlyOrderCount: 0,
        name: 'Thành viên mới',
        voucherCode: 'NEW5',
        discountPercent: 5,
        nextTierOrderCount: 1,
        nextTierName: 'Thân thiết Tháng',
      );
    }
    if (count <= 2) {
      return MemberTier(
        monthlyOrderCount: count,
        name: 'Thân thiết Tháng',
        voucherCode: 'LOYALTY_MONTH_5',
        discountPercent: 5,
        nextTierOrderCount: 3,
        nextTierName: 'Thân thiết Bạc',
      );
    }
    if (count <= 5) {
      return MemberTier(
        monthlyOrderCount: count,
        name: 'Thân thiết Bạc',
        voucherCode: 'LOYALTY_SILVER_8',
        discountPercent: 8,
        nextTierOrderCount: 6,
        nextTierName: 'Thân thiết Vàng',
      );
    }
    return MemberTier(
      monthlyOrderCount: count,
      name: 'Thân thiết Vàng',
      voucherCode: 'LOYALTY_GOLD_10',
      discountPercent: 10,
      nextTierOrderCount: null,
      nextTierName: null,
    );
  }

  int get ordersToNextTier {
    final target = nextTierOrderCount;
    return target == null
        ? 0
        : (target - monthlyOrderCount).clamp(0, 1000000).toInt();
  }

  double get progress {
    final target = nextTierOrderCount;
    if (target == null) return 1;
    return (monthlyOrderCount / target).clamp(0.0, 1.0).toDouble();
  }
}
