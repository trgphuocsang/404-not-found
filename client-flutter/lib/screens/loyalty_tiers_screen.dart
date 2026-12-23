import 'package:flutter/material.dart';

import '../models/member_tier.dart';
import '../models/order_status.dart';
import '../models/user.dart';

class LoyaltyTiersScreen extends StatefulWidget {
  final UserModel user;
  final int monthlyOrderCount;
  final List<Map<String, dynamic>> orders;
  final bool hasLoadedOrders;
  final String? orderLoadError;
  final VoidCallback? onOpenCart;

  const LoyaltyTiersScreen({
    super.key,
    required this.user,
    required this.monthlyOrderCount,
    required this.orders,
    required this.hasLoadedOrders,
    required this.orderLoadError,
    required this.onOpenCart,
  });

  @override
  State<LoyaltyTiersScreen> createState() => _LoyaltyTiersScreenState();
}

class _LoyaltyTiersScreenState extends State<LoyaltyTiersScreen> {
  static const _accent = Color(0xFF00897B);
  static const _background = Color(0xFFF5F5F5);
  static const _tiers = [
    _LoyaltyTier(
      name: 'Đồng',
      code: 'NEW5',
      discountPercent: 5,
      minOrders: 0,
      maxOrders: 0,
      color: Color(0xFF8D6E63),
      icon: Icons.workspace_premium_outlined,
    ),
    _LoyaltyTier(
      name: 'Bạc',
      code: 'LOYALTY_MONTH_5',
      discountPercent: 5,
      minOrders: 1,
      maxOrders: 2,
      color: Color(0xFF78909C),
      icon: Icons.military_tech_outlined,
    ),
    _LoyaltyTier(
      name: 'Vàng',
      code: 'LOYALTY_SILVER_8',
      discountPercent: 8,
      minOrders: 3,
      maxOrders: 5,
      color: Color(0xFFFFA000),
      icon: Icons.workspace_premium,
    ),
    _LoyaltyTier(
      name: 'Kim cương',
      code: 'LOYALTY_GOLD_10',
      discountPercent: 10,
      minOrders: 6,
      maxOrders: null,
      color: Color(0xFF26A69A),
      icon: Icons.diamond_outlined,
    ),
  ];

  late int _selectedTierIndex;

  int get _currentTierIndex {
    final count = widget.monthlyOrderCount;
    if (count >= 6) return 3;
    if (count >= 3) return 2;
    if (count >= 1) return 1;
    return 0;
  }

  int get _completedOrderCount => widget.orders
      .where(
        (order) =>
            orderStatusStage(
              order['trang_thai'] ?? order['trangThai'] ?? order['status'],
            ) ==
            OrderStatusStage.delivered,
      )
      .length;

  int get _voucherUseCount => widget.orders
      .where(
        (order) =>
            orderStatusStage(
              order['trang_thai'] ?? order['trangThai'] ?? order['status'],
            ) ==
            OrderStatusStage.delivered &&
            _voucherCodes(order).isNotEmpty,
      )
      .fold<int>(0, (total, order) => total + _voucherCodes(order).length);

  int get _totalSavings => widget.orders
      .where(
        (order) =>
            orderStatusStage(
              order['trang_thai'] ?? order['trangThai'] ?? order['status'],
            ) ==
            OrderStatusStage.delivered,
      )
      .fold<int>(
        0,
        (total, order) =>
            total +
            _orderAmount(
              order,
              const ['tien_giam_gia', 'tienGiamGia', 'discountAmount'],
              'BH404_DISCOUNT',
            ) +
            _orderAmount(
              order,
              const ['shippingDiscountAmount', 'giam_phi_ship'],
              'BH404_SHIPPING_DISCOUNT',
            ),
      );

  @override
  void initState() {
    super.initState();
    _selectedTierIndex = _currentTierIndex;
  }

  int _orderAmount(
    Map<String, dynamic> order,
    List<String> keys,
    String metadataKey,
  ) {
    for (final key in keys) {
      final value = order[key];
      if (value != null) {
        final parsed = _parseAmount(value);
        if (parsed != null) return parsed;
      }
    }
    final note = (order['ghi_chu'] ?? order['ghiChu'] ?? '').toString();
    final match = RegExp(
      '\\[' + RegExp.escape(metadataKey) + r'=([^\]]+)\]',
    ).firstMatch(note);
    return match == null ? 0 : (_parseAmount(match.group(1)) ?? 0);
  }

  int? _parseAmount(Object? value) {
    if (value is num) return value.round();
    final text = value?.toString().trim() ?? '';
    if (text.isEmpty) return null;
    if (RegExp(r'^\d{1,3}(?:\.\d{3})+$').hasMatch(text)) {
      return int.tryParse(text.replaceAll('.', ''));
    }
    return double.tryParse(text.replaceAll(',', ''))?.round() ??
        int.tryParse(text.replaceAll(RegExp(r'\D'), ''));
  }

  Set<String> _voucherCodes(Map<String, dynamic> order) {
    final codes = <String>{};
    for (final key in const [
      'maVoucher',
      'ma_voucher',
      'voucherCode',
      'maVoucherPhiShip',
      'ma_voucher_phi_ship',
    ]) {
      final value = order[key]?.toString().trim().toUpperCase();
      if (value != null && value.isNotEmpty) codes.add(value);
    }
    final note = (order['ghi_chu'] ?? order['ghiChu'] ?? '').toString();
    for (final match in RegExp(
      r'\[(?:BH404_)?(?:SHIPPING_)?VOUCHER=([A-Z0-9_]+)\]',
    ).allMatches(note)) {
      final code = match.group(1);
      if (code != null && code.isNotEmpty) codes.add(code);
    }
    return codes;
  }

  String _formatAmount(int amount) {
    final digits = amount.clamp(0, 1 << 62).toString();
    final output = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) {
        output.write('.');
      }
      output.write(digits[index]);
    }
    return output.toString();
  }

  String get _cycleEnd {
    final year = DateTime.now().year;
    return '31/12/$year';
  }

  String get _displayName {
    final name = widget.user.hoTen.trim();
    return name.isEmpty ? 'bạn' : name;
  }

  String get _username {
    final email = widget.user.email?.trim() ?? '';
    if (email.contains('@')) return email.split('@').first;
    if (email.isNotEmpty) return email;
    return 'ziitran0501';
  }

  double get _progress {
    if (_currentTierIndex == _tiers.length - 1) return 1;
    final nextTier = _tiers[_currentTierIndex + 1];
    final target = nextTier.minOrders;
    if (target <= 0) return 1;
    return (widget.monthlyOrderCount / target).clamp(0.0, 1.0).toDouble();
  }

  int get _ordersToNextTier {
    if (_currentTierIndex == _tiers.length - 1) return 0;
    return (_tiers[_currentTierIndex + 1].minOrders -
            widget.monthlyOrderCount)
        .clamp(0, 1000000);
  }

  Future<void> _showMoreOffers() async {
    final currentOffer = MemberTier.fromMonthlyOrderCount(
      widget.monthlyOrderCount,
    );
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(18, 4, 18, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Ưu đãi khả dụng',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: const Color(0xFFE0F2F1),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: _accent),
                ),
                child: Text(
                  '${currentOffer.voucherCode} · Giảm '
                  '${currentOffer.discountPercent}% tiền hàng\n'
                  'Số đơn hợp lệ tháng này: ${widget.monthlyOrderCount}\n'
                  'Không giảm phí ship nội bộ 20.000đ.',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              if (!widget.hasLoadedOrders || widget.orderLoadError != null) ...[
                const SizedBox(height: 8),
                Text(
                  widget.orderLoadError ??
                      'Dữ liệu đơn hàng chưa tải xong; ưu đãi cần được xác minh lại.',
                  style: const TextStyle(color: Colors.black54, fontSize: 12),
                ),
              ],
              const SizedBox(height: 12),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _accent),
                onPressed: widget.onOpenCart == null
                    ? null
                    : () {
                        Navigator.pop(sheetContext);
                        Navigator.pop(context);
                        widget.onOpenCart!.call();
                      },
                child: const Text('Về giỏ hàng'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(sheetContext),
                child: const Text('Đóng'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final currentTier = _tiers[_currentTierIndex];
    final selectedTier = _tiers[_selectedTierIndex];
    final nextTier = _currentTierIndex < _tiers.length - 1
        ? _tiers[_currentTierIndex + 1]
        : null;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Khách hàng thân thiết'),
        backgroundColor: _background,
        foregroundColor: Colors.black87,
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          _buildMemberCard(currentTier, nextTier),
          const SizedBox(height: 14),
          _buildCycleCard(),
          const SizedBox(height: 18),
          const Text(
            'Bảng các bậc khách hàng ưu tú',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          for (var index = 0; index < _tiers.length; index++)
            _buildTierTile(index, selectedTier),
          const SizedBox(height: 12),
          FilledButton.icon(
            onPressed: _showMoreOffers,
            style: FilledButton.styleFrom(
              backgroundColor: _accent,
              minimumSize: const Size.fromHeight(48),
            ),
            icon: const Icon(Icons.local_offer_outlined),
            label: const Text('Xem thêm ưu đãi'),
          ),
          if (widget.orderLoadError != null) ...[
            const SizedBox(height: 10),
            Text(
              'Chưa thể xác minh đơn hàng: ${widget.orderLoadError}',
              style: TextStyle(
                color: Theme.of(context).colorScheme.error,
                fontSize: 12,
              ),
            ),
          ] else if (!widget.hasLoadedOrders) ...[
            const SizedBox(height: 10),
            const Text(
              'Đang dùng dữ liệu đơn hàng hiện có; hạng sẽ được xác nhận khi tải xong.',
              style: TextStyle(color: Colors.black54, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildMemberCard(_LoyaltyTier currentTier, _LoyaltyTier? nextTier) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF004D40), Color(0xFF00897B)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Stack(
        children: [
          const Positioned(
            right: 2,
            top: 0,
            child: Icon(Icons.auto_awesome, color: Color(0x55FFFFFF), size: 44),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Thân chào $_displayName',
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 12),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: Colors.white.withValues(alpha: 0.13),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(color: Colors.white38),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'THẺ THÀNH VIÊN BÁCH HÓA 404',
                      style: TextStyle(
                        color: Colors.white70,
                        fontSize: 10,
                        letterSpacing: 0.8,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      _username,
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(currentTier.icon, color: Colors.amberAccent),
                        const SizedBox(width: 7),
                        Expanded(
                          child: Text(
                            'Hạng ${currentTier.name}',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Hiệu lực đến $_cycleEnd',
                            textAlign: TextAlign.end,
                            maxLines: 2,
                            style: const TextStyle(
                              color: Colors.white70,
                              fontSize: 11,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 11),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: LinearProgressIndicator(
                        value: _progress,
                        minHeight: 8,
                        backgroundColor: Colors.white24,
                        color: Colors.amberAccent,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      nextTier == null
                          ? 'Bạn đang ở bậc cao nhất.'
                          : 'Còn $_ordersToNextTier đơn hợp lệ để lên ${nextTier.name}.',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Hạng và mã giảm được xét theo đơn hợp lệ trong tháng.',
                style: TextStyle(color: Colors.white70, fontSize: 11),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCycleCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.autorenew, color: _accent),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  _currentTierIndex == _tiers.length - 1
                      ? 'Duy trì thứ hạng'
                      : 'Khởi động chu kỳ mới / Duy trì thứ hạng',
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              ),
              Text(
                'đến $_cycleEnd',
                style: const TextStyle(color: Colors.black54, fontSize: 12),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _buildStat(
                  icon: Icons.savings_outlined,
                  label: 'Tiết kiệm',
                  value: '${_formatAmount(_totalSavings)}đ',
                  detail: 'Giảm giá + ưu đãi ship đã áp dụng',
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _buildStat(
                  icon: Icons.confirmation_number_outlined,
                  label: 'Đã sử dụng',
                  value: '$_voucherUseCount voucher',
                  detail: '$_completedOrderCount đơn hoàn tất',
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildStat({
    required IconData icon,
    required String label,
    required String value,
    required String detail,
  }) {
    return Container(
      constraints: const BoxConstraints(minHeight: 112),
      padding: const EdgeInsets.all(11),
      decoration: BoxDecoration(
        color: const Color(0xFFF2F8F7),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: _accent, size: 20),
          const SizedBox(height: 5),
          Text(label, style: const TextStyle(fontSize: 12)),
          const SizedBox(height: 3),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              fontSize: 15,
              color: _accent,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            detail,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 10, color: Colors.black54),
          ),
        ],
      ),
    );
  }

  Widget _buildTierTile(int index, _LoyaltyTier selectedTier) {
    final tier = _tiers[index];
    final selected = _selectedTierIndex == index;
    final current = _currentTierIndex == index;
    final range = switch ((tier.minOrders, tier.maxOrders)) {
      (0, 0) => '0 đơn hợp lệ/tháng',
      (1, 2) => '1–2 đơn hợp lệ/tháng',
      (3, 5) => '3–5 đơn hợp lệ/tháng',
      _ => '6+ đơn hợp lệ/tháng',
    };
    return Card(
      margin: const EdgeInsets.only(bottom: 8),
      color: selected ? const Color(0xFFEAF5F3) : Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: selected ? _accent : const Color(0xFFE1E7E5),
          width: selected ? 1.4 : 1,
        ),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: () => setState(() => _selectedTierIndex = index),
        child: Padding(
          padding: const EdgeInsets.all(13),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Icon(tier.icon, color: tier.color),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Hạng ${tier.name}',
                      style: const TextStyle(fontWeight: FontWeight.bold),
                    ),
                  ),
                  if (current)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _accent,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'ĐANG HẠNG',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 9,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    )
                  else
                    const Icon(Icons.chevron_right, color: Colors.black45),
                ],
              ),
              if (selected) ...[
                const SizedBox(height: 9),
                Text('Điều kiện đạt: $range.'),
                Text(
                  'Duy trì: giữ mức đơn hợp lệ này trong chu kỳ tháng.',
                ),
                const SizedBox(height: 4),
                Text(
                  'Ưu đãi: ${tier.code} · giảm ${tier.discountPercent}% tiền hàng.',
                  style: const TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 3),
                const Text(
                  'Phí ship theo tuyến; mã giảm không áp dụng vào phí ship nội bộ 20.000đ.',
                  style: TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _LoyaltyTier {
  final String name;
  final String code;
  final int discountPercent;
  final int minOrders;
  final int? maxOrders;
  final Color color;
  final IconData icon;

  const _LoyaltyTier({
    required this.name,
    required this.code,
    required this.discountPercent,
    required this.minOrders,
    required this.maxOrders,
    required this.color,
    required this.icon,
  });
}
