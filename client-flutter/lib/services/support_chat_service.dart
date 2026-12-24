import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

import '../models/member_tier.dart';
import '../models/order_status.dart';

enum SupportChatActionType {
  viewOrders,
  openCart,
  openSecurity,
  copyAdminReport,
}

class SupportChatAction {
  final String label;
  final SupportChatActionType type;

  const SupportChatAction({required this.label, required this.type});

  Map<String, dynamic> toJson() => {'label': label, 'type': type.name};

  factory SupportChatAction.fromJson(Map<String, dynamic> json) {
    final typeName = json['type']?.toString();
    final type = SupportChatActionType.values.firstWhere(
      (value) => value.name == typeName,
      orElse: () => SupportChatActionType.openCart,
    );
    return SupportChatAction(
      label: (json['label'] ?? '').toString(),
      type: type,
    );
  }
}

class SupportChatMessage {
  final bool isUser;
  final String text;
  final String? cardTitle;
  final List<String> cardLines;
  final List<SupportChatAction> actions;

  const SupportChatMessage({
    required this.isUser,
    required this.text,
    this.cardTitle,
    this.cardLines = const [],
    this.actions = const [],
  });

  Map<String, dynamic> toJson() => {
    'isUser': isUser,
    'text': text,
    if (cardTitle != null) 'cardTitle': cardTitle,
    'cardLines': cardLines,
    'actions': actions.map((action) => action.toJson()).toList(),
  };

  factory SupportChatMessage.fromJson(Map<String, dynamic> json) {
    final rawLines = json['cardLines'];
    final rawActions = json['actions'];
    return SupportChatMessage(
      isUser: json['isUser'] == true,
      text: (json['text'] ?? '').toString(),
      cardTitle: json['cardTitle']?.toString(),
      cardLines: rawLines is List
          ? rawLines.map((line) => line.toString()).toList()
          : const [],
      actions: rawActions is List
          ? rawActions
                .whereType<Map>()
                .map(
                  (action) => SupportChatAction.fromJson(
                    Map<String, dynamic>.from(action),
                  ),
                )
                .toList()
          : const [],
    );
  }
}

class SupportChatSnapshot {
  final String? latestOrderCode;
  final String? latestOrderStatus;
  final String? latestShippingFee;
  final String? latestRoute;
  final int monthlyOrderCount;
  final String voucherCode;
  final int voucherDiscountPercent;
  final List<String> savedPaymentMethods;
  final String? orderLoadError;

  const SupportChatSnapshot({
    required this.latestOrderCode,
    required this.latestOrderStatus,
    required this.latestShippingFee,
    required this.latestRoute,
    required this.monthlyOrderCount,
    required this.voucherCode,
    required this.voucherDiscountPercent,
    required this.savedPaymentMethods,
    required this.orderLoadError,
  });

  bool get hasRecentOrder => latestOrderCode != null;

  List<String> get latestOrderCardLines => [
    'Mã đơn: ${latestOrderCode ?? 'Chưa có đơn'}',
    if (latestOrderStatus != null) 'Trạng thái: $latestOrderStatus',
    if (latestShippingFee != null) 'Phí giao: $latestShippingFee',
    if (latestRoute != null) 'Tuyến: $latestRoute',
  ];
}

class SupportChatService {
  static const int _maxHistoryMessages = 50;

  final String userId;
  String get _historyKey => 'support_chat_history_$userId';

  SupportChatService({required this.userId});

  Future<List<SupportChatMessage>> loadHistory() async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_historyKey);
    if (encoded == null || encoded.isEmpty) return [];
    final decoded = jsonDecode(encoded);
    if (decoded is! List) {
      throw const FormatException('Lịch sử chat hỗ trợ không hợp lệ.');
    }
    return decoded
        .whereType<Map>()
        .map(
          (item) => SupportChatMessage.fromJson(
            Map<String, dynamic>.from(item),
          ),
        )
        .toList()
        .take(_maxHistoryMessages)
        .toList();
  }

  Future<void> saveHistory(List<SupportChatMessage> messages) async {
    final preferences = await SharedPreferences.getInstance();
    final bounded = messages.length <= _maxHistoryMessages
        ? messages
        : messages.sublist(messages.length - _maxHistoryMessages);
    final saved = await preferences.setString(
      _historyKey,
      jsonEncode(bounded.map((message) => message.toJson()).toList()),
    );
    if (!saved) throw StateError('Không thể lưu lịch sử chat hỗ trợ.');
  }

  Future<void> clearHistory() async {
    final preferences = await SharedPreferences.getInstance();
    final removed = await preferences.remove(_historyKey);
    if (!removed && preferences.containsKey(_historyKey)) {
      throw StateError('Không thể xóa lịch sử chat hỗ trợ.');
    }
  }

  Future<SupportChatSnapshot> loadSnapshot({
    required List<Map<String, dynamic>> orders,
    required int monthlyOrderCount,
    String? orderLoadError,
  }) async {
    final preferences = await SharedPreferences.getInstance();
    final sortedOrders = [...orders]
      ..sort((first, second) {
        final firstDate = _orderDate(first);
        final secondDate = _orderDate(second);
        if (firstDate == null) return secondDate == null ? 0 : 1;
        if (secondDate == null) return -1;
        return secondDate.compareTo(firstDate);
      });
    final latestOrder = sortedOrders.isEmpty ? null : sortedOrders.first;
    final tier = MemberTier.fromMonthlyOrderCount(monthlyOrderCount);
    final paymentMethods = _readPaymentMethods(
      preferences.getString('payment_methods_$userId'),
    );
    return SupportChatSnapshot(
      latestOrderCode: latestOrder == null ? null : _orderCode(latestOrder),
      latestOrderStatus: latestOrder == null
          ? null
          : orderStatusLabel(
              latestOrder['trang_thai'] ??
                  latestOrder['trangThai'] ??
                  latestOrder['status'],
            ),
      latestShippingFee: latestOrder == null
          ? null
          : _shippingFee(latestOrder),
      latestRoute: latestOrder == null ? null : _routeLabel(latestOrder),
      monthlyOrderCount: monthlyOrderCount,
      voucherCode: tier.voucherCode,
      voucherDiscountPercent: tier.discountPercent,
      savedPaymentMethods: paymentMethods,
      orderLoadError: orderLoadError,
    );
  }

  SupportChatMessage replyTo(
    String question,
    SupportChatSnapshot snapshot,
  ) {
    final normalized = _normalize(question);
    final mentionsAdmin = _containsAny(normalized, [
      'admin',
      'quan tri',
      'khong thay don',
      'don chua hien',
      'don khong hien',
      'don khong sang',
    ]);
    final new5Rejected = normalized.contains('new5') &&
        _containsAny(normalized, [
          'tu choi',
          'khong ap dung',
          'loi',
          'bi tu choi',
          'khong dung',
        ]);
    if (mentionsAdmin || new5Rejected) {
      return _adminTroubleshootingReply(snapshot);
    }

    if (_containsAny(normalized, [
      'don hang',
      'don moi nhat',
      'trang thai don',
      'kiem tra don',
      'ma don',
      'don cua toi',
    ])) {
      return _orderReply(snapshot);
    }
    if (_containsAny(normalized, [
      'phi ship',
      'phi giao',
      'giao hang',
      'tuyen giao',
      'bao lau giao',
      'ship',
    ])) {
      return _shippingReply(snapshot);
    }
    if (_containsAny(normalized, [
      'voucher',
      'ma giam',
      'giam gia',
      'uu dai',
      'khuyen mai',
      'new5',
      'loyalty',
    ])) {
      return _voucherReply(snapshot);
    }
    if (_containsAny(normalized, [
      'huy don',
      'doi tra',
      'tra hang',
      'hoan tien',
      'doi lich',
    ])) {
      return SupportChatMessage(
        isUser: false,
        text:
            'Bạn mở đơn cần hỗ trợ để kiểm tra trạng thái; tùy trạng thái, ứng dụng sẽ hiển thị lựa chọn hủy hoặc đổi lịch. Việc đổi trả/hoàn tiền cần cửa hàng xác nhận.',
        cardTitle: snapshot.hasRecentOrder ? 'Đơn gần nhất' : null,
        cardLines: snapshot.hasRecentOrder
            ? snapshot.latestOrderCardLines
            : const [],
        actions: const [
          SupportChatAction(
            label: 'Xem đơn hàng',
            type: SupportChatActionType.viewOrders,
          ),
        ],
      );
    }
    if (_containsAny(normalized, [
      'dia chi',
      'so dien thoai',
      'sdt',
      'doi dia chi',
      'doi sdt',
      'thay doi thong tin',
    ])) {
      return const SupportChatMessage(
        isUser: false,
        text:
            'Bạn có thể cập nhật thông tin tài khoản trong phần bảo mật; địa chỉ giao hàng có thể chỉnh ở giỏ hàng trước khi đặt đơn.',
        actions: [
          SupportChatAction(
            label: 'Tài khoản & Bảo mật',
            type: SupportChatActionType.openSecurity,
          ),
          SupportChatAction(
            label: 'Mở Giỏ hàng',
            type: SupportChatActionType.openCart,
          ),
        ],
      );
    }
    if (_containsAny(normalized, [
      'bao mat',
      'khuon mat',
      'sinh trac',
      'ngan hang',
      'the thanh toan',
      'phuong thuc thanh toan',
      'mat khau',
      'passkey',
    ])) {
      return SupportChatMessage(
        isUser: false,
        text:
            'Thiết lập bảo mật, xác thực khuôn mặt và phương thức thanh toán được lưu trong tài khoản trên thiết bị. Không gửi mật khẩu, mã OTP hoặc toàn bộ số thẻ qua chat.',
        cardTitle: snapshot.savedPaymentMethods.isEmpty
            ? null
            : 'Phương thức đã lưu',
        cardLines: snapshot.savedPaymentMethods.take(3).toList(),
        actions: const [
          SupportChatAction(
            label: 'Tài khoản & Bảo mật',
            type: SupportChatActionType.openSecurity,
          ),
        ],
      );
    }

    return SupportChatMessage(
      isUser: false,
      text:
          'Mình có thể kiểm tra đơn gần nhất, phí giao hàng, voucher, hủy/đổi trả, cập nhật địa chỉ/SĐT và thiết lập bảo mật. Bạn cho mình biết nội dung cụ thể nhé.',
      cardTitle: snapshot.hasRecentOrder ? 'Đơn gần nhất' : null,
      cardLines: snapshot.hasRecentOrder
          ? snapshot.latestOrderCardLines
          : const [],
      actions: const [
        SupportChatAction(
          label: 'Xem đơn hàng',
          type: SupportChatActionType.viewOrders,
        ),
        SupportChatAction(
          label: 'Mở Giỏ hàng',
          type: SupportChatActionType.openCart,
        ),
      ],
    );
  }

  List<String> suggestedQuestions(SupportChatSnapshot snapshot) => [
    snapshot.hasRecentOrder ? 'Xem đơn mới nhất' : 'Kiểm tra đơn hàng',
    'Phí giao hàng',
    'Voucher của tôi',
    snapshot.savedPaymentMethods.isNotEmpty
        ? 'Phương thức thanh toán'
        : 'Đổi địa chỉ/SĐT',
  ];

  String buildAdminReport(SupportChatSnapshot snapshot) {
    return [
      'BÁO CÁO HỖ TRỢ BÁCH HÓA 404',
      'Tài khoản: $userId',
      'Đơn gần nhất: ${snapshot.latestOrderCode ?? 'không có dữ liệu'}',
      'Trạng thái: ${snapshot.latestOrderStatus ?? 'không có dữ liệu'}',
      'Số đơn hợp lệ tháng này: ${snapshot.monthlyOrderCount}',
      'Voucher phía client: ${snapshot.voucherCode} '
          '(${snapshot.voucherDiscountPercent}%)',
      'Cần đối chiếu: (1) điều kiện NEW5/LOYALTY_MONTH_5 phía client và backend; '
          '(2) bộ lọc GET /don-hang phía admin (trạng thái, tenant, phân trang).',
      if (snapshot.orderLoadError != null)
        'Lỗi tải đơn phía client: ${snapshot.orderLoadError}',
    ].join('\n');
  }

  SupportChatMessage _orderReply(SupportChatSnapshot snapshot) {
    if (snapshot.orderLoadError != null) {
      return SupportChatMessage(
        isUser: false,
        text:
            'Hiện ứng dụng chưa tải được danh sách đơn để xác nhận trạng thái. Bạn có thể thử mở lại lịch sử đơn hàng.',
        cardTitle: 'Không thể xác minh đơn',
        cardLines: [snapshot.orderLoadError!],
        actions: const [
          SupportChatAction(
            label: 'Xem đơn hàng',
            type: SupportChatActionType.viewOrders,
          ),
        ],
      );
    }
    if (!snapshot.hasRecentOrder) {
      return const SupportChatMessage(
        isUser: false,
        text: 'Mình chưa thấy đơn hàng nào trong dữ liệu hiện có của tài khoản.',
        actions: [
          SupportChatAction(
            label: 'Mở Giỏ hàng',
            type: SupportChatActionType.openCart,
          ),
        ],
      );
    }
    return SupportChatMessage(
      isUser: false,
      text: 'Đây là thông tin đơn mới nhất đang có trong ứng dụng.',
      cardTitle: 'Đơn gần nhất',
      cardLines: snapshot.latestOrderCardLines,
      actions: const [
        SupportChatAction(
          label: 'Xem đơn hàng',
          type: SupportChatActionType.viewOrders,
        ),
      ],
    );
  }

  SupportChatMessage _shippingReply(SupportChatSnapshot snapshot) {
    final details = <String>[
      if (snapshot.latestShippingFee != null)
        'Phí đơn gần nhất: ${snapshot.latestShippingFee}',
      if (snapshot.latestRoute != null)
        'Tuyến đơn gần nhất: ${snapshot.latestRoute}',
    ];
    return SupportChatMessage(
      isUser: false,
      text:
          'Phí và thời gian giao được xác định theo địa chỉ, tuyến giao và lựa chọn vận chuyển; số cuối cùng hiển thị trong giỏ hàng trước khi đặt.',
      cardTitle: details.isEmpty ? null : 'Thông tin giao hàng',
      cardLines: details,
      actions: const [
        SupportChatAction(
          label: 'Mở Giỏ hàng',
          type: SupportChatActionType.openCart,
        ),
      ],
    );
  }

  SupportChatMessage _voucherReply(SupportChatSnapshot snapshot) {
    final rule = switch (snapshot.voucherCode) {
      'NEW5' =>
        'NEW5 hiện được phía client gợi ý khi chưa có đơn hợp lệ trong tháng. Backend có thể áp điều kiện khách hàng mới theo lịch sử đơn khác phạm vi tháng.',
      'LOYALTY_MONTH_5' =>
        'LOYALTY_MONTH_5 được phía client gợi ý theo 1–2 đơn hợp lệ trong tháng; backend cần cùng cách tính đơn hợp lệ.',
      _ =>
        'Voucher được tính theo hạng thành viên và số đơn hợp lệ trong tháng đang có ở ứng dụng.',
    };
    return SupportChatMessage(
      isUser: false,
      text:
          '$rule Ưu đãi được xác minh lại khi đặt hàng và không giảm phí ship.',
      cardTitle: 'Voucher hiện tại',
      cardLines: [
        '${snapshot.voucherCode} · Giảm ${snapshot.voucherDiscountPercent}% tiền hàng',
        'Số đơn hợp lệ tháng này: ${snapshot.monthlyOrderCount}',
      ],
      actions: const [
        SupportChatAction(
          label: 'Mở Giỏ hàng',
          type: SupportChatActionType.openCart,
        ),
      ],
    );
  }

  SupportChatMessage _adminTroubleshootingReply(
    SupportChatSnapshot snapshot,
  ) {
    return SupportChatMessage(
      isUser: false,
      text:
          'Có 2 điểm cần đối chiếu: (1) NEW5 có thể bị từ chối nếu quy tắc “khách mới/đơn hợp lệ” giữa client và backend khác nhau; (2) admin có thể ẩn đơn do bộ lọc GET /don-hang theo trạng thái, tenant hoặc phân trang. Đây là hướng kiểm tra, chưa khẳng định nguyên nhân nếu chưa xem log server.',
      cardTitle: 'Báo cáo cho admin',
      cardLines: [
        'Đơn gần nhất: ${snapshot.latestOrderCode ?? 'chưa có dữ liệu'}',
        'Voucher client: ${snapshot.voucherCode}',
      ],
      actions: const [
        SupportChatAction(
          label: 'Sao chép báo cáo cho admin',
          type: SupportChatActionType.copyAdminReport,
        ),
        SupportChatAction(
          label: 'Xem đơn hàng',
          type: SupportChatActionType.viewOrders,
        ),
      ],
    );
  }

  List<String> _readPaymentMethods(String? encoded) {
    if (encoded == null || encoded.isEmpty) return const [];
    final decoded = jsonDecode(encoded);
    if (decoded is! Map) {
      throw const FormatException('Phương thức thanh toán đã lưu không hợp lệ.');
    }
    final methods = <String>[];
    final creditCards = decoded['creditCards'];
    if (creditCards is List && creditCards.isNotEmpty) {
      methods.add('Thẻ tín dụng/ghi nợ (${creditCards.length})');
    }
    final napasCards = decoded['napasCards'];
    if (napasCards is List && napasCards.isNotEmpty) {
      methods.add('Thẻ nội địa NAPAS (${napasCards.length})');
    }
    final bankAccounts = decoded['bankAccounts'];
    if (bankAccounts is List && bankAccounts.isNotEmpty) {
      methods.add('Ngân hàng liên kết (${bankAccounts.length})');
    }
    return methods;
  }

  String? _orderCode(Map<String, dynamic> order) {
    final value =
        order['ma_don_hang'] ??
        order['ma_don'] ??
        order['maDon'] ??
        order['order_code'] ??
        order['code'] ??
        order['id'];
    final code = value?.toString().trim();
    return code == null || code.isEmpty ? null : code;
  }

  DateTime? _orderDate(Map<String, dynamic> order) => DateTime.tryParse(
    (order['ngay_dat'] ??
            order['created_at'] ??
            order['createdAt'] ??
            order['ngayTao'] ??
            '')
        .toString(),
  );

  String? _shippingFee(Map<String, dynamic> order) {
    final netShipping = _noteValue(order, 'BH404_NET_SHIPPING_FEE');
    final direct =
        order['phi_giao_hang'] ??
        order['phiGiaoHang'] ??
        order['shipping_fee'] ??
        order['shippingFee'];
    final value =
        netShipping ??
        direct?.toString() ??
        _noteValue(order, 'BH404_SHIPPING_FEE');
    final amount = num.tryParse(value ?? '');
    return amount == null ? null : '${_formatAmount(amount.round())}đ';
  }

  String? _routeLabel(Map<String, dynamic> order) {
    final direct =
        order['routeLabel'] ??
        order['deliveryRouteLabel'] ??
        order['tuyen_giao'] ??
        order['loai_tuyen'];
    final value = direct?.toString().trim();
    return value == null || value.isEmpty
        ? _noteValue(order, 'BH404_ROUTE_LABEL')
        : value;
  }

  String? _noteValue(Map<String, dynamic> order, String key) {
    final note = (order['ghi_chu'] ?? order['ghiChu'] ?? '').toString();
    return RegExp('\\[$key=([^\\]]+)\\]').firstMatch(note)?.group(1);
  }

  String _formatAmount(int amount) {
    final digits = amount.toString();
    final result = StringBuffer();
    for (var index = 0; index < digits.length; index++) {
      if (index > 0 && (digits.length - index) % 3 == 0) {
        result.write('.');
      }
      result.write(digits[index]);
    }
    return result.toString();
  }

  bool _containsAny(String text, List<String> terms) =>
      terms.any(text.contains);

  String _normalize(String value) {
    final lower = value.toLowerCase();
    const groups = {
      'a': 'àáạảãâầấậẩẫăằắặẳẵ',
      'e': 'èéẹẻẽêềếệểễ',
      'i': 'ìíịỉĩ',
      'o': 'òóọỏõôồốộổỗơờớợởỡ',
      'u': 'ùúụủũưừứựửữ',
      'y': 'ỳýỵỷỹ',
      'd': 'đ',
    };
    var normalized = lower;
    for (final entry in groups.entries) {
      for (final character in entry.value.runes) {
        normalized = normalized.replaceAll(
          String.fromCharCode(character),
          entry.key,
        );
      }
    }
    return normalized
        .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
  }
}
