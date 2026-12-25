import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/delivery_route.dart';
import '../models/order_status.dart';
import '../services/api_client.dart';
import '../services/cart_controller.dart';
import '../services/catalog_service.dart';
import '../services/order_service.dart';
import '../services/review_storage_service.dart';
import '../utils/order_date_formatter.dart';
import '../widgets/order_review_action_button.dart';
import '../widgets/product_image.dart';
import '../widgets/product_recommendation_grid.dart';
import 'order_review_screen.dart';

const _cancelReasons = [
  'Đổi ý',
  'Đặt nhầm sản phẩm hoặc số lượng',
  'Thời gian giao không phù hợp',
  'Tìm được giá tốt hơn',
  'Lý do khác',
];

final Map<int, String> _sessionCancelReasons = {};

Future<String?> _showCancellationReasonDialog(
  BuildContext context,
  String title,
) async {
  final otherReasonController = TextEditingController();
  var selectedReason = _cancelReasons.first;
  final result = await showDialog<String>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialogState) => AlertDialog(
        title: Text(title),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            DropdownButtonFormField<String>(
              isExpanded: true,
              initialValue: selectedReason,
              items: _cancelReasons
                  .map(
                    (reason) => DropdownMenuItem(
                      value: reason,
                      child: Text(
                        reason,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value != null) {
                  setDialogState(() => selectedReason = value);
                }
              },
            ),
            if (selectedReason == 'Lý do khác') ...[
              const SizedBox(height: 12),
              TextField(
                controller: otherReasonController,
                autofocus: true,
                maxLength: 200,
                decoration: const InputDecoration(
                  labelText: 'Nhập lý do',
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Đóng'),
          ),
          FilledButton(
            onPressed: () {
              final reason = selectedReason == 'Lý do khác'
                  ? otherReasonController.text.trim()
                  : selectedReason;
              if (reason.isNotEmpty) Navigator.pop(ctx, reason);
            },
            child: const Text('Tiếp tục'),
          ),
        ],
      ),
    ),
  );
  otherReasonController.dispose();
  return result;
}

String _paymentMethodCode(Map<String, dynamic> order) {
  final note = (order['ghi_chu'] ?? order['ghiChu'] ?? '').toString();
  final selectedCode =
      RegExp(r'\[PTTT=([A-Z_]+)\]').firstMatch(note)?.group(1) ??
      _metadataText(order, 'paymentMethod') ??
      _metadataText(order, 'BH404_PAYMENT_METHOD');
  const supportedCodes = {
    'COD',
    'BANK_QR',
    'MOMO',
    'ZALOPAY',
    'SHOPEEPAY',
    'CARD',
  };
  if (supportedCodes.contains(selectedCode)) return selectedCode!;

  switch ((order['phuong_thuc_thanh_toan'] ??
          order['phuongThucThanhToan'] ??
          '')
      .toString()
      .toUpperCase()) {
    case 'TIEN_MAT':
      return 'COD';
    case 'CHUYEN_KHOAN':
      return 'BANK';
    case 'VI_DIEN_TU':
      return 'WALLET';
    default:
      return 'UNKNOWN';
  }
}

String _paymentMethodLabel(Map<String, dynamic> order) {
  switch (_paymentMethodCode(order)) {
    case 'COD':
      return 'COD · Thanh toán khi nhận hàng';
    case 'BANK_QR':
      return 'Chuyển khoản ngân hàng (QR)';
    case 'MOMO':
      return 'Ví MoMo';
    case 'ZALOPAY':
      return 'Ví ZaloPay';
    case 'SHOPEEPAY':
      return 'Ví ShopeePay';
    case 'CARD':
      return 'Thẻ ATM / Thẻ quốc tế';
    case 'BANK':
      return 'Chuyển khoản ngân hàng';
    case 'WALLET':
      return 'Ví điện tử';
    default:
      return 'Chưa cập nhật';
  }
}

String _paymentStatusLabel(Map<String, dynamic> order) {
  if (_hasLocalOtpAwaitingReconciliation(order)) {
    return 'Chờ đối soát ngân hàng';
  }

  switch ((order['trang_thai_thanh_toan'] ?? order['trangThaiThanhToan'] ?? '')
      .toString()
      .toUpperCase()) {
    case 'DA_THANH_TOAN':
      return 'Đã thanh toán';
    case 'CHUA_THANH_TOAN':
      return 'Chưa thanh toán';
    case 'HOAN_TIEN':
      return 'Đã hoàn tiền';
    default:
      return 'Chưa cập nhật';
  }
}

class _VoucherReceipt {
  final String code;
  final int rate;
  final int discount;

  const _VoucherReceipt({
    required this.code,
    required this.rate,
    required this.discount,
  });
}

class _OrderPriceSummary {
  final int subtotal;
  final int discount;
  final int shippingFee;
  final int shippingDiscount;
  final String? shippingVoucherCode;
  final int grandTotal;

  const _OrderPriceSummary({
    required this.subtotal,
    required this.discount,
    required this.shippingFee,
    required this.shippingDiscount,
    required this.shippingVoucherCode,
    required this.grandTotal,
  });
}

int? _parseOrderAmount(dynamic value) {
  if (value is num) return value.round();
  final normalized = value?.toString().replaceAll(',', '').trim() ?? '';
  return int.tryParse(normalized) ?? double.tryParse(normalized)?.round();
}

String? _metadataText(Map<String, dynamic> order, String key) {
  final note = (order['ghi_chu'] ?? order['ghiChu'] ?? '').toString();
  final pattern = RegExp(r'\[' + RegExp.escape(key) + r'=([^\]]*)\]');
  final matches = pattern.allMatches(note).toList();
  return matches.isEmpty ? null : matches.last.group(1)?.trim();
}

bool _hasLocalOtpAwaitingReconciliation(Map<String, dynamic> order) {
  final otpVerified =
      (_metadataText(order, 'otpVerifiedAtLocal') ??
              _metadataText(order, 'BH404_OTP_VERIFIED_LOCAL'))
          ?.toLowerCase() ==
      'true';
  final reconciliationStatus =
      (_metadataText(order, 'reconciliationStatus') ??
              _metadataText(order, 'BH404_RECONCILIATION_STATUS'))
          ?.toLowerCase();
  return otpVerified && reconciliationStatus == 'pending_verification';
}

int? _metadataAmount(Map<String, dynamic> order, String key) {
  final note = (order['ghi_chu'] ?? order['ghiChu'] ?? '').toString();
  final pattern = RegExp(
    r'\[' + RegExp.escape(key) + r'=([0-9]+(?:\.[0-9]+)?)\]',
  );
  final matches = pattern.allMatches(note).toList();
  return matches.isEmpty ? null : _parseOrderAmount(matches.last.group(1));
}

_VoucherReceipt? _voucherReceipt(Map<String, dynamic> order) {
  final note = (order['ghi_chu'] ?? order['ghiChu'] ?? '').toString();
  final codeMatches = RegExp(r'\[VOUCHER=([A-Z0-9_]+)\]')
      .allMatches(note)
      .toList();
  final discountMatches = RegExp(r'\[VOUCHER_DISCOUNT=([0-9]+(?:\.[0-9]+)?)\]')
      .allMatches(note)
      .toList();
  final rateMatches = RegExp(r'\[VOUCHER_RATE=([0-9]+)\]')
      .allMatches(note)
      .toList();
  final code =
      (codeMatches.isNotEmpty ? codeMatches.last.group(1) : null) ??
      _metadataText(order, 'BH404_VOUCHER');
  final discount =
      (discountMatches.isNotEmpty
          ? double.tryParse(discountMatches.last.group(1) ?? '')
          : null) ??
      _metadataAmount(order, 'BH404_DISCOUNT')?.toDouble();
  final rate =
      (rateMatches.isNotEmpty
          ? int.tryParse(rateMatches.last.group(1) ?? '')
          : null) ??
      _metadataAmount(order, 'BH404_VOUCHER_RATE');
  if (code == null || discount == null || rate == null) return null;
  return _VoucherReceipt(code: code, rate: rate, discount: discount.round());
}

String _voucherName(String code) {
  switch (code) {
    case 'NEW5':
      return 'Người dùng mới';
    case 'LOYALTY_MONTH_5':
      return 'Thân thiết Tháng';
    case 'LOYALTY_SILVER_8':
      return 'Thân thiết Bạc';
    case 'LOYALTY_GOLD_10':
      return 'Thân thiết Vàng';
    default:
      return 'Voucher';
  }
}

String _formatVndValue(dynamic value) {
  final numVal = value is num
      ? value.toDouble()
      : double.tryParse(value?.toString() ?? '') ?? 0;
  final rounded = numVal.round().toString();
  final buf = StringBuffer();
  for (int i = 0; i < rounded.length; i++) {
    if (i > 0 && (rounded.length - i) % 3 == 0) buf.write('.');
    buf.write(rounded[i]);
  }
  return '${buf.toString()}đ';
}

Widget _orderProgressWidget(String status, {bool compact = false}) {
  final stage = orderStatusStage(status);
  final activeStep = orderStatusProgressIndex(status);
  if (stage == OrderStatusStage.cancelled) {
    return const Text(
      'Đơn hàng đã hủy',
      style: TextStyle(color: Colors.red, fontWeight: FontWeight.w600),
    );
  }

  const labels = ['Đã đặt', 'Chuẩn bị', 'Đang giao', 'Đã giao'];
  const accent = Color(0xFF00897B);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(
        orderStatusMessage(status),
        style: TextStyle(
          fontSize: compact ? 12 : 14,
          fontWeight: FontWeight.w600,
        ),
      ),
      const SizedBox(height: 8),
      Row(
        children: [
          for (var index = 0; index < labels.length; index++) ...[
            if (index > 0)
              Expanded(
                child: Container(
                  height: 2,
                  color: index <= activeStep ? accent : Colors.grey.shade300,
                ),
              ),
            SizedBox(
              width: compact ? 52 : 58,
              child: Column(
                children: [
                  Icon(
                    index < activeStep
                        ? Icons.check_circle
                        : index == activeStep
                        ? Icons.radio_button_checked
                        : Icons.radio_button_unchecked,
                    size: compact ? 16 : 20,
                    color: index <= activeStep ? accent : Colors.grey.shade400,
                  ),
                  Text(
                    labels[index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: compact ? 9 : 10),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    ],
  );
}

class _ShipperProfile {
  final String name;
  final String phone;
  final String vehiclePlate;
  final double rating;
  final String? avatarUrl;
  final bool hasRealPhone;
  final bool isSimulated;

  const _ShipperProfile({
    required this.name,
    required this.phone,
    required this.vehiclePlate,
    required this.rating,
    required this.avatarUrl,
    required this.hasRealPhone,
    required this.isSimulated,
  });
}

_ShipperProfile _shipperProfile(Map<String, dynamic> order) {
  const mockDrivers = [
    ('Minh Anh', '51A-404.01', 4.9),
    ('Quốc Huy', '59C-404.02', 4.8),
    ('Thanh Bình', '50D-404.03', 5.0),
    ('Gia Bảo', '51B-404.04', 4.9),
  ];
  final rawId = order['id'];
  final orderId = rawId is int
      ? rawId
      : int.tryParse(rawId?.toString() ?? '') ?? 0;
  final mock = mockDrivers[orderId.abs() % mockDrivers.length];
  final rawName =
      order['ten_nhan_vien_giao'] ??
      order['tenNhanVienGiao'] ??
      order['ten_shipper'] ??
      order['tenShipper'];
  final rawPhone =
      order['so_dien_thoai_shipper'] ??
      order['soDienThoaiShipper'] ??
      order['shipperPhone'];
  final rawPlate =
      order['bien_so_xe_shipper'] ?? order['bien_so_xe'] ?? order['bienSoXe'];
  final rawRating =
      order['danh_gia_shipper'] ??
      order['shipperRating'] ??
      order['ratingShipper'];
  final name = rawName?.toString().trim() ?? '';
  final phone = rawPhone?.toString().trim() ?? '';
  final plate = rawPlate?.toString().trim() ?? '';
  final rating = double.tryParse(rawRating?.toString() ?? '');
  final avatar =
      order['anh_dai_dien_shipper'] ??
      order['avatar_shipper'] ??
      order['hinh_anh_shipper'] ??
      order['anhDaiDienShipper'];

  return _ShipperProfile(
    name: name.isEmpty ? mock.$1 : name,
    phone: phone.isEmpty ? '000 000 0000' : phone,
    vehiclePlate: plate.isEmpty ? mock.$2 : plate,
    rating: rating ?? mock.$3,
    avatarUrl: avatar?.toString(),
    hasRealPhone: phone.isNotEmpty,
    isSimulated: name.isEmpty || phone.isEmpty || plate.isEmpty,
  );
}

Future<void> _callOrCopyShipper(
  BuildContext context,
  _ShipperProfile shipper,
) async {
  if (!shipper.hasRealPhone) {
    try {
      await Clipboard.setData(ClipboardData(text: shipper.phone));
    } catch (error) {
      if (!context.mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không sao chép được SĐT mô phỏng: $error')),
      );
      return;
    }
    if (!context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('Đã sao chép SĐT mô phỏng của tài xế giao hàng.'),
      ),
    );
    return;
  }

  final phone = shipper.phone.replaceAll(RegExp(r'[^0-9+]'), '');
  try {
    final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (launched || !context.mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Không mở được ứng dụng gọi điện.')),
    );
  } catch (error) {
    if (!context.mounted) return;
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text('Không thể gọi shipper: $error')));
  }
}

Future<void> _showShipperChat(BuildContext context, String shipperName) async {
  final messageController = TextEditingController();
  final messages = <String>[
    'Xin chào, tôi là $shipperName. Tôi đang giao đơn hàng của bạn.',
  ];
  await showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    showDragHandle: true,
    builder: (sheetContext) => StatefulBuilder(
      builder: (sheetContext, setSheetState) => SafeArea(
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            16,
            4,
            16,
            MediaQuery.viewInsetsOf(sheetContext).bottom + 16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Chat với $shipperName',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 150),
                child: ListView(
                  shrinkWrap: true,
                  children: messages
                      .map(
                        (message) => Align(
                          alignment: message.startsWith('Bạn:')
                              ? Alignment.centerRight
                              : Alignment.centerLeft,
                          child: Card(
                            color: const Color(0xFFE8F5F3),
                            child: Padding(
                              padding: const EdgeInsets.all(10),
                              child: Text(message),
                            ),
                          ),
                        ),
                      )
                      .toList(),
                ),
              ),
              Wrap(
                spacing: 8,
                children: [
                  for (final quickMessage in [
                    'Tôi đang bận, vui lòng gọi lại',
                    'Tôi sẽ xuống nhận hàng',
                  ])
                    ActionChip(
                      label: Text(quickMessage),
                      onPressed: () => setSheetState(() {
                        messages.add('Bạn: $quickMessage');
                        messages.add(
                          'Tài xế: Đã nhận tin nhắn, tôi sẽ liên hệ lại.',
                        );
                      }),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: messageController,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        hintText: 'Nhập tin nhắn',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ),
                  IconButton.filled(
                    onPressed: () {
                      final message = messageController.text.trim();
                      if (message.isEmpty) return;
                      setSheetState(() {
                        messages.add('Bạn: $message');
                        messages.add(
                          'Tài xế: Đã nhận tin nhắn, tôi sẽ liên hệ lại.',
                        );
                        messageController.clear();
                      });
                    },
                    icon: const Icon(Icons.send),
                    tooltip: 'Gửi tin nhắn mô phỏng',
                  ),
                ],
              ),
              const SizedBox(height: 4),
              const Text(
                'Khung chat mô phỏng · tin nhắn chưa được gửi đến tài xế thật.',
                style: TextStyle(fontSize: 11, color: Colors.black54),
              ),
            ],
          ),
        ),
      ),
    ),
  );
  messageController.dispose();
}

class _ShipperCard extends StatelessWidget {
  final Map<String, dynamic> order;
  final bool compact;

  const _ShipperCard({required this.order, this.compact = false});

  @override
  Widget build(BuildContext context) {
    final shipper = _shipperProfile(order);
    final avatarUrl = shipper.avatarUrl?.trim() ?? '';
    return Container(
      margin: EdgeInsets.only(bottom: compact ? 8 : 12),
      padding: EdgeInsets.all(compact ? 10 : 14),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE8F5F3), Colors.white],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        border: Border.all(color: const Color(0xFF00897B), width: 1.3),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              CircleAvatar(
                radius: compact ? 22 : 28,
                backgroundColor: const Color(0xFFB2DFDB),
                child: avatarUrl.startsWith('http')
                    ? ClipOval(
                        child: Image.network(
                          avatarUrl,
                          width: compact ? 44 : 56,
                          height: compact ? 44 : 56,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) => const Icon(
                            Icons.person,
                            color: Color(0xFF00897B),
                          ),
                        ),
                      )
                    : const Icon(Icons.person, color: Color(0xFF00897B)),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      shipper.name,
                      style: TextStyle(
                        fontSize: compact ? 14 : 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      shipper.isSimulated
                          ? 'Tài xế giao hàng · Thông tin mô phỏng'
                          : 'Tài xế giao hàng',
                      style: TextStyle(
                        fontSize: compact ? 10 : 11,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Xe ${shipper.vehiclePlate}',
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(fontSize: compact ? 11 : 12),
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${shipper.rating.toStringAsFixed(1)}★',
                          style: const TextStyle(
                            color: Color(0xFFB77900),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              const Icon(
                Icons.phone_outlined,
                size: 17,
                color: Color(0xFF00897B),
              ),
              const SizedBox(width: 5),
              Expanded(
                child: Text(
                  shipper.hasRealPhone
                      ? shipper.phone
                      : '${shipper.phone} · mô phỏng',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: compact ? 11 : 13),
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => _callOrCopyShipper(context, shipper),
                icon: const Icon(Icons.call_outlined, size: 16),
                label: const Text('Gọi'),
              ),
              FilledButton.tonalIcon(
                onPressed: () => _showShipperChat(context, shipper.name),
                icon: const Icon(Icons.chat_bubble_outline, size: 16),
                label: const Text('Nhắn tin'),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

DeliveryRouteEstimate _deliveryEstimateForOrder(Map<String, dynamic> order) {
  final createdAt = DateTime.tryParse(
    (order['ngay_dat'] ?? order['created_at'] ?? order['createdAt'] ?? '')
        .toString(),
  );
  return estimateDeliveryRouteForOrder(
    address: (order['dia_chi_giao'] ?? order['diaChiGiao'] ?? '').toString(),
    createdAt: createdAt,
    savedRouteCode: _metadataText(order, 'BH404_ROUTE'),
    savedEarliestDelivery: DateTime.tryParse(
      _metadataText(order, 'BH404_ESTIMATED_START') ?? '',
    ),
    savedEstimatedDelivery: DateTime.tryParse(
      _metadataText(order, 'BH404_ESTIMATED_DELIVERY') ?? '',
    ),
  );
}

Widget _buildDeliveryScheduleInfo(
  Map<String, dynamic> order, {
  bool compact = false,
}) {
  final selectedDate = DateTime.tryParse(
    (order['ngay_giao_du_kien'] ?? order['ngayGiaoDuKien'] ?? '').toString(),
  );
  final selectedSlot = (order['khung_gio_giao'] ?? order['khungGioGiao'] ?? '')
      .toString()
      .trim();
  if (_carrierCode(order) == 'PICKUP') {
    return Text(
      'Lấy hàng chủ động · Phí vận chuyển 0đ'
      '${selectedDate == null ? '' : ' · ${DateFormat('dd/MM/yyyy').format(selectedDate)}'}'
      '${selectedSlot.isEmpty ? '' : ' · $selectedSlot'}',
      style: TextStyle(fontSize: compact ? 11 : 12),
    );
  }
  final estimate = _deliveryEstimateForOrder(order);
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      if (selectedDate != null)
        Text(
          'Lịch khách chọn: ${DateFormat('dd/MM/yyyy').format(selectedDate)}'
          '${selectedSlot.isEmpty ? '' : ' · $selectedSlot'}',
          style: TextStyle(fontSize: compact ? 11 : 12),
        ),
      Text(
        'Dự kiến theo tuyến: ${estimate.displayLabel}',
        style: TextStyle(fontSize: compact ? 11 : 12),
      ),
    ],
  );
}

Widget _buildDeliveryRouteTimeline(
  Map<String, dynamic> order, {
  bool compact = false,
}) {
  final rawOrderDate =
      order['ngay_dat'] ?? order['created_at'] ?? order['createdAt'];
  final rawOrderDateStr = rawOrderDate?.toString().trim() ?? '';
  final orderDate = DateTime.tryParse(rawOrderDateStr);
  final orderDateVn = orderDate?.toUtc().add(const Duration(hours: 7));
  final pickupEstimate = orderDateVn?.add(const Duration(minutes: 30));
  final now = DateTime.now();
  final currentTime = DateFormat('HH:mm').format(now);
  final routeEstimate = _deliveryEstimateForOrder(order);
  final isInnerCity = routeEstimate.type == DeliveryRouteType.innerCity;
  final rawLocation =
      order['vi_tri_hien_tai'] ??
      order['viTriHienTai'] ??
      order['tram_hien_tai'] ??
      order['diem_hien_tai'];
  final location = rawLocation?.toString().trim() ?? '';
  final rawId = order['id'];
  final orderId = rawId is int
      ? rawId
      : int.tryParse(rawId?.toString() ?? '') ?? 0;
  final distanceKm = 1.2 + (orderId.abs() % 7) * 0.3;
  final address = (order['dia_chi_giao'] ?? order['diaChiGiao'] ?? '')
      .toString()
      .trim();
  final destination =
      (order['tinh_thanh'] ??
              order['tinhThanh'] ??
              order['ten_tinh'] ??
              order['province'] ??
              '')
          .toString()
          .trim();
  final addressEnd = address.split(',').last.trim();
  final destinationLabel = destination.isNotEmpty ? destination : addressEnd;
  final currentPlace = location.isNotEmpty
      ? location
      : isInnerCity
      ? 'Cách địa chỉ nhận khoảng ${distanceKm.toStringAsFixed(1).replaceAll('.', ',')} km'
      : destinationLabel.isNotEmpty
      ? 'Trạm trung chuyển ước tính · hướng đến $destinationLabel'
      : 'Đang qua trạm trung chuyển liên tỉnh';
  final routeLabel = isInnerCity
      ? 'Đang giao nội thành'
      : 'Đang vận chuyển liên tỉnh';
  final pickupLabel = isInnerCity
      ? 'Shipper đã lấy hàng tại kho Bách Hóa 404'
      : 'Đã bàn giao trung chuyển TP.HCM';
  final expectedLabel = isInnerCity
      ? 'Giao trong ~4 giờ · dự kiến ${DateFormat('HH:mm').format(routeEstimate.estimatedDelivery)}'
      : routeEstimate.displayLabel;
  final formattedOrderDate = formatOrderDateTime(rawOrderDateStr);
  final milestones = [
    (
      'Đã đặt đơn & xác nhận',
      formattedOrderDate.isEmpty
          ? 'Thời gian xác nhận chưa cập nhật'
          : formattedOrderDate,
    ),
    (
      pickupLabel,
      pickupEstimate == null
          ? 'Thời gian lấy hàng ước tính'
          : 'Ước tính ${DateFormat('HH:mm').format(pickupEstimate)}',
    ),
    (routeLabel, '$currentPlace · Cập nhật $currentTime'),
    ('Giao hàng thành công', expectedLabel),
  ];

  return Container(
    margin: EdgeInsets.only(bottom: compact ? 8 : 12),
    padding: EdgeInsets.all(compact ? 10 : 14),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFFD8EAE7)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Lộ trình giao hàng',
          style: TextStyle(
            fontSize: compact ? 13 : 15,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'Thời gian và vị trí mang tính ước tính',
          style: TextStyle(fontSize: 10, color: Colors.black54),
        ),
        const SizedBox(height: 8),
        for (var index = 0; index < milestones.length; index++)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 24,
                child: Column(
                  children: [
                    Icon(
                      index < 2
                          ? Icons.check_circle
                          : index == 2
                          ? Icons.location_on
                          : Icons.radio_button_unchecked,
                      size: compact ? 17 : 20,
                      color: index <= 2
                          ? const Color(0xFF00897B)
                          : Colors.grey.shade400,
                    ),
                    if (index < milestones.length - 1)
                      Container(
                        width: 2,
                        height: compact ? 28 : 36,
                        color: index < 2
                            ? const Color(0xFF00897B)
                            : Colors.grey.shade300,
                      ),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: compact ? 8 : 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        milestones[index].$1,
                        style: TextStyle(
                          fontSize: compact ? 11 : 13,
                          fontWeight: index == 2
                              ? FontWeight.bold
                              : FontWeight.w500,
                          color: index <= 2
                              ? const Color(0xFF00897B)
                              : Colors.black54,
                        ),
                      ),
                      Text(
                        milestones[index].$2,
                        style: TextStyle(
                          fontSize: compact ? 10 : 11,
                          color: Colors.black54,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        const Divider(height: 12),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Icon(
              Icons.location_on_outlined,
              size: 17,
              color: Color(0xFF00897B),
            ),
            const SizedBox(width: 5),
            Expanded(
              child: Text(
                address.isEmpty
                    ? 'Địa chỉ nhận: Chưa cập nhật'
                    : 'Địa chỉ nhận: $address',
                style: TextStyle(fontSize: compact ? 11 : 12),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

_OrderPriceSummary _orderPriceSummary(Map<String, dynamic> order) {
  final orderType = (order['loai_don'] ?? order['loaiDon'] ?? '')
      .toString()
      .toUpperCase();
  final storedCarrier =
      (order['don_vi_van_chuyen'] ?? order['donViVanChuyen'] ?? '')
          .toString()
          .trim();
  final metadataCarrier = _metadataText(order, 'BH404_CARRIER');
  final carrierCode =
      (metadataCarrier?.isNotEmpty == true ? metadataCarrier! : storedCarrier)
          .toUpperCase();
  final isPickup = carrierCode == 'PICKUP';
  final isDelivery =
      orderType == 'GIAO_HANG' ||
      (orderType != 'TAI_QUAY' &&
          (storedCarrier.isNotEmpty || metadataCarrier != null));

  final metadataSubtotal = _metadataAmount(order, 'BH404_SUBTOTAL');
  final subtotal =
      metadataSubtotal ??
      _parseOrderAmount(order['tong_tien_hang'] ?? order['tongTienHang']) ??
      0;
  final metadataDiscount = _metadataAmount(order, 'BH404_DISCOUNT');
  final storedDiscount = _parseOrderAmount(
    order['tien_giam_gia'] ?? order['tienGiamGia'],
  );
  final discount =
      metadataDiscount ??
      (storedDiscount != null && storedDiscount > 0
          ? storedDiscount
          : _voucherReceipt(order)?.discount ?? storedDiscount ?? 0);

  final rawShippingFee = _parseOrderAmount(
    order['phi_giao_hang'] ?? order['phiGiaoHang'],
  );
  final metadataShippingFee = _metadataAmount(order, 'BH404_SHIPPING_FEE');
  final defaultCarrierFee = const {
    'PICKUP': 0,
    'NOI_BO': 20000,
    'GHN': 20000,
    'GHTK': 20000,
    'J_AND_T': 20000,
    'GRAB_EXPRESS': 20000,
  }[carrierCode];
  final hasExplicitZeroShipping = isPickup || orderType == 'TAI_QUAY';
  final shippingFee =
      metadataShippingFee != null &&
          (metadataShippingFee > 0 || hasExplicitZeroShipping)
      ? metadataShippingFee
      : rawShippingFee != null &&
            (rawShippingFee > 0 || hasExplicitZeroShipping)
      ? rawShippingFee
      : isDelivery
      ? defaultCarrierFee ?? 20000
      : metadataShippingFee ?? rawShippingFee ?? 0;
  final metadataShippingDiscount = _metadataAmount(
    order,
    'BH404_SHIPPING_DISCOUNT',
  );
  final shippingVoucherCode = _metadataText(order, 'BH404_SHIPPING_VOUCHER');
  final shippingDiscount = (metadataShippingDiscount ?? 0)
      .clamp(0, shippingFee)
      .toInt();

  final afterDiscount = subtotal > discount ? subtotal - discount : 0;
  final calculatedTotal =
      afterDiscount +
      (shippingFee - shippingDiscount).clamp(0, shippingFee).toInt();
  final metadataTotal = _metadataAmount(order, 'BH404_GRAND_TOTAL');
  final storedTotal = _parseOrderAmount(
    order['tong_thanh_toan'] ?? order['tongThanhToan'],
  );
  final grandTotal =
      metadataTotal ??
      (storedTotal == null
          ? calculatedTotal
          : isDelivery &&
                (rawShippingFee == null || rawShippingFee == 0) &&
                storedTotal < calculatedTotal
          ? calculatedTotal
          : storedTotal);

  return _OrderPriceSummary(
    subtotal: subtotal,
    discount: discount,
    shippingFee: shippingFee,
    shippingDiscount: shippingDiscount,
    shippingVoucherCode: shippingVoucherCode,
    grandTotal: grandTotal,
  );
}

Widget _buildOrderPriceBreakdown(
  Map<String, dynamic> order, {
  bool compact = false,
}) {
  final amounts = _orderPriceSummary(order);
  Widget row(String label, String value, {bool emphasize = false}) => Padding(
    padding: EdgeInsets.symmetric(vertical: compact ? 2 : 4),
    child: Row(
      children: [
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: compact ? 12 : 14,
              fontWeight: emphasize ? FontWeight.bold : FontWeight.normal,
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: compact
                ? 12
                : emphasize
                ? 16
                : 14,
            fontWeight: emphasize ? FontWeight.bold : FontWeight.normal,
            color:
                label.contains('Voucher') &&
                    ((label == 'Voucher giảm giá' && amounts.discount > 0) ||
                        (label.startsWith('Voucher phí vận chuyển') &&
                            amounts.shippingDiscount > 0))
                ? const Color(0xFF00897B)
                : null,
          ),
        ),
      ],
    ),
  );

  return Column(
    children: [
      row('Tạm tính', _formatVndValue(amounts.subtotal)),
      row('Voucher giảm giá', '-${_formatVndValue(amounts.discount)}'),
      row('Phí vận chuyển', _formatVndValue(amounts.shippingFee)),
      row(
        'Voucher phí vận chuyển${amounts.shippingVoucherCode == null ? '' : ' (${amounts.shippingVoucherCode})'}',
        '-${_formatVndValue(amounts.shippingDiscount)}',
      ),
      const Divider(height: 16),
      row(
        'Tổng thanh toán',
        _formatVndValue(amounts.grandTotal),
        emphasize: true,
      ),
    ],
  );
}

Widget _buildVoucherReceipt(
  Map<String, dynamic> order, {
  bool compact = false,
}) {
  final voucher = _voucherReceipt(order);
  if (voucher == null) return const SizedBox.shrink();
  return Container(
    margin: const EdgeInsets.symmetric(vertical: 5),
    padding: EdgeInsets.all(compact ? 8 : 12),
    decoration: BoxDecoration(
      color: const Color(0xFFFFF8E1),
      borderRadius: BorderRadius.circular(10),
      border: Border.all(color: const Color(0xFFFFB300)),
    ),
    child: Row(
      children: [
        const Icon(Icons.local_offer_outlined, color: Color(0xFFEF6C00)),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            '${_voucherName(voucher.code)} (${voucher.code}) · giảm ${voucher.rate}% tiền hàng',
            style: const TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
        Text(
          '-${_formatVndValue(voucher.discount)}',
          style: const TextStyle(
            color: Color(0xFF00897B),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}

Widget _buildShippingVoucherReceipt(
  Map<String, dynamic> order, {
  bool compact = false,
}) {
  final amounts = _orderPriceSummary(order);
  if (amounts.shippingDiscount <= 0) return const SizedBox.shrink();
  final code = amounts.shippingVoucherCode;
  return Padding(
    padding: EdgeInsets.symmetric(vertical: compact ? 3 : 5),
    child: Row(
      children: [
        const Icon(
          Icons.local_shipping_outlined,
          color: Color(0xFF00897B),
          size: 18,
        ),
        const SizedBox(width: 6),
        Expanded(
          child: Text(
            code == null ? 'Voucher phí vận chuyển' : 'Freeship $code',
            style: TextStyle(
              fontSize: compact ? 12 : 14,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Text(
          '-${_formatVndValue(amounts.shippingDiscount)}',
          style: const TextStyle(
            color: Color(0xFF00897B),
            fontWeight: FontWeight.bold,
          ),
        ),
      ],
    ),
  );
}

String _carrierCode(Map<String, dynamic> order) {
  final stored = (order['don_vi_van_chuyen'] ?? order['donViVanChuyen'] ?? '')
      .toString()
      .trim();
  final metadata = _metadataText(order, 'BH404_CARRIER')?.trim() ?? '';
  return (metadata.isNotEmpty
          ? metadata
          : stored.isNotEmpty
          ? stored
          : 'NOI_BO')
      .toUpperCase();
}

String _carrierName(String code, {String? savedName}) {
  final name = savedName?.trim();
  if (name != null && name.isNotEmpty) return name;
  const names = {
    'PICKUP': 'Lấy hàng chủ động',
    'NOI_BO': 'Tự giao nội bộ Bách Hóa 404',
    'GHN': 'GHN',
    'GHTK': 'GHTK',
    'J_AND_T': 'J&T Express',
    'GRAB_EXPRESS': 'GrabExpress',
  };
  return names[code] ?? code;
}

String _carrierBadge(String code) {
  const badges = {
    'PICKUP': 'Tự nhận · 0đ',
    'NOI_BO': 'Nội bộ 404',
    'GHN': 'Giao nhanh',
    'GHTK': 'Phổ biến',
    'J_AND_T': 'Giao tiết kiệm',
    'GRAB_EXPRESS': 'Siêu tốc',
  };
  return badges[code] ?? 'Đối tác giao hàng';
}

Widget _buildDeliveryInfoCard(
  Map<String, dynamic> order, {
  bool compact = false,
}) {
  final code = _carrierCode(order);
  final savedName = _metadataText(order, 'BH404_CARRIER_NAME');
  final color = switch (code) {
    'GHN' => const Color(0xFFD84315),
    'GHTK' => const Color(0xFF2E7D32),
    'J_AND_T' => const Color(0xFFC62828),
    'GRAB_EXPRESS' => const Color(0xFF2E7D32),
    _ => const Color(0xFF00897B),
  };
  final icon = switch (code) {
    'PICKUP' => Icons.store_mall_directory_outlined,
    'GHN' => Icons.local_shipping_outlined,
    'GHTK' => Icons.inventory_2_outlined,
    'J_AND_T' => Icons.delivery_dining_outlined,
    'GRAB_EXPRESS' => Icons.two_wheeler_outlined,
    _ => Icons.storefront_outlined,
  };
  final amounts = _orderPriceSummary(order);
  final netFee = (amounts.shippingFee - amounts.shippingDiscount)
      .clamp(0, amounts.shippingFee)
      .toInt();
  final fee = _formatVndValue(netFee);

  return Container(
    padding: EdgeInsets.all(compact ? 10 : 14),
    decoration: BoxDecoration(
      color: const Color(0xFFF0FAF8),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF00897B), width: 1.2),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: compact ? 38 : 44,
          height: compact ? 38 : 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      _carrierName(code, savedName: savedName),
                      style: const TextStyle(fontWeight: FontWeight.w700),
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 7,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: color.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _carrierBadge(code),
                      style: TextStyle(
                        color: color,
                        fontSize: 10,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                amounts.shippingDiscount > 0
                    ? 'Phí sau voucher: $fee (gốc ${_formatVndValue(amounts.shippingFee)})'
                    : 'Phí vận chuyển: $fee',
                style: TextStyle(fontSize: compact ? 11 : 13),
              ),
              const SizedBox(height: 3),
              _buildDeliveryScheduleInfo(order, compact: compact),
            ],
          ),
        ),
      ],
    ),
  );
}

Widget _buildPaymentInfoCard(
  Map<String, dynamic> order, {
  bool compact = false,
}) {
  final code = _paymentMethodCode(order);
  final locallyOtpVerified =
      code == 'BANK_QR' && _hasLocalOtpAwaitingReconciliation(order);
  final bankName =
      _metadataText(order, 'bankName') ??
      _metadataText(order, 'BH404_BANK_NAME') ??
      _metadataText(order, 'BH404_BANK_SOURCE');
  final bankLastFour =
      _metadataText(order, 'last4Account') ??
      _metadataText(order, 'BH404_LAST4_ACCOUNT') ??
      _metadataText(order, 'BH404_BANK_SOURCE_LAST4');
  final color = switch (code) {
    'COD' => const Color(0xFF2E7D32),
    'BANK' || 'BANK_QR' => const Color(0xFF1565C0),
    'MOMO' => const Color(0xFFD81B60),
    'ZALOPAY' => const Color(0xFF1976D2),
    'SHOPEEPAY' => const Color(0xFFEF6C00),
    'CARD' => const Color(0xFF5E35B1),
    _ => const Color(0xFF00897B),
  };
  final icon = switch (code) {
    'COD' => Icons.payments_outlined,
    'BANK' || 'BANK_QR' => Icons.account_balance_outlined,
    'MOMO' => Icons.account_balance_wallet_outlined,
    'ZALOPAY' || 'WALLET' => Icons.wallet_outlined,
    'SHOPEEPAY' => Icons.shopping_bag_outlined,
    'CARD' => Icons.credit_card_outlined,
    _ => Icons.payment_outlined,
  };
  final badge = switch (code) {
    'COD' => 'Khuyên dùng',
    'BANK_QR' || 'MOMO' || 'ZALOPAY' || 'SHOPEEPAY' => 'Phổ biến',
    _ => null,
  };

  return Container(
    padding: EdgeInsets.all(compact ? 10 : 14),
    decoration: BoxDecoration(
      color: const Color(0xFFF0FAF8),
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: const Color(0xFF00897B), width: 1.2),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: compact ? 38 : 44,
          height: compact ? 38 : 44,
          decoration: BoxDecoration(
            color: color.withValues(alpha: 0.12),
            shape: BoxShape.circle,
          ),
          child: Icon(icon, color: color),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      'Phương thức thanh toán',
                      style: TextStyle(
                        fontSize: compact ? 12 : 13,
                        color: Colors.black54,
                      ),
                    ),
                  ),
                  if (badge != null)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 3,
                      ),
                      decoration: BoxDecoration(
                        color: color.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        badge,
                        style: TextStyle(
                          color: color,
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 3),
              Text(
                _paymentMethodLabel(order),
                style: const TextStyle(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 5),
              Row(
                children: [
                  Icon(
                    Icons.circle,
                    size: 9,
                    color: _paymentStatusLabel(order) == 'Đã thanh toán'
                        ? const Color(0xFF2E7D32)
                        : const Color(0xFFEF6C00),
                  ),
                  const SizedBox(width: 5),
                  Expanded(
                    child: Text(
                      'Trạng thái thanh toán: ${_paymentStatusLabel(order)}',
                      style: TextStyle(fontSize: compact ? 11 : 13),
                    ),
                  ),
                ],
              ),
              if (locallyOtpVerified) ...[
                const SizedBox(height: 7),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 7,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2F1),
                    borderRadius: BorderRadius.circular(9),
                    border: Border.all(color: const Color(0xFF80CBC4)),
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: Color(0xFF00897B),
                        size: 17,
                      ),
                      const SizedBox(width: 6),
                      Expanded(
                        child: Text(
                          'Đã xác nhận OTP · Chờ đối soát ngân hàng',
                          style: TextStyle(
                            color: const Color(0xFF00695C),
                            fontSize: compact ? 11 : 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                if (bankName != null || bankLastFour != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                      'Tài khoản nguồn: '
                      '${bankName ?? 'Ngân hàng'}'
                      '${bankLastFour == null ? '' : ' (*$bankLastFour)'}',
                      style: TextStyle(fontSize: compact ? 11 : 12),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    ),
  );
}

class OrderListScreen extends StatefulWidget {
  final int userId;
  final OrderService? orderService;
  final CartController? cartController;
  final CatalogService? catalogService;
  final VoidCallback? onGoToCart;
  final String initialFilter;
  final int refreshKey;

  const OrderListScreen({
    super.key,
    required this.userId,
    this.orderService,
    this.cartController,
    this.catalogService,
    this.onGoToCart,
    this.initialFilter = 'all',
    this.refreshKey = 0,
  });

  @override
  State<OrderListScreen> createState() => _OrderListScreenState();
}

class _OrderListScreenState extends State<OrderListScreen>
    with SingleTickerProviderStateMixin {
  static const _filterKeys = [
    'all',
    'pending',
    'preparing',
    'delivering',
    'review',
    'cancelled',
  ];
  static const _filterLabels = [
    'Tất cả',
    'Chờ xác nhận',
    'Chờ lấy hàng',
    'Chờ giao hàng',
    'Đánh giá',
    'Đã hủy',
  ];

  late final OrderService _orderService;
  final ReviewStorageService _reviewStorage = ReviewStorageService();
  late final TabController _tabController;
  late final CartController _recommendationCartController;
  bool _ownsRecommendationCartController = false;
  List<Map<String, dynamic>> _orders = const [];
  bool _isLoading = true;
  String? _errorMessage;
  String? _reviewError;
  List<Map<String, dynamic>> _reviews = const [];

  int _indexForFilter(String key) {
    final index = _filterKeys.indexOf(key);
    return index < 0 ? 0 : index;
  }

  @override
  void initState() {
    super.initState();
    _orderService = widget.orderService ?? OrderService();
    _recommendationCartController = widget.cartController ?? CartController();
    _ownsRecommendationCartController = widget.cartController == null;
    _tabController = TabController(
      length: _filterKeys.length,
      vsync: this,
      initialIndex: _indexForFilter(widget.initialFilter),
    );
    _loadOrders();
  }

  @override
  void didUpdateWidget(covariant OrderListScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialFilter != widget.initialFilter) {
      _tabController.animateTo(_indexForFilter(widget.initialFilter));
    }
    if (oldWidget.refreshKey != widget.refreshKey) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _loadOrders();
      });
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    if (_ownsRecommendationCartController) {
      _recommendationCartController.dispose();
    }
    super.dispose();
  }

  Future<void> _loadOrders() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
      _reviewError = null;
    });
    try {
      final data = await _orderService.getOrders();
      if (!mounted) return;
      final list = _extractOrderList(data);
      List<Map<String, dynamic>> reviews = const [];
      String? reviewError;
      try {
        reviews = await _reviewStorage.getReviews(widget.userId);
      } catch (error) {
        reviewError = 'Không đọc được đánh giá đã lưu: $error';
      }
      if (!mounted) return;
      setState(() {
        _orders = list;
        _reviews = reviews;
        _reviewError = reviewError;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không tải được danh sách đơn hàng.';
        _isLoading = false;
      });
    }
  }

  List<Map<String, dynamic>> _extractOrderList(dynamic data) {
    dynamic raw = data;
    if (data is Map<String, dynamic>) {
      raw =
          data['data'] ??
          data['items'] ??
          data['donHang'] ??
          data['don_hang'] ??
          const [];
    }
    if (raw is! List) return const [];
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  int _orderId(Map<String, dynamic> order) {
    final v = order['id'];
    return v is int ? v : int.tryParse(v?.toString() ?? '') ?? 0;
  }

  String _statusLabel(String status) {
    return orderStatusLabel(status);
  }

  Future<void> _openDetail(Map<String, dynamic> order) async {
    final id = _orderId(order);
    if (id <= 0) return;

    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => OrderDetailScreen(
          orderId: id,
          orderService: _orderService,
          cartController: _recommendationCartController,
          catalogService: widget.catalogService ?? CatalogService(),
          onGoToCart: widget.onGoToCart,
        ),
      ),
    );
    if (mounted) {
      _loadOrders();
    }
  }

  Future<String?> _askCancelReason(String title) async {
    return _showCancellationReasonDialog(context, title);
  }

  Future<void> _confirmCancel(Map<String, dynamic> order) async {
    final id = _orderId(order);
    if (id <= 0) return;

    final reason = await _askCancelReason('Lý do hủy đơn');
    if (reason == null) return;

    try {
      await _orderService.cancelOrder(id, reason: reason);
      _sessionCancelReasons[id] = reason;
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã gửi yêu cầu hủy đơn.')));
      await _loadOrders();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể hủy đơn hàng lúc này.')),
      );
    }
  }

  Future<void> _reorderItems(List<Map<String, dynamic>> items) async {
    final cart = widget.cartController ?? _recommendationCartController;
    final catalog = widget.catalogService ?? CatalogService();

    var addedCount = 0;
    var unavailableCount = 0;
    String? loadError;
    for (final item in items) {
      final rawId = item['san_pham_id'] ?? item['sanPhamId'];
      final productId = rawId is int
          ? rawId
          : int.tryParse(rawId?.toString() ?? '') ?? 0;
      final rawQuantity = item['so_luong'] ?? item['soLuong'];
      final quantity = rawQuantity is int
          ? rawQuantity
          : int.tryParse(rawQuantity?.toString() ?? '') ?? 0;
      if (productId <= 0 || quantity <= 0) continue;

      try {
        final product = await catalog.getProductDetail(productId);
        final isAvailable =
            (product.trangThai ?? 'DANG_BAN').toUpperCase() == 'DANG_BAN' &&
            (product.tinhTrangTon ?? '').toUpperCase() != 'HET_HANG';
        if (isAvailable) {
          cart.addProduct(product, quantity: quantity);
          addedCount++;
        } else {
          unavailableCount++;
        }
      } on ApiException catch (e) {
        unavailableCount++;
        loadError ??= e.message;
      } catch (e) {
        unavailableCount++;
        loadError ??= e.toString();
      }
    }

    if (!mounted) return;
    if (addedCount == 0) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Không có món nào còn bán để mua lại.'
            '${loadError == null ? '' : ' $loadError'}',
          ),
        ),
      );
      return;
    }
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          'Đã thêm $addedCount món vào giỏ hàng.'
          '${unavailableCount > 0 ? ' Bỏ qua $unavailableCount món không còn bán.' : ''}'
          '${loadError == null ? '' : ' $loadError'}',
        ),
      ),
    );
    widget.onGoToCart?.call();
  }

  Future<void> _reorderOrder(Map<String, dynamic> order) async {
    final id = _orderId(order);
    if (id <= 0) return;
    try {
      final data = await _orderService.getOrderDetail(id);
      if (!mounted) return;
      if (data is! Map<String, dynamic>) {
        throw const FormatException('Chi tiết đơn hàng không hợp lệ.');
      }
      final orderData =
          data['donHang'] ?? data['don_hang'] ?? data['data'] ?? data;
      final rawItems =
          data['chiTiet'] ??
          data['chi_tiet'] ??
          (orderData is Map<String, dynamic>
              ? orderData['chiTiet'] ?? orderData['chi_tiet']
              : null);
      if (rawItems is! List) {
        throw const FormatException('Đơn hàng không có danh sách món.');
      }
      await _reorderItems(
        rawItems.whereType<Map<String, dynamic>>().toList(),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thể tải món cũ: $e')));
    }
  }

  List<Map<String, dynamic>> _ordersForFilter(String filter) {
    return _orders.where((order) {
      final stage = orderStatusStage(
        order['trang_thai'] ?? order['trangThai'] ?? order['status'],
      );
      switch (filter) {
        case 'pending':
          return stage == OrderStatusStage.pending;
        case 'preparing':
          return stage == OrderStatusStage.preparing;
        case 'delivering':
          return stage == OrderStatusStage.delivering;
        case 'review':
          return stage == OrderStatusStage.delivered &&
              _hasPendingReview(order);
        case 'cancelled':
          return stage == OrderStatusStage.cancelled;
        default:
          return true;
      }
    }).toList();
  }

  bool _hasPendingReview(Map<String, dynamic> order) {
    final orderId = _orderId(order);
    if (orderId <= 0) return false;
    final savedKeys = _reviews
        .map((review) => review['reviewKey']?.toString() ?? '')
        .toSet();
    final rawItems = order['chi_tiet'] ?? order['chiTiet'];
    if (rawItems is! List) {
      return !savedKeys.any((key) => key.startsWith('$orderId:'));
    }

    for (var index = 0; index < rawItems.length; index++) {
      final item = rawItems[index];
      if (item is! Map<String, dynamic>) continue;
      if (orderStatusStage(item['trang_thai'] ?? item['trangThai']) ==
          OrderStatusStage.cancelled) {
        continue;
      }
      final lineId =
          int.tryParse((item['id'] ?? item['chi_tiet_id'] ?? '').toString()) ??
          0;
      final productId =
          int.tryParse(
            (item['san_pham_id'] ?? item['sanPhamId'] ?? '').toString(),
          ) ??
          0;
      final rowKey = lineId > 0 ? '$lineId' : 'p${productId}_$index';
      if (!savedKeys.contains('$orderId:$rowKey')) return true;
    }
    return false;
  }

  Future<void> _saveReviewPayload(
    Map<String, dynamic> order,
    Map<String, dynamic> payload,
  ) async {
    final orderId = _orderId(order);
    if (orderId <= 0) return;

    final rawItems = order['chi_tiet'] ?? order['chiTiet'];
    final reviewsToSave = <Map<String, dynamic>>[];

    if (rawItems is List<dynamic> && rawItems.isNotEmpty) {
      for (var index = 0; index < rawItems.length; index++) {
        final item = rawItems[index];
        if (item is! Map<String, dynamic>) continue;
        if (orderStatusStage(item['trang_thai'] ?? item['trangThai']) ==
            OrderStatusStage.cancelled) {
          continue;
        }
        final lineId =
            int.tryParse(
              (item['id'] ?? item['chi_tiet_id'] ?? '').toString(),
            ) ??
            0;
        final productId =
            int.tryParse(
              (item['san_pham_id'] ?? item['sanPhamId'] ?? '').toString(),
            ) ??
            0;
        final rowKey = lineId > 0 ? '$lineId' : 'p${productId}_$index';
        reviewsToSave.add({
          ...payload,
          'orderId': orderId,
          'order_id': orderId,
          'reviewKey': '$orderId:$rowKey',
          'productId': productId,
        });
      }
    }

    if (reviewsToSave.isEmpty) {
      reviewsToSave.add({
        ...payload,
        'orderId': orderId,
        'order_id': orderId,
        'reviewKey': '$orderId:order',
      });
    }

    for (final entry in reviewsToSave) {
      await _reviewStorage.saveReview(widget.userId, entry);
    }

    if (!mounted) return;
    final updatedReviews = await _reviewStorage.getReviews(widget.userId);
    if (!mounted) return;
    setState(() {
      _reviews = updatedReviews;
      order['isReviewed'] = true;
      order['hasReview'] = true;
    });
  }

  List<Map<String, dynamic>> _orderItems(Map<String, dynamic> order) {
    final rawItems = order['chi_tiet'] ?? order['chiTiet'];
    if (rawItems is! List) return const [];
    return rawItems.whereType<Map<String, dynamic>>().toList();
  }

  Widget _buildOrderProgress(String status, {bool compact = false}) {
    return _orderProgressWidget(status, compact: compact);
  }

  Widget _buildOrderItemPreview(
    Map<String, dynamic> item, {
    bool compact = false,
  }) {
    final image = item['hinh_anh'] ?? item['hinhAnh'] ?? item['hinh_anh_url'];
    final name = (item['ten_san_pham'] ?? item['tenSanPham'] ?? 'Sản phẩm')
        .toString();
    final quantity = item['so_luong'] ?? item['soLuong'] ?? 0;
    final price =
        item['don_gia_ban'] ??
        item['donGiaBan'] ??
        item['gia_ban'] ??
        item['giaBan'] ??
        0;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: compact ? 3 : 5),
      child: Row(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: ProductNetworkImage(
              imageUrl: image?.toString(),
              width: compact ? 40 : 52,
              height: compact ? 40 : 52,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              name,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: compact ? 12 : 14),
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text('x$quantity', style: TextStyle(fontSize: compact ? 11 : 12)),
              Text(
                'Đơn giá ${_formatVndValue(price)}',
                style: TextStyle(
                  fontSize: compact ? 11 : 13,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildOrderList(String filter) {
    final orders = _ordersForFilter(filter);
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (filter == 'review' && _reviewError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_reviewError!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadOrders,
                child: const Text('Thử tải lại'),
              ),
            ],
          ),
        ),
      );
    }

    if (_errorMessage != null && _orders.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: _loadOrders,
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    if (orders.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadOrders,
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.all(14),
          children: [
            const SizedBox(height: 36),
            Center(
              child: Column(
                children: [
                  const Icon(
                    Icons.receipt_long_outlined,
                    size: 42,
                    color: Color(0xFF00897B),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    _orders.isEmpty && filter == 'all'
                        ? 'Bạn chưa có đơn hàng nào.'
                        : 'Không có đơn hàng ở trạng thái này.',
                    textAlign: TextAlign.center,
                  ),
                ],
              ),
            ),
            ProductRecommendationGrid(
              catalogService: widget.catalogService ?? CatalogService(),
              cartController: _recommendationCartController,
              userId: widget.userId.toString(),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadOrders,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.all(12),
        itemCount: orders.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final order = orders[index];
          final code =
              (order['ma_don_hang'] ??
                      order['ma_don'] ??
                      order['maDon'] ??
                      '#${_orderId(order)}')
                  .toString();
          final status =
              (order['trang_thai'] ??
                      order['trangThai'] ??
                      order['status'] ??
                      '')
                  .toString();
          final statusStage = orderStatusStage(status);
          final isPickup = _carrierCode(order) == 'PICKUP';
          final createdAt =
              (order['ngay_dat'] ??
                      order['created_at'] ??
                      order['createdAt'] ??
                      '')
                  .toString();
          final formattedCreatedAt = formatOrderDateTime(createdAt);
          final total = _orderPriceSummary(order).grandTotal;
          final receiver = (order['nguoi_nhan'] ?? order['nguoiNhan'] ?? '')
              .toString();
          final phone =
              (order['so_dien_thoai_nhan'] ?? order['soDienThoaiNhan'] ?? '')
                  .toString();
          final address = (order['dia_chi_giao'] ?? order['diaChiGiao'] ?? '')
              .toString();
          final summaryLines = <String>[
            if (formattedCreatedAt.isNotEmpty) formattedCreatedAt,
            if (receiver.isNotEmpty || phone.isNotEmpty)
              'Người nhận: $receiver${phone.isEmpty ? '' : ' · $phone'}',
            if (address.isNotEmpty)
              '${isPickup ? 'Địa chỉ liên hệ' : 'Địa chỉ'}: $address',
          ];
          final canCancel = statusStage == OrderStatusStage.pending;
          final canReorder =
              statusStage == OrderStatusStage.cancelled ||
              statusStage == OrderStatusStage.delivered;
          final isDelivered = statusStage == OrderStatusStage.delivered;
          final items = _orderItems(order);

          return Card(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  InkWell(
                    onTap: () => _openDetail(order),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                '$code · ${_statusLabel(status)}',
                                style: const TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const Icon(Icons.chevron_right),
                          ],
                        ),
                        const SizedBox(height: 6),
                        if (statusStage == OrderStatusStage.delivering &&
                            !isPickup)
                          _ShipperCard(order: order, compact: true),
                        _buildOrderProgress(status, compact: true),
                        if (statusStage == OrderStatusStage.delivering &&
                            !isPickup)
                          _buildDeliveryRouteTimeline(order, compact: true),
                        const SizedBox(height: 6),
                        ...summaryLines.map(Text.new),
                        if (items.isNotEmpty) ...[
                          const Divider(height: 16),
                          ...items.map(
                            (item) =>
                                _buildOrderItemPreview(item, compact: true),
                          ),
                        ],
                        _buildDeliveryInfoCard(order, compact: true),
                        if (_voucherReceipt(order) != null)
                          _buildVoucherReceipt(order, compact: true),
                        _buildShippingVoucherReceipt(order, compact: true),
                        const SizedBox(height: 6),
                        Text('Tổng: ${_formatVndValue(total)}'),
                        const SizedBox(height: 8),
                        _buildPaymentInfoCard(order, compact: true),
                      ],
                    ),
                  ),
                  if (canCancel || canReorder || isDelivered) ...[
                    const SizedBox(height: 10),
                    Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 6,
                      children: [
                        if (canCancel)
                          TextButton(
                            onPressed: () => _confirmCancel(order),
                            child: const Text('Hủy'),
                          ),
                        if (isDelivered)
                          OrderReviewActionButton(
                            order: {
                              ...order,
                              'status': 'delivered',
                              'code': code,
                              'items': items,
                            },
                            reviews: _reviews,
                            compact: true,
                            onSubmitReview: (payload) =>
                                _saveReviewPayload(order, payload),
                            onReviewSaved: (_) => _loadOrders(),
                          ),
                        if (canReorder)
                          TextButton.icon(
                            onPressed: () => _reorderOrder(order),
                            icon: const Icon(Icons.replay),
                            label: const Text('Mua lại'),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Material(
          color: Colors.white,
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: const Color(0xFF00897B),
            unselectedLabelColor: Colors.black54,
            indicatorColor: const Color(0xFF00897B),
            tabs: [for (final label in _filterLabels) Tab(text: label)],
          ),
        ),
        Expanded(
          child: TabBarView(
            controller: _tabController,
            children: [
              for (final filter in _filterKeys) _buildOrderList(filter),
            ],
          ),
        ),
      ],
    );
  }
}

class OrderDetailScreen extends StatefulWidget {
  final int orderId;
  final OrderService orderService;
  final CartController? cartController;
  final CatalogService? catalogService;
  final VoidCallback? onGoToCart;

  const OrderDetailScreen({
    super.key,
    required this.orderId,
    required this.orderService,
    this.cartController,
    this.catalogService,
    this.onGoToCart,
  });

  @override
  State<OrderDetailScreen> createState() => _OrderDetailScreenState();
}

class _OrderDetailScreenState extends State<OrderDetailScreen> {
  Map<String, dynamic>? _order;
  List<Map<String, dynamic>> _items = const [];
  List<Map<String, dynamic>> _history = const [];
  bool _isLoading = true;
  bool _isCancelling = false;
  bool _isRescheduling = false;
  bool _isReordering = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await widget.orderService.getOrderDetail(widget.orderId);
      if (!mounted) return;
      Map<String, dynamic>? orderMap;
      List<Map<String, dynamic>> detailItems = const [];
      List<Map<String, dynamic>> history = const [];

      if (data is Map<String, dynamic>) {
        final rawOrder =
            data['donHang'] ?? data['don_hang'] ?? data['data'] ?? data;
        if (rawOrder is Map<String, dynamic>) {
          orderMap = rawOrder;
        }
        final rawItems =
            data['chiTiet'] ??
            data['chi_tiet'] ??
            orderMap?['chiTiet'] ??
            const [];
        if (rawItems is List<dynamic>) {
          detailItems = rawItems.whereType<Map<String, dynamic>>().toList();
        }
        final rawHistory = data['lichSu'] ?? data['lich_su'] ?? const [];
        if (rawHistory is List<dynamic>) {
          history = rawHistory.whereType<Map<String, dynamic>>().toList();
        }
      }

      setState(() {
        _order = orderMap;
        _items = detailItems;
        _history = history;
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không tải được chi tiết đơn hàng.';
        _isLoading = false;
      });
    }
  }

  Future<void> _cancelOrder() async {
    final reason = await _showCancellationReasonDialog(
      context,
      'Lý do hủy đơn',
    );
    if (reason == null) return;

    setState(() => _isCancelling = true);
    try {
      await widget.orderService.cancelOrder(widget.orderId, reason: reason);
      _sessionCancelReasons[widget.orderId] = reason;
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Đã hủy đơn hàng.')));
      await _loadDetail();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thể hủy đơn: $e')));
    } finally {
      if (mounted) {
        setState(() => _isCancelling = false);
      }
    }
  }

  int _itemId(Map<String, dynamic> item) {
    final value = item['id'];
    return value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;
  }

  Future<void> _cancelItem(Map<String, dynamic> item) async {
    final itemId = _itemId(item);
    if (itemId <= 0) return;
    final reason = await _showCancellationReasonDialog(
      context,
      'Lý do hủy món',
    );
    if (reason == null) return;

    setState(() => _isCancelling = true);
    try {
      await widget.orderService.cancelOrderItem(
        widget.orderId,
        itemId,
        reason: reason,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Đã gửi yêu cầu hủy món.')));
      await _loadDetail();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Không thể hủy món: $e')));
    } finally {
      if (mounted) setState(() => _isCancelling = false);
    }
  }

  Future<void> _reschedule({bool reportBusy = false}) async {
    final order = _order;
    if (order == null || _isRescheduling) return;
    final today = DateUtils.dateOnly(DateTime.now());
    final currentDate =
        DateTime.tryParse((order['ngay_giao_du_kien'] ?? '').toString()) ??
        today;
    final selectedDate = await showDatePicker(
      context: context,
      initialDate: currentDate.isBefore(today) ? today : currentDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
      helpText: reportBusy ? 'Chọn ngày giao lại' : 'Chọn ngày giao mới',
    );
    if (selectedDate == null || !mounted) return;

    const timeSlots = [
      'Buổi sáng (08:00 - 11:00)',
      'Buổi trưa (11:00 - 14:00)',
      'Buổi chiều (14:00 - 17:00)',
      'Buổi tối (18:00 - 20:30)',
    ];
    final selectedSlot = await showDialog<String>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: const Text('Chọn khung giờ giao'),
        children: timeSlots
            .map(
              (slot) => SimpleDialogOption(
                onPressed: () => Navigator.pop(ctx, slot),
                child: Text(slot),
              ),
            )
            .toList(),
      ),
    );
    if (selectedSlot == null || !mounted) return;

    setState(() => _isRescheduling = true);
    try {
      await widget.orderService.rescheduleOrder(
        orderId: widget.orderId,
        deliveryDate: selectedDate,
        timeSlot: selectedSlot,
        note: reportBusy
            ? 'Khách báo bận, xin giao lại vào khung giờ đã chọn'
            : 'Khách yêu cầu đổi khung giờ giao',
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            reportBusy
                ? 'Đã lưu yêu cầu báo bận và lịch giao lại.'
                : 'Đã lưu lịch giao mới cho cửa hàng.',
          ),
        ),
      );
      await _loadDetail();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) setState(() => _isRescheduling = false);
    }
  }

  Future<void> _reorder() async {
    final cart = widget.cartController;
    final catalog = widget.catalogService;
    if (cart == null || catalog == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không mở được giỏ hàng để mua lại.')),
      );
      return;
    }
    setState(() => _isReordering = true);
    var addedCount = 0;
    var unavailableCount = 0;
    String? loadError;
    try {
      for (final item in _items) {
        final rawId = item['san_pham_id'] ?? item['sanPhamId'];
        final productId = rawId is int
            ? rawId
            : int.tryParse(rawId?.toString() ?? '') ?? 0;
        final rawQuantity = item['so_luong'] ?? item['soLuong'];
        final quantity = rawQuantity is int
            ? rawQuantity
            : int.tryParse(rawQuantity?.toString() ?? '') ?? 0;
        if (productId <= 0 || quantity <= 0) continue;

        try {
          final product = await catalog.getProductDetail(productId);
          final isAvailable =
              (product.trangThai ?? 'DANG_BAN').toUpperCase() == 'DANG_BAN' &&
              (product.tinhTrangTon ?? '').toUpperCase() != 'HET_HANG';
          if (isAvailable) {
            cart.addProduct(product, quantity: quantity);
            addedCount++;
          } else {
            unavailableCount++;
          }
        } on ApiException catch (e) {
          unavailableCount++;
          loadError ??= e.message;
        } catch (e) {
          unavailableCount++;
          loadError ??= e.toString();
        }
      }
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            addedCount == 0
                ? 'Không có món nào còn bán để mua lại.'
                      '${loadError == null ? '' : ' $loadError'}'
                : 'Đã thêm $addedCount món vào giỏ hàng.'
                      '${unavailableCount > 0 ? ' Bỏ qua $unavailableCount món không còn bán.' : ''}'
                      '${loadError == null ? '' : ' $loadError'}',
          ),
        ),
      );
      if (addedCount > 0 && widget.onGoToCart != null) {
        final navigateToCart = widget.onGoToCart!;
        Navigator.of(context).pop();
        navigateToCart();
      }
    } finally {
      if (mounted) setState(() => _isReordering = false);
    }
  }

  Future<void> _openReviewFromDetail() async {
    final order = _order;
    if (order == null) return;
    final code =
        (order['ma_don_hang'] ??
                order['ma_don'] ??
                order['maDon'] ??
                '#${widget.orderId}')
            .toString();
    final mappedItems = _items
        .map(
          (row) => <String, dynamic>{
            'name': (row['ten_san_pham'] ?? row['tenSanPham'] ?? 'Sản phẩm')
                .toString(),
            'quantity': row['so_luong'] ?? row['soLuong'] ?? 1,
          },
        )
        .toList();

    await Navigator.of(context).push<Map<String, dynamic>>(
      MaterialPageRoute(
        builder: (_) => OrderReviewScreen(
          order: {
            ...order,
            'id': widget.orderId,
            'code': code,
            'items': mappedItems,
          },
        ),
      ),
    );
    if (mounted) {
      await _loadDetail();
    }
  }

  String _formatDateTime(dynamic value) {
    final formatted = formatOrderDateTime(value?.toString());
    return formatted.isEmpty ? (value?.toString() ?? '') : formatted;
  }

  Widget _buildOrderProgress(String status, {bool compact = false}) =>
      _orderProgressWidget(status, compact: compact);

  Widget _buildTracking(String status) {
    if (orderStatusStage(status) == OrderStatusStage.cancelled) {
      final orderMap = _order ?? const <String, dynamic>{};
      final reason = (_sessionCancelReasons[widget.orderId] ??
              orderMap['ly_do_huy'] ??
              orderMap['lyDoHuy'] ??
              orderMap['ly_do'] ??
              orderMap['cancel_reason'] ??
              orderMap['cancelReason'] ??
              _metadataText(orderMap, 'CANCEL_REASON') ??
              '')
          .toString()
          .trim();
      return Card(
        color: Theme.of(context).colorScheme.errorContainer,
        child: ListTile(
          leading: Icon(
            Icons.cancel_outlined,
            color: Theme.of(context).colorScheme.error,
          ),
          title: const Text('Đã hủy'),
          subtitle: Text(
            reason.isEmpty
                ? 'Đơn hàng đã được hủy.'
                : 'Đơn hàng đã được hủy.\nLý do: $reason',
          ),
        ),
      );
    }
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Tiến trình đơn hàng',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            _buildOrderProgress(status),
            if (_history.isNotEmpty) ...[
              const Divider(height: 24),
              for (final event in _history)
                if ((event['thoi_diem'] ?? '').toString().isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 2),
                    child: Text(
                      '${orderStatusLabel(event['trang_thai'])} · '
                      '${_formatDateTime(event['thoi_diem'])}',
                      style: Theme.of(context).textTheme.bodySmall,
                    ),
                  ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final status =
        (_order?['trang_thai'] ??
                _order?['trangThai'] ??
                _order?['status'] ??
                '')
            .toString();
    final statusStage = orderStatusStage(status);
    final canCancel = statusStage == OrderStatusStage.pending;
    final isCancelled = statusStage == OrderStatusStage.cancelled;
    final isDelivered = statusStage == OrderStatusStage.delivered;
    final isPickup = _carrierCode(_order ?? const {}) == 'PICKUP';
    final isDelivering =
        statusStage == OrderStatusStage.delivering && !isPickup;
    final receiverName = (_order?['nguoi_nhan'] ?? _order?['nguoiNhan'] ?? '')
        .toString();
    final receiverPhone =
        (_order?['so_dien_thoai_nhan'] ?? _order?['soDienThoaiNhan'] ?? '')
            .toString();
    final receiverAddress =
        (_order?['dia_chi_giao'] ?? _order?['diaChiGiao'] ?? '').toString();

    return Scaffold(
      appBar: AppBar(
        title: Text('Đơn #${widget.orderId}'),
        actions: [
          IconButton(
            onPressed: _isLoading ? null : _loadDetail,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_errorMessage!),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _loadDetail,
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadDetail,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  if (isDelivering) _ShipperCard(order: _order ?? const {}),
                  if (isDelivering)
                    _buildDeliveryRouteTimeline(_order ?? const {}),
                  _buildTracking(status),
                  const SizedBox(height: 12),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('Người nhận: $receiverName'),
                          const SizedBox(height: 4),
                          Text('Số điện thoại: $receiverPhone'),
                          const SizedBox(height: 4),
                          Text(
                            '${isPickup ? 'Địa chỉ liên hệ' : 'Địa chỉ giao hàng'}: $receiverAddress',
                          ),
                          const SizedBox(height: 4),
                          _buildVoucherReceipt(_order ?? const {}),
                          _buildShippingVoucherReceipt(_order ?? const {}),
                          _buildPaymentInfoCard(_order ?? const {}),
                          const SizedBox(height: 4),
                          _buildDeliveryInfoCard(_order ?? const {}),
                          const Divider(height: 24),
                          _buildOrderPriceBreakdown(_order ?? const {}),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 24),
                  const Text(
                    'Danh sách sản phẩm',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  if (_items.isEmpty)
                    const Text('Không có dữ liệu chi tiết mặt hàng.')
                  else
                    ..._items.map((row) {
                      final name =
                          (row['ten_san_pham'] ??
                                  row['tenSanPham'] ??
                                  'Sản phẩm')
                              .toString();
                      final qty = row['so_luong'] ?? row['soLuong'] ?? 0;
                      final price =
                          row['don_gia_ban'] ??
                          row['donGiaBan'] ??
                          row['gia_ban'] ??
                          0;
                      final image =
                          row['hinh_anh'] ??
                          row['hinh_anh_url'] ??
                          row['hinhAnh'] ??
                          row['hinhAnhUrl'];
                      final isItemCancelled =
                          (row['trang_thai'] ?? '').toString() == 'DA_HUY';
                      return Card(
                        child: Column(
                          children: [
                            ListTile(
                              leading: ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: ProductNetworkImage(
                                  imageUrl: image?.toString(),
                                  width: 52,
                                  height: 52,
                                ),
                              ),
                              title: Text(
                                name,
                                style: TextStyle(
                                  decoration: isItemCancelled
                                      ? TextDecoration.lineThrough
                                      : null,
                                ),
                              ),
                              subtitle: Text(
                                'Số lượng: $qty · Đơn giá: ${_formatVndValue(price)}'
                                '${isItemCancelled ? ' · Đã hủy: ${row['ly_do_huy'] ?? ''}' : ''}',
                              ),
                            ),
                            if (canCancel && !isItemCancelled)
                              Align(
                                alignment: Alignment.centerRight,
                                child: TextButton(
                                  onPressed: _isCancelling
                                      ? null
                                      : () => _cancelItem(row),
                                  child: const Text('Hủy món'),
                                ),
                              ),
                          ],
                        ),
                      );
                    }),
                  if (canCancel) ...[
                    const SizedBox(height: 24),
                    FilledButton(
                      onPressed: _isCancelling ? null : _cancelOrder,
                      child: _isCancelling
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Hủy đơn hàng'),
                    ),
                  ],
                  if (isDelivered) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _openReviewFromDetail,
                      icon: const Icon(Icons.star_rate_rounded),
                      label: const Text('Đánh giá đơn hàng'),
                    ),
                  ],
                  if (isCancelled) ...[
                    const SizedBox(height: 12),
                    FilledButton.icon(
                      onPressed: _isReordering ? null : _reorder,
                      icon: const Icon(Icons.replay),
                      label: Text(
                        _isReordering ? 'Đang thêm món...' : 'Mua lại',
                      ),
                    ),
                  ],
                  if (statusStage == OrderStatusStage.preparing ||
                      isDelivering) ...[
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _isRescheduling ? null : () => _reschedule(),
                      icon: const Icon(Icons.event_repeat),
                      label: const Text('Đổi ngày/khung giờ giao'),
                    ),
                  ],
                  if (isDelivering) ...[
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: _isRescheduling
                          ? null
                          : () => _reschedule(reportBusy: true),
                      icon: const Icon(Icons.schedule),
                      label: const Text('Báo bận / hẹn giao lại'),
                    ),
                  ],
                ],
              ),
            ),
    );
  }
}
