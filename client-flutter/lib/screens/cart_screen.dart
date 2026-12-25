import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/address_suggestion.dart';
import '../models/delivery_route.dart';
import '../models/member_tier.dart';
import '../models/order_status.dart';
import '../models/shipping_voucher.dart';

import '../services/api_client.dart';
import '../services/cart_controller.dart';
import '../services/order_service.dart';
import '../widgets/dispose_on_unmount.dart';
import '../widgets/product_image.dart';
import 'add_bank_account_screen.dart';

class _ShippingSelection {
  final bool pickup;
  final String carrier;

  const _ShippingSelection({required this.pickup, required this.carrier});
}

class _CheckoutBankAccount {
  final String id;
  final String bankCode;
  final String bankName;
  final String branch;
  final String holderName;
  final String last4Account;
  final String maskedCccd;
  final bool isDefault;

  const _CheckoutBankAccount({
    required this.id,
    required this.bankCode,
    required this.bankName,
    required this.branch,
    required this.holderName,
    required this.last4Account,
    required this.maskedCccd,
    required this.isDefault,
  });

  String get selectionKey => '$bankCode|$last4Account|$branch';

  factory _CheckoutBankAccount.fromJson(Map<String, dynamic> json) {
    final bankCode = (json['bankCode'] ?? '').toString().trim();
    final bankName = (json['bankName'] ?? '').toString().trim();
    final last4Account = (json['last4Account'] ?? '').toString().trim();
    if (bankCode.isEmpty || bankName.isEmpty || last4Account.isEmpty) {
      throw const FormatException(
        'Thiếu mã/tên ngân hàng hoặc 4 số cuối tài khoản.',
      );
    }
    return _CheckoutBankAccount(
      id: (json['id'] ?? '').toString().trim().isNotEmpty
          ? json['id'].toString().trim()
          : '$bankCode-$last4Account-${(json['branch'] ?? '').toString().trim()}',
      bankCode: bankCode,
      bankName: bankName,
      branch: (json['branch'] ?? '').toString().trim(),
      holderName: (json['holderName'] ?? '').toString().trim(),
      last4Account: last4Account,
      maskedCccd: (json['maskedCccd'] ?? '').toString(),
      isDefault: json['isDefault'] == true,
    );
  }

  Map<String, Object?> toJson({bool? isDefault}) => {
    'id': id,
    'bankCode': bankCode,
    'bankName': bankName,
    'branch': branch,
    'holderName': holderName,
    'last4Account': last4Account,
    'maskedCccd': maskedCccd,
    'isDefault': isDefault ?? this.isDefault,
  };
}

class CartScreen extends StatefulWidget {
  final CartController cartController;
  final String userId;
  final int refreshKey;
  final OrderService? orderService;
  final VoidCallback? onOrderSuccess;

  const CartScreen({
    super.key,
    required this.cartController,
    required this.userId,
    this.refreshKey = 0,
    this.orderService,
    this.onOrderSuccess,
  });

  @override
  State<CartScreen> createState() => _CartScreenState();
}

class _CartScreenState extends State<CartScreen> {
  final _formKey = GlobalKey<FormState>();
  final _paymentSectionKey = GlobalKey();
  final _receiverCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _noteCtrl = TextEditingController();

  late final OrderService _orderService;
  String _timeSlot = 'Buổi sáng (08:00 - 11:00)';
  DateTime _deliveryDate = DateTime.now();
  String _carrier = 'NOI_BO';
  bool _isPickup = false;
  bool _showAddressSuggestions = true;
  bool _voucherApplied = true;
  bool _shippingVoucherApplied = true;
  String _selectedPaymentMethod = 'COD';
  String? _confirmedPaymentMethod;
  int? _confirmedPaymentAmount;
  String? _confirmedVoucherCode;
  String? _confirmedShippingVoucherCode;
  bool _isSubmitting = false;
  bool _profilePrefillStarted = false;
  bool _isLoadingProfile = false;
  bool _isLoadingVoucherEligibility = true;
  bool _isLoadingLinkedBankAccounts = true;
  String? _profilePrefillMessage;
  String? _voucherEligibilityError;
  String? _linkedBankAccountsError;
  String? _voucherCode;
  String? _voucherTitle;
  int _voucherRate = 0;
  int _validOrdersThisMonth = 0;
  int _totalValidOrders = 0;
  String? get _activeVoucherCode => _voucherApplied ? _voucherCode : null;
  int get _activeVoucherRate => _voucherApplied ? _voucherRate : 0;
  List<_CheckoutBankAccount> _linkedBankAccounts = const [];
  _CheckoutBankAccount? _selectedLinkedBankAccount;
  late final String _paymentReference;

  static const Map<String, String> _carriers = {
    'PICKUP': 'Lấy hàng chủ động',
    'NOI_BO': 'Tự giao nội bộ Bách Hóa 404',
    'GHN': 'GHN',
    'GHTK': 'GHTK',
    'J_AND_T': 'J&T Express',
    'GRAB_EXPRESS': 'GrabExpress',
  };
  static const Map<String, int> _shippingFees = {
    'PICKUP': 0,
    'NOI_BO': 20000,
    'GHN': 20000,
    'GHTK': 20000,
    'J_AND_T': 20000,
    'GRAB_EXPRESS': 20000,
  };
  static const Map<String, IconData> _carrierIcons = {
    'PICKUP': Icons.store_mall_directory_outlined,
    'NOI_BO': Icons.storefront_outlined,
    'GHN': Icons.local_shipping_outlined,
    'GHTK': Icons.inventory_2_outlined,
    'J_AND_T': Icons.delivery_dining_outlined,
    'GRAB_EXPRESS': Icons.two_wheeler_outlined,
  };
  static const Map<String, Color> _carrierColors = {
    'PICKUP': Color(0xFF00897B),
    'NOI_BO': Color(0xFF00897B),
    'GHN': Color(0xFFD84315),
    'GHTK': Color(0xFF2E7D32),
    'J_AND_T': Color(0xFFC62828),
    'GRAB_EXPRESS': Color(0xFF2E7D32),
  };
  static const Map<String, String> _carrierBadges = {
    'PICKUP': 'Tự nhận',
    'NOI_BO': 'Nội bộ 404',
    'GHN': 'Giao nhanh',
    'GHTK': 'Phổ biến',
    'J_AND_T': 'Giao tiết kiệm',
    'GRAB_EXPRESS': 'Siêu tốc',
  };
  static const Map<String, String> _paymentMethods = {
    'COD': 'COD · Thanh toán khi nhận hàng',
    'BANK_QR': 'Chuyển khoản ngân hàng (QR)',
    'MOMO': 'Ví MoMo',
    'ZALOPAY': 'Ví ZaloPay',
    'CARD': 'Thẻ ATM / Thẻ quốc tế',
  };

  static const Map<String, String> _paymentDescriptions = {
    'COD': 'Thanh toán tiền mặt khi nhận hàng.',
    'BANK_QR': 'Chuyển khoản và ghi đúng nội dung tham chiếu bên dưới.',
    'MOMO': 'Mở MoMo và làm theo hướng dẫn thanh toán của cửa hàng.',
    'ZALOPAY': 'Mở ZaloPay và làm theo hướng dẫn thanh toán của cửa hàng.',
    'CARD': 'Cửa hàng sẽ hướng dẫn xác nhận thanh toán bằng thẻ.',
  };
  static const Map<String, IconData> _paymentIcons = {
    'COD': Icons.payments_outlined,
    'BANK_QR': Icons.account_balance_outlined,
    'MOMO': Icons.account_balance_wallet_outlined,
    'ZALOPAY': Icons.wallet_outlined,
    'CARD': Icons.credit_card_outlined,
  };
  static const Map<String, Color> _paymentColors = {
    'COD': Color(0xFF2E7D32),
    'BANK_QR': Color(0xFF1565C0),
    'MOMO': Color(0xFFD81B60),
    'ZALOPAY': Color(0xFF1976D2),
    'CARD': Color(0xFF5E35B1),
  };
  static const Map<String, String> _paymentBadges = {
    'COD': 'Khuyên dùng',
    'BANK_QR': 'Phổ biến',
    'MOMO': 'Phổ biến',
    'ZALOPAY': 'Phổ biến',
  };

  static const _timeSlots = [
    'Buổi sáng (08:00 - 11:00)',
    'Buổi trưa (11:00 - 14:00)',
    'Buổi chiều (14:00 - 17:00)',
    'Buổi tối (18:00 - 20:30)',
  ];

  String get _safeSelectedPaymentMethod =>
      _paymentMethods.containsKey(_selectedPaymentMethod)
      ? _selectedPaymentMethod
      : 'COD';
  String get _paymentMethodsStorageKey => 'payment_methods_${widget.userId}';

  @override
  void initState() {
    super.initState();
    _orderService = widget.orderService ?? OrderService();
    _paymentReference = 'BH404-${DateTime.now().millisecondsSinceEpoch}';
    _loadLinkedBankAccounts();
  }

  @override
  void didUpdateWidget(covariant CartScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.userId != widget.userId ||
        oldWidget.refreshKey != widget.refreshKey) {
      _loadLinkedBankAccounts();
    }
  }

  Future<void> _loadLinkedBankAccounts() async {
    if (mounted) {
      setState(() {
        _isLoadingLinkedBankAccounts = true;
        _linkedBankAccountsError = null;
      });
    }
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(_paymentMethodsStorageKey);
      var accounts = <_CheckoutBankAccount>[];
      if (encoded != null && encoded.isNotEmpty) {
        final decoded = jsonDecode(encoded);
        if (decoded is! Map) {
          throw const FormatException(
            'Dữ liệu phương thức thanh toán không hợp lệ.',
          );
        }
        final rawAccounts = decoded['bankAccounts'];
        if (rawAccounts != null && rawAccounts is! List) {
          throw const FormatException(
            'Danh sách tài khoản ngân hàng không hợp lệ.',
          );
        }
        accounts = (rawAccounts as List? ?? const [])
            .map((item) {
              if (item is! Map) {
                throw const FormatException(
                  'Thông tin tài khoản ngân hàng không hợp lệ.',
                );
              }
              return _CheckoutBankAccount.fromJson(
                Map<String, dynamic>.from(item),
              );
            })
            .toList();
      }

      final selected = accounts.isEmpty
          ? null
          : accounts.firstWhere(
              (account) => account.isDefault,
              orElse: () => accounts.first,
            );
      if (!mounted) return;
      setState(() {
        _linkedBankAccounts = accounts;
        _selectedLinkedBankAccount = selected;
        _isLoadingLinkedBankAccounts = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _linkedBankAccountsError =
            'Không tải được tài khoản ngân hàng đã liên kết: $error';
        _isLoadingLinkedBankAccounts = false;
      });
    }
  }

  Future<void> _saveLinkedBankAccount(BankAccountDetails details) async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_paymentMethodsStorageKey);
    final paymentData = encoded == null || encoded.isEmpty
        ? <String, dynamic>{}
        : _decodePaymentMethods(encoded);
    for (final key in ['creditCards', 'napasCards']) {
      if (paymentData[key] == null) {
        paymentData[key] = <dynamic>[];
      } else if (paymentData[key] is! List) {
        throw FormatException('Danh sách $key không hợp lệ.');
      }
    }
    final rawAccounts = paymentData['bankAccounts'];
    if (rawAccounts != null && rawAccounts is! List) {
      throw const FormatException(
        'Danh sách tài khoản ngân hàng không hợp lệ.',
      );
    }
    final accounts = (rawAccounts as List? ?? const [])
        .map((item) {
          if (item is! Map) {
            throw const FormatException(
              'Thông tin tài khoản ngân hàng không hợp lệ.',
            );
          }
          return _CheckoutBankAccount.fromJson(
            Map<String, dynamic>.from(item),
          );
        })
        .toList();
    final makeDefault =
        details.isDefault || !accounts.any((account) => account.isDefault);
    final nextAccounts = [
      for (final account in accounts)
        account.toJson(isDefault: makeDefault ? false : account.isDefault),
      {
        'id': 'bank-${DateTime.now().microsecondsSinceEpoch}',
        'bankCode': details.bankCode,
        'bankName': details.bankName,
        'branch': details.branch,
        'holderName': details.holderName,
        'last4Account': details.last4Account,
        'maskedCccd': details.maskedCccd,
        'isDefault': makeDefault,
      },
    ];
    paymentData['bankAccounts'] = nextAccounts;
    final saved = await preferences.setString(
      _paymentMethodsStorageKey,
      jsonEncode(paymentData),
    );
    if (!saved) throw StateError('Không thể lưu tài khoản ngân hàng.');

    final next = nextAccounts
        .map(
          (account) => _CheckoutBankAccount.fromJson(
            Map<String, dynamic>.from(account),
          ),
        )
        .toList();
    final selected = next.isEmpty
        ? null
        : next.firstWhere(
            (account) => account.isDefault,
            orElse: () => next.first,
          );
    if (!mounted) return;
    setState(() {
      _linkedBankAccounts = next;
      _selectedLinkedBankAccount = selected;
      _linkedBankAccountsError = null;
      _isLoadingLinkedBankAccounts = false;
    });
  }

  Map<String, dynamic> _decodePaymentMethods(String encoded) {
    final decoded = jsonDecode(encoded);
    if (decoded is! Map) {
      throw const FormatException(
        'Dữ liệu phương thức thanh toán không hợp lệ.',
      );
    }
    return Map<String, dynamic>.from(decoded);
  }

  Future<void> _openAddLinkedBankAccount() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AddBankAccountScreen(onSave: _saveLinkedBankAccount),
      ),
    );
    if (mounted) await _loadLinkedBankAccounts();
  }

  Future<void> _chooseLinkedBankAccount() async {
    if (_linkedBankAccounts.isEmpty) {
      await _openAddLinkedBankAccount();
      return;
    }
    var addAnother = false;
    final selected = await showModalBottomSheet<_CheckoutBankAccount>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
          children: [
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 8, vertical: 8),
              child: Text(
                'Chọn tài khoản ngân hàng',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            for (final account in _linkedBankAccounts)
              ListTile(
                leading: const Icon(
                  Icons.account_balance_outlined,
                  color: Color(0xFF00897B),
                ),
                title: Text('${account.bankName} · *${account.last4Account}'),
                subtitle: account.branch.isEmpty
                    ? null
                    : Text(account.branch),
                trailing: account.selectionKey ==
                        _selectedLinkedBankAccount?.selectionKey
                    ? const Icon(Icons.check_circle, color: Color(0xFF00897B))
                    : account.isDefault
                    ? const Text(
                        'MẶC ĐỊNH',
                        style: TextStyle(
                          color: Color(0xFF00897B),
                          fontWeight: FontWeight.bold,
                          fontSize: 11,
                        ),
                      )
                    : null,
                onTap: () => Navigator.pop(sheetContext, account),
              ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              onPressed: () {
                addAnother = true;
                Navigator.pop(sheetContext);
              },
              icon: const Icon(Icons.add),
              label: const Text('Liên kết ngân hàng khác'),
            ),
          ],
        ),
      ),
    );
    if (addAnother && mounted) {
      await _openAddLinkedBankAccount();
      return;
    }
    if (selected != null && mounted) {
      setState(() => _selectedLinkedBankAccount = selected);
    }
  }

  Widget _buildLinkedBankAccountSelector() {
    const accent = Color(0xFF00897B);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: accent.withValues(alpha: 0.28)),
      ),
      child: _isLoadingLinkedBankAccounts
          ? const Row(
              children: [
                SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accent,
                  ),
                ),
                SizedBox(width: 10),
                Text('Đang tải tài khoản ngân hàng...'),
              ],
            )
          : _linkedBankAccountsError != null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _linkedBankAccountsError!,
                  style: TextStyle(color: Theme.of(context).colorScheme.error),
                ),
                TextButton.icon(
                  onPressed: _loadLinkedBankAccounts,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Thử tải lại'),
                ),
              ],
            )
          : _selectedLinkedBankAccount == null
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Chưa liên kết tài khoản ngân hàng.'),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _openAddLinkedBankAccount,
                  icon: const Icon(Icons.add),
                  label: const Text('Liên kết ngân hàng ngay'),
                ),
              ],
            )
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Icon(Icons.account_balance, color: accent),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${_selectedLinkedBankAccount!.bankName} · '
                        '*${_selectedLinkedBankAccount!.last4Account}',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    if (_selectedLinkedBankAccount!.isDefault)
                      const Text(
                        'MẶC ĐỊNH',
                        style: TextStyle(
                          color: accent,
                          fontWeight: FontWeight.bold,
                          fontSize: 10,
                        ),
                      ),
                  ],
                ),
                if (_selectedLinkedBankAccount!.branch.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(left: 32, top: 3),
                    child: Text(
                      _selectedLinkedBankAccount!.branch,
                      style: const TextStyle(
                        color: Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  ),
                Wrap(
                  spacing: 4,
                  children: [
                    TextButton(
                      onPressed: _chooseLinkedBankAccount,
                      child: const Text('Đổi tài khoản'),
                    ),
                    TextButton.icon(
                      onPressed: _openAddLinkedBankAccount,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Liên kết ngân hàng khác'),
                    ),
                  ],
                ),
              ],
            ),
    );
  }

  @override
  void dispose() {
    _receiverCtrl.dispose();
    _phoneCtrl.dispose();
    _addressCtrl.dispose();
    _noteCtrl.dispose();
    super.dispose();
  }

  String? _validatePhone(String? value) {
    final digits = (value ?? '').trim();
    if (!RegExp(r'^\d{10,11}$').hasMatch(digits)) {
      return 'Số điện thoại gồm 10–11 chữ số.';
    }
    return null;
  }

  DeliveryRouteEstimate get _deliveryEstimate =>
      estimateDeliveryRoute(_addressCtrl.text);

  List<AddressSuggestion> get _addressSuggestions {
    if (!_showAddressSuggestions || _isPickup || _isSubmitting) {
      return const [];
    }
    return suggestVietnameseAddresses(_addressCtrl.text);
  }

  String get _selectedCarrierCode => _isPickup ? 'PICKUP' : _carrier;

  String get _selectedCarrierName => _carriers[_selectedCarrierCode]!;

  int get _selectedShippingFee => _shippingFees[_selectedCarrierCode]!;

  ShippingVoucherOffer? _shippingVoucherOffer(double subtotal) =>
      _isPickup || !_shippingVoucherApplied
      ? null
      : bestShippingVoucher(subtotal);

  String? _shippingVoucherCode(double subtotal) =>
      _shippingVoucherOffer(subtotal)?.code;

  int _shippingDiscountAmount(double subtotal) => shippingVoucherDiscount(
    subtotal: subtotal,
    shippingFee: _selectedShippingFee,
    voucherCode: _shippingVoucherCode(subtotal),
  );

  void _onAddressChanged(String address) {
    setState(() {
      _showAddressSuggestions = true;
      if (address.trim().isNotEmpty &&
          !_isCarrierAvailable(_carrier, address)) {
        _carrier = 'GHN';
      }
      _clearPaymentConfirmation();
    });
  }

  void _selectAddressSuggestion(AddressSuggestion suggestion) {
    final address = suggestion.formatAddress(_addressCtrl.text);
    setState(() {
      _addressCtrl.value = TextEditingValue(
        text: address,
        selection: TextSelection.collapsed(offset: address.length),
      );
      _showAddressSuggestions = false;
      if (!_isCarrierAvailable(_carrier, address)) {
        _carrier = 'GHN';
      }
      _clearPaymentConfirmation();
    });
    FocusScope.of(context).unfocus();
  }

  List<Widget> _buildAddressSuggestionWidgets() {
    final suggestions = _addressSuggestions;
    if (suggestions.isEmpty) return const [];

    return [
      const SizedBox(height: 6),
      Material(
        color: Colors.white,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
          side: const BorderSide(color: Color(0xFF80CBC4)),
        ),
        child: Column(
          children: [
            for (var index = 0; index < suggestions.length; index++) ...[
              if (index > 0)
                const Divider(height: 1, indent: 48, color: Color(0xFFE0F2F1)),
              InkWell(
                onTap: () => _selectAddressSuggestion(suggestions[index]),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 9,
                  ),
                  child: Row(
                    children: [
                      const Icon(
                        Icons.location_on_outlined,
                        color: Color(0xFF00897B),
                        size: 20,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          suggestions[index].formatAddress(_addressCtrl.text),
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    ];
  }

  Widget _buildDeliveryEstimateCard() {
    final address = _addressCtrl.text.trim();
    final estimate = _deliveryEstimate;
    return Card(
      color: const Color(0xFFE8F5F3),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Color(0xFF80CBC4)),
      ),
      child: ListTile(
        leading: const Icon(Icons.route_outlined, color: Color(0xFF00897B)),
        title: const Text(
          'Tuyến giao dự kiến',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          address.isEmpty
              ? 'Nhập địa chỉ để xác định tuyến giao.'
              : '${estimate.label}\n${estimate.displayLabel}',
        ),
        isThreeLine: address.isNotEmpty,
      ),
    );
  }

  Future<void> _selectDeliveryDate() async {
    final today = DateUtils.dateOnly(DateTime.now());
    final selected = await showDatePicker(
      context: context,
      initialDate: _deliveryDate.isBefore(today) ? today : _deliveryDate,
      firstDate: today,
      lastDate: today.add(const Duration(days: 90)),
      helpText: 'Chọn ngày giao hàng',
    );
    if (selected != null && mounted) {
      setState(() => _deliveryDate = selected);
    }
  }

  void _startProfilePrefill() {
    if (_profilePrefillStarted) return;
    _profilePrefillStarted = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _prefillRecipientFromAccount();
        _loadVoucherEligibility();
      }
    });
  }

  List<Map<String, dynamic>> _extractOrderList(dynamic data) {
    dynamic raw = data;
    if (data is Map<String, dynamic>) {
      raw =
          data['data'] ?? data['items'] ?? data['donHang'] ?? data['don_hang'];
    }
    if (raw is! List) {
      throw const FormatException(
        'Danh sách đơn hàng có định dạng không hợp lệ.',
      );
    }
    return raw.whereType<Map<String, dynamic>>().toList();
  }

  Future<void> _loadVoucherEligibility() async {
    if (!mounted) return;
    setState(() {
      _isLoadingVoucherEligibility = true;
      _voucherEligibilityError = null;
      _voucherCode = null;
      _voucherTitle = null;
      _voucherRate = 0;
      _clearPaymentConfirmation();
    });
    try {
      final orders = _extractOrderList(await _orderService.getOrders());
      final now = DateTime.now();
      var validOrdersThisMonth = 0;
      var totalValidOrders = 0;
      for (final order in orders) {
        if (orderStatusStage(
              order['trang_thai'] ?? order['trangThai'] ?? order['status'],
            ) ==
            OrderStatusStage.cancelled) {
          continue;
        }
        totalValidOrders++;

        final rawDate =
            order['ngay_dat'] ?? order['created_at'] ?? order['createdAt'];
        final placedAt = DateTime.tryParse(rawDate?.toString() ?? '');
        if (placedAt == null) continue;
        final localDate = placedAt.toLocal();
        if (localDate.year == now.year && localDate.month == now.month) {
          validOrdersThisMonth++;
        }
      }

      // Chỉ cấp NEW5 khi tài khoản chưa có đơn hợp lệ nào từ trước đến nay (khớp backend).
      final tier = (totalValidOrders == 0 || validOrdersThisMonth > 0)
          ? MemberTier.fromMonthlyOrderCount(validOrdersThisMonth)
          : null;

      if (!mounted) return;
      setState(() {
        _totalValidOrders = totalValidOrders;
        _validOrdersThisMonth = validOrdersThisMonth;
        _voucherCode = tier?.voucherCode;
        _voucherTitle = tier?.name;
        _voucherRate = tier?.discountPercent ?? 0;
        _isLoadingVoucherEligibility = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _voucherEligibilityError = e is ApiException
            ? e.message
            : 'Không thể xác minh điều kiện voucher: $e';
        _isLoadingVoucherEligibility = false;
      });
    }
  }

  Future<void> _prefillRecipientFromAccount() async {
    setState(() {
      _isLoadingProfile = true;
      _profilePrefillMessage = null;
    });
    try {
      final contact = await _orderService.getCurrentUserContact();
      if (!mounted) return;
      if (_receiverCtrl.text.trim().isEmpty) {
        _receiverCtrl.text = contact['hoTen'] ?? '';
      }
      if (_phoneCtrl.text.trim().isEmpty) {
        _phoneCtrl.text = contact['soDienThoai'] ?? '';
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _profilePrefillMessage = e.message);
    } catch (e) {
      if (!mounted) return;
      setState(() => _profilePrefillMessage = 'Không tải được hồ sơ: $e');
    } finally {
      if (mounted) setState(() => _isLoadingProfile = false);
    }
  }

  Future<void> _copyPaymentReference() async {
    await Clipboard.setData(ClipboardData(text: _paymentReference));
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Đã sao chép mã tham chiếu thanh toán.')),
    );
  }

  int _paymentAmount(double subtotal) => _grandTotal(subtotal);

  int _discountAmount(double subtotal) {
    final rate = _activeVoucherRate;
    if (rate <= 0) return 0;
    final discount = (subtotal * rate / 100).round();
    final maxDiscount = subtotal.round();
    return discount > maxDiscount ? maxDiscount : discount;
  }

  int _grandTotal(double subtotal) {
    final afterDiscount = (subtotal - _discountAmount(subtotal)).clamp(
      0.0,
      double.infinity,
    );
    return afterDiscount.round() +
        (_selectedShippingFee - _shippingDiscountAmount(subtotal));
  }

  bool _isPaymentConfirmed(int amount) =>
      _confirmedPaymentMethod == _safeSelectedPaymentMethod &&
      _confirmedPaymentAmount == amount &&
      _confirmedVoucherCode == _activeVoucherCode &&
      _confirmedShippingVoucherCode ==
          _shippingVoucherCode(widget.cartController.subtotal);

  void _clearPaymentConfirmation() {
    _confirmedPaymentMethod = null;
    _confirmedPaymentAmount = null;
    _confirmedVoucherCode = null;
    _confirmedShippingVoucherCode = null;
  }

  Widget _buildVoucherSection() {
    final hasVoucher = _voucherCode != null;
    final applied = hasVoucher && _voucherApplied;
    const accent = Color(0xFF00897B);
    return Card(
      color: applied ? const Color(0xFFE0F2F1) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: applied ? accent : Colors.black12, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              applied ? Icons.local_offer : Icons.confirmation_num_outlined,
              color: applied ? accent : Colors.black54,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ưu đãi voucher',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  if (_isLoadingVoucherEligibility)
                    const Text('Đang kiểm tra điều kiện voucher...')
                  else if (_voucherEligibilityError != null)
                    Text(
                      'Không thể xác minh voucher. Bạn vẫn có thể đặt hàng không áp dụng ưu đãi. '
                      '$_voucherEligibilityError',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    )
                  else if (applied)
                    Text(
                      '$_voucherTitle · $_voucherCode · Giảm $_voucherRate% tiền hàng. '
                      'Áp dụng một voucher phù hợp nhất; không giảm phí ship.',
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    )
                  else if (hasVoucher)
                    Text(
                      'Không áp dụng $_voucherTitle ($_voucherCode · Giảm $_voucherRate%).',
                    )
                  else
                    Text(
                      _totalValidOrders > 0 && _validOrdersThisMonth == 0
                          ? 'Chưa có voucher phù hợp (tài khoản đã mua $_totalValidOrders đơn trước đây). '
                              'Voucher tháng được mở khi có đơn hợp lệ trong tháng này.'
                          : _validOrdersThisMonth == 0
                              ? 'Chưa có voucher phù hợp. Voucher tháng được mở khi có đơn hợp lệ trong tháng.'
                              : 'Chưa có voucher phù hợp cho $_validOrdersThisMonth đơn hợp lệ trong tháng này.',
                    ),
                ],
              ),
            ),
            if (_isLoadingVoucherEligibility)
              const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (hasVoucher)
                    TextButton(
                      onPressed: _isSubmitting
                          ? null
                          : () => setState(() {
                              _voucherApplied = !_voucherApplied;
                              _clearPaymentConfirmation();
                            }),
                      child: Text(applied ? 'Bỏ dùng' : 'Áp dụng'),
                    ),
                  IconButton(
                    tooltip: 'Kiểm tra lại voucher',
                    onPressed: _isSubmitting
                        ? null
                        : () => _loadVoucherEligibility(),
                    icon: Icon(
                      applied ? Icons.check_circle : Icons.refresh,
                      color: applied ? accent : Colors.black54,
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildShippingVoucherSection(double subtotal) {
    final offer = bestShippingVoucher(subtotal);
    final discount = _shippingDiscountAmount(subtotal);
    final applied = offer != null && discount > 0;
    const accent = Color(0xFF00897B);

    return Card(
      color: applied ? const Color(0xFFE0F2F1) : null,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: applied ? accent : Colors.black12, width: 1.2),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              applied ? Icons.local_shipping : Icons.local_shipping_outlined,
              color: applied ? accent : Colors.black54,
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Voucher phí vận chuyển',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 4),
                  if (_isPickup)
                    const Text('Lấy hàng chủ động không phát sinh phí ship.')
                  else if (offer == null)
                    Text(
                      'Mua thêm ${_formatVnd(amountToNextShippingVoucher(subtotal).toDouble())} để mở giảm 15.000đ phí ship.',
                    )
                  else ...[
                    Text('${offer.title} · Đơn từ ${_formatVnd(offer.minimumSubtotal.toDouble())}.'),
                    if (applied)
                      Text(
                        'Đã áp dụng ${offer.code}: giảm ${_formatVnd(discount.toDouble())}.',
                        style: const TextStyle(
                          color: accent,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                  ],
                ],
              ),
            ),
            if (offer != null && !_isPickup)
              TextButton(
                onPressed: _isSubmitting
                    ? null
                    : () => setState(() {
                        _shippingVoucherApplied = !_shippingVoucherApplied;
                        _clearPaymentConfirmation();
                      }),
                child: Text(applied ? 'Bỏ dùng' : 'Áp dụng'),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildPriceSummary(double subtotal) {
    final discount = _discountAmount(subtotal);
    final shipping = _selectedShippingFee;
    final shippingDiscount = _shippingDiscountAmount(subtotal);
    final grandTotal = _grandTotal(subtotal);
    Widget row(String label, String value, {bool emphasize = false}) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontWeight: emphasize ? FontWeight.bold : FontWeight.normal,
                ),
              ),
            ),
            Text(
              value,
              style: TextStyle(
                color: (label == 'Voucher giảm giá' && discount > 0) ||
                        (label == 'Voucher phí vận chuyển' &&
                            shippingDiscount > 0)
                    ? const Color(0xFF00897B)
                    : null,
                fontWeight: emphasize ? FontWeight.bold : FontWeight.normal,
                fontSize: emphasize ? 16 : null,
              ),
            ),
          ],
        ),
      );
    }

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          children: [
            row('Tổng tiền hàng', _formatVnd(subtotal)),
            row(
              'Tổng phí vận chuyển',
              _formatVnd(shipping.toDouble()),
            ),
            row(
              'Voucher phí vận chuyển',
              '-${_formatVnd(shippingDiscount.toDouble())}',
            ),
            row(
              'Voucher giảm giá',
              '-${_formatVnd(discount.toDouble())}',
            ),
            const Divider(height: 18),
            row(
              'Tổng thanh toán',
              _formatVnd(grandTotal.toDouble()),
              emphasize: true,
            ),
          ],
        ),
      ),
    );
  }

  bool _isCarrierAvailable(String code, String address) {
    if (address.trim().isEmpty) return false;
    final isInnerCity =
        classifyDeliveryRoute(address) == DeliveryRouteType.innerCity;
    if (!isInnerCity && (code == 'NOI_BO' || code == 'GRAB_EXPRESS')) {
      return false;
    }
    return true;
  }

  Future<void> _openShippingSheet(double subtotal) async {
    final selection = await showModalBottomSheet<_ShippingSelection>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (sheetContext) {
        var pickup = _isPickup;
        var carrier = _isCarrierAvailable(_carrier, _addressCtrl.text)
            ? _carrier
            : 'GHN';
        const accent = Color(0xFF00897B);

        return StatefulBuilder(
          builder: (context, setSheetState) {
            final routeType = classifyDeliveryRoute(_addressCtrl.text);
            final routeLabel =
                routeType == DeliveryRouteType.innerCity
                ? 'Hỏa Tốc ~4 giờ'
                : 'Liên tỉnh 2–3 ngày';

            Widget modeCard({
              required String title,
              required String subtitle,
              required IconData icon,
              required bool selected,
              required VoidCallback onTap,
            }) {
              return Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: onTap,
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: selected
                          ? const Color(0xFFE0F2F1)
                          : Theme.of(context).cardColor,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: selected
                            ? accent
                            : Theme.of(context).dividerColor,
                        width: selected ? 1.8 : 1,
                      ),
                    ),
                    child: Column(
                      children: [
                        Icon(
                          selected ? Icons.check_circle : icon,
                          color: selected ? accent : Colors.black54,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          title,
                          textAlign: TextAlign.center,
                          style: const TextStyle(fontWeight: FontWeight.w700),
                        ),
                        const SizedBox(height: 3),
                        Text(
                          subtitle,
                          textAlign: TextAlign.center,
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
              );
            }

            Widget carrierCard(MapEntry<String, String> entry) {
              final available = _isCarrierAvailable(
                entry.key,
                _addressCtrl.text,
              );
              final selected = carrier == entry.key && !pickup;
              final baseFee = _shippingFees[entry.key]!;
              final offer = _shippingVoucherApplied
                  ? bestShippingVoucher(subtotal)
                  : null;
              final discount = shippingVoucherDiscount(
                subtotal: subtotal,
                shippingFee: baseFee,
                voucherCode: offer?.code,
              );
              final finalFee = baseFee - discount;
              final brand = _carrierColors[entry.key]!;

              return Opacity(
                opacity: available ? 1 : 0.45,
                child: Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  color: selected ? const Color(0xFFE0F2F1) : null,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(13),
                    side: BorderSide(
                      color: selected
                          ? accent
                          : Theme.of(context).dividerColor,
                      width: selected ? 1.8 : 1,
                    ),
                  ),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(13),
                    onTap: !available || _isSubmitting
                        ? null
                        : () => setSheetState(() {
                            carrier = entry.key;
                            pickup = false;
                          }),
                    child: Padding(
                      padding: const EdgeInsets.all(12),
                      child: Row(
                        children: [
                          CircleAvatar(
                            backgroundColor: brand.withValues(alpha: 0.12),
                            child: Icon(_carrierIcons[entry.key], color: brand),
                          ),
                          const SizedBox(width: 11),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.value,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 7,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: brand.withValues(alpha: 0.12),
                                    borderRadius: BorderRadius.circular(20),
                                  ),
                                  child: Text(
                                    _carrierBadges[entry.key]!,
                                    style: TextStyle(
                                      color: brand,
                                      fontSize: 10,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  available
                                      ? routeLabel
                                      : 'Ngoài khu vực giao hàng',
                                  style: TextStyle(
                                    color: available ? accent : Colors.black54,
                                    fontSize: 12,
                                  ),
                                ),
                                if (discount > 0)
                                  Text(
                                    'Áp dụng ${offer!.code}',
                                    style: const TextStyle(
                                      color: accent,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(width: 8),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              if (discount > 0)
                                Text(
                                  _formatVnd(baseFee.toDouble()),
                                  style: const TextStyle(
                                    color: Colors.black54,
                                    decoration: TextDecoration.lineThrough,
                                    fontSize: 12,
                                  ),
                                ),
                              Text(
                                _formatVnd(finalFee.toDouble()),
                                style: const TextStyle(
                                  color: accent,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              Icon(
                                selected
                                    ? Icons.check_circle
                                    : available
                                    ? Icons.radio_button_unchecked
                                    : Icons.block,
                                color: selected ? accent : Colors.black38,
                                size: 20,
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }

            return SizedBox(
              height: MediaQuery.of(sheetContext).size.height * 0.88,
              child: Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 12, 12, 8),
                    child: Row(
                      children: [
                        const Expanded(
                          child: Text(
                            'Phương thức vận chuyển',
                            style: TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(sheetContext),
                          icon: const Icon(Icons.close),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 14),
                    child: Row(
                      children: [
                        modeCard(
                          title: 'Giao hàng tận nơi',
                          subtitle: 'Chọn hãng vận chuyển',
                          icon: Icons.local_shipping_outlined,
                          selected: !pickup,
                          onTap: () => setSheetState(() => pickup = false),
                        ),
                        const SizedBox(width: 8),
                        modeCard(
                          title: 'Lấy hàng chủ động',
                          subtitle: 'Phí vận chuyển 0đ',
                          icon: Icons.store_mall_directory_outlined,
                          selected: pickup,
                          onTap: () => setSheetState(() => pickup = true),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 8),
                  Expanded(
                    child: pickup
                        ? const Center(
                            child: Padding(
                              padding: EdgeInsets.all(24),
                              child: Text(
                                'Bạn chủ động đến nhận đơn. Không tính phí vận chuyển.',
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : ListView(
                            padding: const EdgeInsets.fromLTRB(14, 4, 14, 12),
                            children: [
                              if (_addressCtrl.text.trim().isEmpty)
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 8),
                                  child: Text(
                                    'Nhập địa chỉ nhận hàng để kiểm tra khu vực phục vụ.',
                                    style: TextStyle(color: Colors.black54),
                                  ),
                                ),
                              ..._carriers.entries
                                  .where((entry) => entry.key != 'PICKUP')
                                  .map(carrierCard),
                            ],
                          ),
                  ),
                  SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 8, 14, 12),
                      child: SizedBox(
                        width: double.infinity,
                        child: FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: accent,
                            padding: const EdgeInsets.symmetric(vertical: 14),
                          ),
                          onPressed: _isSubmitting
                              ? null
                              : () => Navigator.pop(
                                  sheetContext,
                                  _ShippingSelection(
                                    pickup: pickup,
                                    carrier: carrier,
                                  ),
                                ),
                          child: const Text('Xác nhận'),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );

    if (selection == null || !mounted) return;
    setState(() {
      _isPickup = selection.pickup;
      if (!selection.pickup) _carrier = selection.carrier;
      _clearPaymentConfirmation();
    });
  }

  Widget _buildCarrierSection(double subtotal) {
    const accent = Color(0xFF00897B);
    final discount = _shippingDiscountAmount(subtotal);
    final netFee = _selectedShippingFee - discount;
    final carrierOutsideArea =
        !_isPickup && !_isCarrierAvailable(_carrier, _addressCtrl.text);

    return Card(
      color: const Color(0xFFF0FAF8),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: const BorderSide(color: Color(0xFF80CBC4)),
      ),
      child: ListTile(
        leading: Icon(
          _carrierIcons[_selectedCarrierCode],
          color: accent,
        ),
        title: Text(
          _selectedCarrierName,
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        subtitle: Text(
          _isPickup
              ? 'Chủ động nhận hàng · Phí vận chuyển 0đ'
              : carrierOutsideArea
              ? 'Ngoài khu vực · Chọn hãng khác để tiếp tục'
              : '${_deliveryEstimate.label} · Phí sau ưu đãi ${_formatVnd(netFee.toDouble())}',
        ),
        trailing: TextButton(
          onPressed: _isSubmitting ? null : () => _openShippingSheet(subtotal),
          child: const Text('Thay đổi'),
        ),
        onTap: _isSubmitting ? null : () => _openShippingSheet(subtotal),
      ),
    );
  }

  Widget _buildPaymentSection(double subtotal) {
    const accent = Color(0xFF00897B);
    final paymentMethod = _safeSelectedPaymentMethod;
    final amount = _paymentAmount(subtotal);
    final confirmed = _isPaymentConfirmed(amount);
    final selectedColor = _paymentColors[paymentMethod]!;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text(
          'Phương thức thanh toán',
          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        RadioGroup<String>(
          groupValue: paymentMethod,
          onChanged: (value) {
            if (!_isSubmitting &&
                value != null &&
                value != paymentMethod) {
              setState(() {
                _selectedPaymentMethod = value;
                _clearPaymentConfirmation();
              });
            }
          },
          child: Column(
            children: _paymentMethods.entries.map((entry) {
              final selected = paymentMethod == entry.key;
              final brandColor = _paymentColors[entry.key]!;
              final badge = _paymentBadges[entry.key];
              return Card(
                margin: const EdgeInsets.only(bottom: 6),
                color: selected
                    ? const Color(0xFFE0F2F1)
                    : Theme.of(context).cardColor,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: BorderSide(
                    color: selected ? accent : Theme.of(context).dividerColor,
                    width: selected ? 1.5 : 1,
                  ),
                ),
                child: RadioListTile<String>(
                  value: entry.key,
                  activeColor: accent,
                  selected: selected,
                  controlAffinity: ListTileControlAffinity.leading,
                  secondary: Container(
                    width: 42,
                    height: 42,
                    decoration: BoxDecoration(
                      color: brandColor.withValues(alpha: 0.12),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(_paymentIcons[entry.key], color: brandColor),
                  ),
                  title: Row(
                    children: [
                      Expanded(
                        child: Text(
                          entry.value,
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                      if (badge != null) ...[
                        const SizedBox(width: 6),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 3,
                          ),
                          decoration: BoxDecoration(
                            color: brandColor.withValues(alpha: 0.12),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            badge,
                            style: TextStyle(
                              color: brandColor,
                              fontSize: 10,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                      if (selected) ...[
                        const SizedBox(width: 6),
                        const Icon(Icons.check_circle, color: accent, size: 20),
                      ],
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          child: Card(
            color: const Color(0xFFF0FAF8),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(14),
              side: const BorderSide(color: accent, width: 1.5),
            ),
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        _paymentIcons[paymentMethod],
                        color: selectedColor,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _paymentMethods[paymentMethod]!,
                          style: const TextStyle(
                            color: accent,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      if (confirmed) const Icon(Icons.verified, color: accent),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(_paymentDescriptions[paymentMethod]!),
                  if (paymentMethod == 'BANK_QR') ...[
                    const SizedBox(height: 10),
                    _buildLinkedBankAccountSelector(),
                  ],
                  const SizedBox(height: 12),
                  Text('Tổng tiền hàng: ${_formatVnd(subtotal)}'),
                  Text(
                    'Voucher giảm giá: -${_formatVnd(_discountAmount(subtotal).toDouble())}',
                  ),
                  Text(
                    'Tổng phí vận chuyển: ${_formatVnd(_selectedShippingFee.toDouble())}',
                  ),
                  Text(
                    'Voucher phí vận chuyển: -${_formatVnd(_shippingDiscountAmount(subtotal).toDouble())}',
                  ),
                  const Divider(height: 20),
                  Text(
                    paymentMethod == 'COD'
                        ? 'Số tiền thanh toán khi nhận hàng: ${_formatVnd(amount.toDouble())}'
                        : 'Tổng cần thanh toán: ${_formatVnd(amount.toDouble())}',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: accent,
                    ),
                  ),
                  if (paymentMethod != 'COD') ...[
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        const Icon(Icons.receipt_long_outlined, size: 20),
                        const SizedBox(width: 6),
                        Expanded(
                          child: SelectableText(
                            'Nội dung tham chiếu: $_paymentReference',
                            style: const TextStyle(fontWeight: FontWeight.w600),
                          ),
                        ),
                        IconButton(
                          tooltip: 'Sao chép mã tham chiếu',
                          onPressed: _copyPaymentReference,
                          icon: const Icon(Icons.copy, color: accent),
                        ),
                      ],
                    ),
                    Text(
                      paymentMethod == 'BANK_QR'
                          ? 'Khi bấm Đặt hàng, bạn sẽ xác thực OTP mô phỏng. Đơn vẫn chờ đối soát chuyển khoản thực tế.'
                          : 'Chọn phương thức chưa đồng nghĩa đã thanh toán. Thanh toán trực tuyến chưa được tích hợp; cửa hàng sẽ hướng dẫn đối soát.',
                      style: const TextStyle(fontSize: 12),
                    ),
                  ],
                  if (paymentMethod != 'BANK_QR') ...[
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed:
                            _isSubmitting ||
                                _isLoadingVoucherEligibility ||
                                confirmed
                            ? null
                            : () {
                                setState(() {
                                  _confirmedPaymentMethod = paymentMethod;
                                  _confirmedPaymentAmount = amount;
                                  _confirmedVoucherCode = _activeVoucherCode;
                                  _confirmedShippingVoucherCode =
                                      _shippingVoucherCode(subtotal);
                                });
                              },
                        icon: Icon(
                          confirmed ? Icons.check_circle : Icons.fact_check,
                        ),
                        label: Text(
                          confirmed
                              ? 'Đã xác nhận phương thức này'
                              : 'Tôi đã kiểm tra / Xác nhận phương thức này',
                        ),
                        style: FilledButton.styleFrom(backgroundColor: accent),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  String _generateBankTransferOtp() =>
      Random.secure().nextInt(1000000).toString().padLeft(6, '0');

  Future<bool> _showBankTransferOtpDialog(
    int amount, {
    required _CheckoutBankAccount? sourceAccount,
  }) async {
    final otpController = TextEditingController();
    var expectedOtp = _generateBankTransferOtp();
    var secondsRemaining = 60;
    String? errorText;
    StateSetter? updateDialog;
    Timer? countdown;

    void startCountdown() {
      countdown?.cancel();
      countdown = Timer.periodic(const Duration(seconds: 1), (timer) {
        if (secondsRemaining <= 0) {
          timer.cancel();
          return;
        }
        updateDialog?.call(() {
          secondsRemaining--;
          if (secondsRemaining == 0) timer.cancel();
        });
      });
    }

    startCountdown();
    try {
      return await showDialog<bool>(
            context: context,
            barrierDismissible: true,
            builder: (dialogContext) => DisposeOnUnmount(
              notifiers: [otpController],
              child: StatefulBuilder(
                builder: (context, setDialogState) {
                updateDialog = setDialogState;

                void verifyOtp() {
                  if (secondsRemaining <= 0) {
                    setDialogState(
                      () => errorText = 'Mã OTP đã hết hạn. Vui lòng gửi lại mã.',
                    );
                  } else if (otpController.text.isEmpty) {
                    setDialogState(() => errorText = 'Vui lòng nhập mã OTP.');
                  } else if (!RegExp(r'^\d{6}$').hasMatch(otpController.text)) {
                    setDialogState(
                      () => errorText = 'Mã OTP phải gồm đủ 6 chữ số.',
                    );
                  } else if (otpController.text != expectedOtp) {
                    setDialogState(() => errorText = 'Mã OTP không chính xác.');
                  } else {
                    Navigator.of(dialogContext).pop(true);
                  }
                }

                return AlertDialog(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(18),
                  ),
                  title: Row(
                    children: [
                      const Icon(
                        Icons.verified_user_outlined,
                        color: Color(0xFF00897B),
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Xác thực chuyển khoản',
                          style: TextStyle(color: Color(0xFF00897B)),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Đóng xác thực',
                        constraints: const BoxConstraints(
                          minWidth: 48,
                          minHeight: 48,
                        ),
                        padding: EdgeInsets.zero,
                        onPressed: () =>
                            Navigator.of(dialogContext).pop(false),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  content: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Text(
                          'Số tiền cần thanh toán: '
                          '${_formatVnd(amount.toDouble())}',
                          style: const TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          sourceAccount == null
                              ? 'Tài khoản thanh toán: Chưa liên kết tài khoản nguồn.'
                              : 'Tài khoản thanh toán: ${sourceAccount.bankName} '
                                    '(*${sourceAccount.last4Account})',
                        ),
                        if (sourceAccount?.branch.isNotEmpty ?? false)
                          Text('Chi nhánh: ${sourceAccount!.branch}'),
                        const SizedBox(height: 6),
                        const Text(
                          'Sau OTP, đơn vẫn chờ đối soát chuyển khoản thực tế.',
                          style: TextStyle(fontSize: 12, color: Colors.black54),
                        ),
                        const SizedBox(height: 14),
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE0F2F1),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            'Mã OTP mô phỏng để kiểm thử: $expectedOtp',
                            style: const TextStyle(
                              color: Color(0xFF00695C),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const SizedBox(height: 14),
                        TextField(
                          controller: otpController,
                          autofocus: true,
                          keyboardType: TextInputType.number,
                          maxLength: 6,
                          textInputAction: TextInputAction.done,
                          inputFormatters: [
                            FilteringTextInputFormatter.digitsOnly,
                            LengthLimitingTextInputFormatter(6),
                          ],
                          decoration: InputDecoration(
                            labelText: 'Mã OTP 6 chữ số',
                            errorText: errorText,
                            border: const OutlineInputBorder(),
                            focusedBorder: const OutlineInputBorder(
                              borderSide: BorderSide(
                                color: Color(0xFF00897B),
                                width: 2,
                              ),
                            ),
                            counterText: '',
                          ),
                          onChanged: (_) {
                            if (errorText != null) {
                              setDialogState(() => errorText = null);
                            }
                          },
                          onSubmitted: (_) => verifyOtp(),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                secondsRemaining > 0
                                    ? 'Mã có hiệu lực: 00:'
                                          '${secondsRemaining.toString().padLeft(2, '0')}'
                                    : 'Mã OTP đã hết hạn',
                                style: TextStyle(
                                  color: secondsRemaining > 0
                                      ? Colors.black54
                                      : Theme.of(context).colorScheme.error,
                                  fontSize: 13,
                                ),
                              ),
                            ),
                            TextButton(
                              onPressed: secondsRemaining > 0
                                  ? null
                                  : () {
                                      expectedOtp = _generateBankTransferOtp();
                                      otpController.clear();
                                      setDialogState(() {
                                        secondsRemaining = 60;
                                        errorText = null;
                                      });
                                      startCountdown();
                                    },
                              child: const Text(
                                'Gửi lại mã',
                                style: TextStyle(color: Color(0xFF00897B)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  actions: [
                    OutlinedButton(
                      onPressed: () =>
                          Navigator.of(dialogContext).pop(false),
                      child: const Text('Hủy / Đổi phương thức'),
                    ),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: const Color(0xFF00897B),
                      ),
                      onPressed: verifyOtp,
                      child: const Text('Xác thực và đặt hàng'),
                    ),
                  ],
                );
              },
            ),
            ),
          ) ??
          false;
    } finally {
      countdown?.cancel();
    }
  }

  Future<void> _submitOrder() async {
    if (_isSubmitting) return;
    if (widget.cartController.isEmpty) {
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Giỏ hàng đang trống.')));
      return;
    }
    if (_isLoadingVoucherEligibility) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Vui lòng đợi kiểm tra điều kiện voucher.'),
        ),
      );
      return;
    }
    if (!_isPickup &&
        _addressCtrl.text.trim().isNotEmpty &&
        !_isCarrierAvailable(_carrier, _addressCtrl.text)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Hãng vận chuyển này ngoài khu vực. Vui lòng chọn hãng khác.'),
        ),
      );
      await _openShippingSheet(widget.cartController.subtotal);
      return;
    }
    final amount = _paymentAmount(widget.cartController.subtotal);
    final paymentMethod = _safeSelectedPaymentMethod;
    if (paymentMethod != 'BANK_QR' && !_isPaymentConfirmed(amount)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hãy kiểm tra và xác nhận phương thức thanh toán trước.',
          ),
        ),
      );
      final sectionContext = _paymentSectionKey.currentContext;
      if (sectionContext != null) {
        await Scrollable.ensureVisible(
          sectionContext,
          duration: const Duration(milliseconds: 350),
          alignment: 0.25,
        );
      }
      return;
    }
    if (!(_formKey.currentState?.validate() ?? false)) return;

    if (paymentMethod == 'BANK_QR' && _isLoadingLinkedBankAccounts) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Đang tải tài khoản ngân hàng, vui lòng thử lại.'),
        ),
      );
      return;
    }
    if (paymentMethod == 'BANK_QR' && _linkedBankAccountsError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Không xác minh được tài khoản ngân hàng. Hãy tải lại danh sách trước.',
          ),
        ),
      );
      return;
    }

    final sourceAccount = paymentMethod == 'BANK_QR'
        ? _selectedLinkedBankAccount
        : null;
    if (paymentMethod == 'BANK_QR' && sourceAccount == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Hãy liên kết hoặc chọn tài khoản ngân hàng trước khi tiếp tục.',
          ),
        ),
      );
      final sectionContext = _paymentSectionKey.currentContext;
      if (sectionContext != null) {
        await Scrollable.ensureVisible(
          sectionContext,
          duration: const Duration(milliseconds: 350),
          alignment: 0.25,
        );
      }
      return;
    }
    if (paymentMethod == 'BANK_QR') {
      final otpVerified = await _showBankTransferOtpDialog(
        amount,
        sourceAccount: sourceAccount,
      );
      if (!otpVerified || !mounted) return;
    }

    final selectedCarrier = _selectedCarrierCode;
    final selectedCarrierName = _selectedCarrierName;
    final selectedShippingFee = _selectedShippingFee;
    final shippingDiscount = _shippingDiscountAmount(
      widget.cartController.subtotal,
    );
    final shippingVoucherCode = _shippingVoucherCode(
      widget.cartController.subtotal,
    );
    final deliveryEstimate = estimateDeliveryRoute(
      _addressCtrl.text,
      now: DateTime.now(),
    );
    setState(() => _isSubmitting = true);
    try {
      final draftItems = widget.cartController.items
          .map(
            (e) => OrderDraftItem(sanPhamId: e.product.id, soLuong: e.quantity),
          )
          .toList();
      final orderNote = [
        _noteCtrl.text.trim(),
        if (paymentMethod == 'BANK_QR') ...[
          '[paymentMethod=$paymentMethod]',
          '[otpVerifiedAtLocal=true]',
          '[reconciliationStatus=pending_verification]',
          'Chuyển khoản đang chờ đối soát thực tế.',
          if (sourceAccount != null)
            '[bankName=${sourceAccount.bankName}]',
          if (sourceAccount != null)
            '[last4Account=${sourceAccount.last4Account}]',
          if (sourceAccount != null)
            '[isDefault=${sourceAccount.isDefault}]',
        ],
      ].where((part) => part.isNotEmpty).join(' · ');

      final response = await _orderService.createOrder(
        nguoiNhan: _receiverCtrl.text,
        soDienThoaiNhan: _phoneCtrl.text,
        diaChiGiao: _addressCtrl.text,
        ngayGiaoDuKien: _deliveryDate,
        khungGioGiao: _timeSlot,
        donViVanChuyen: selectedCarrier,
        donViVanChuyenTen: selectedCarrierName,
        deliveryEstimate: deliveryEstimate,
        phuongThucThanhToan: paymentMethod,
        maThamChieuThanhToan: _paymentReference,
        tienHang: widget.cartController.subtotal.round(),
        tienGiamGia: _discountAmount(widget.cartController.subtotal),
        phiGiaoHang: selectedShippingFee,
        shippingDiscountAmount: shippingDiscount,
        maVoucherPhiShip: shippingVoucherCode,
        tongThanhToan: amount,
        tyLeVoucher: _activeVoucherRate,
        maVoucher: _activeVoucherCode,
        khuyenMaiId: null,
        ghiChu: orderNote,
        items: draftItems,
      );

      widget.cartController.clear();
      if (!mounted) return;
      setState(_clearPaymentConfirmation);

      String orderCode = '';
      if (response is Map<String, dynamic>) {
        final donHang = response['donHang'] ?? response['data'];
        if (donHang is Map<String, dynamic>) {
          orderCode =
              (donHang['ma_don_hang'] ??
                      donHang['ma_don'] ??
                      donHang['id'] ??
                      '')
                  .toString();
        }
      }

      final successMessage = paymentMethod == 'BANK_QR'
          ? orderCode.isNotEmpty
                ? 'Đơn $orderCode đã tạo; OTP mô phỏng được xác nhận, đang chờ đối soát ngân hàng.'
                : 'Đơn đã tạo; OTP mô phỏng được xác nhận, đang chờ đối soát ngân hàng.'
          : orderCode.isNotEmpty
          ? 'Đặt đơn thành công ($orderCode).'
          : 'Đặt đơn thành công.';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(successMessage)),
      );
      widget.onOrderSuccess?.call();
      if (mounted) await _loadVoucherEligibility();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
      if (e.message.toLowerCase().contains('voucher')) {
        await _loadVoucherEligibility();
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể gửi đơn hàng, thử lại sau.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  String _formatVnd(double value) {
    final rounded = value.round().toString();
    final buf = StringBuffer();
    for (int i = 0; i < rounded.length; i++) {
      if (i > 0 && (rounded.length - i) % 3 == 0) buf.write('.');
      buf.write(rounded[i]);
    }
    return '${buf.toString()}đ';
  }

  Widget _buildBottomCheckoutBar(double subtotal) {
    final savings = _discountAmount(subtotal) + _shippingDiscountAmount(subtotal);
    const accent = Color(0xFF00897B);

    return Material(
      elevation: 10,
      color: Theme.of(context).colorScheme.surface,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Tổng cộng', style: TextStyle(fontSize: 12)),
                    Text(
                      _formatVnd(_grandTotal(subtotal).toDouble()),
                      style: const TextStyle(
                        color: accent,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    Text(
                      'Tiết kiệm ${_formatVnd(savings.toDouble())}',
                      style: const TextStyle(
                        color: accent,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              FilledButton(
                onPressed: _isSubmitting || _isLoadingVoucherEligibility
                    ? null
                    : _submitOrder,
                style: FilledButton.styleFrom(
                  backgroundColor: accent,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 22,
                    vertical: 14,
                  ),
                ),
                child: _isSubmitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : Text(_isPickup ? 'Đặt đơn lấy hàng' : 'Đặt hàng'),
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.cartController,
      builder: (context, _) {
        final cart = widget.cartController;
        if (cart.isEmpty) {
          return const Center(
            child: Text('Giỏ hàng đang trống. Hãy chọn sản phẩm để đặt giao.'),
          );
        }
        _startProfilePrefill();

        return Column(
          children: [
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
            const Text(
              'Sản phẩm trong giỏ',
              style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 8),
            ListView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: cart.items.length,
              itemBuilder: (context, index) {
                final item = cart.items[index];
                return Card(
                  margin: const EdgeInsets.only(bottom: 8),
                  child: ListTile(
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: ProductNetworkImage(
                        imageUrl: item.product.hinhAnhUrl,
                        height: 56,
                        width: 56,
                      ),
                    ),
                    title: Text(item.product.tenSanPham),
                    subtitle: Text('Tạm tính: ${_formatVnd(item.subtotal)}'),
                    trailing: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        IconButton(
                          onPressed: _isSubmitting
                              ? null
                              : () {
                                  cart.updateQuantity(
                                    item.product.id,
                                    item.quantity - 1,
                                  );
                                  setState(_clearPaymentConfirmation);
                                },
                          icon: const Icon(Icons.remove),
                        ),
                        Text('${item.quantity}'),
                        IconButton(
                          onPressed: _isSubmitting
                              ? null
                              : () {
                                  cart.updateQuantity(
                                    item.product.id,
                                    item.quantity + 1,
                                  );
                                  setState(_clearPaymentConfirmation);
                                },
                          icon: const Icon(Icons.add),
                        ),
                        IconButton(
                          onPressed: _isSubmitting
                              ? null
                              : () {
                                  cart.removeProduct(item.product.id);
                                  setState(_clearPaymentConfirmation);
                                },
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
            const SizedBox(height: 8),
            Text(
              'Tiền hàng: ${_formatVnd(cart.subtotal)}',
              style: const TextStyle(fontWeight: FontWeight.w600),
            ),
            const Divider(height: 28),
            Form(
              key: _formKey,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Thông tin nhận hàng',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 12),
                  if (_isLoadingProfile)
                    const LinearProgressIndicator(minHeight: 2),
                  if (_profilePrefillMessage != null) ...[
                    const SizedBox(height: 6),
                    Text(
                      'Không tự điền được thông tin tài khoản. Bạn có thể nhập thủ công. '
                      '$_profilePrefillMessage',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                  ],
                  TextFormField(
                    controller: _receiverCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tên người nhận *',
                      border: OutlineInputBorder(),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Vui lòng nhập tên người nhận.'
                        : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneCtrl,
                    keyboardType: TextInputType.phone,
                    decoration: const InputDecoration(
                      labelText: 'Số điện thoại nhận *',
                      border: OutlineInputBorder(),
                    ),
                    validator: _validatePhone,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _addressCtrl,
                    decoration: InputDecoration(
                      labelText: _isPickup
                          ? 'Địa chỉ liên hệ *'
                          : 'Địa chỉ giao hàng chi tiết *',
                      hintText: _isPickup
                          ? 'Địa chỉ liên hệ của người nhận'
                          : 'Số nhà, đường, phường/xã, quận/huyện...',
                      border: OutlineInputBorder(),
                      suffixIcon: _addressCtrl.text.isEmpty
                          ? null
                          : IconButton(
                              tooltip: 'Xóa địa chỉ',
                              icon: const Icon(Icons.close),
                              onPressed: _isSubmitting
                                  ? null
                                  : () {
                                      _addressCtrl.clear();
                                      _onAddressChanged('');
                                    },
                            ),
                    ),
                    onChanged: _onAddressChanged,
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'Vui lòng nhập địa chỉ giao hàng.'
                        : null,
                  ),
                  ..._buildAddressSuggestionWidgets(),
                  const SizedBox(height: 12),
                  if (_isPickup)
                    const Card(
                      child: ListTile(
                        leading: Icon(
                          Icons.store_mall_directory_outlined,
                          color: Color(0xFF00897B),
                        ),
                        title: Text('Lấy hàng chủ động · Phí vận chuyển 0đ'),
                        subtitle: Text(
                          'Bạn sẽ chủ động đến nhận đơn theo thời gian đã chọn.',
                        ),
                      ),
                    )
                  else
                    _buildDeliveryEstimateCard(),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _isSubmitting ? null : _selectDeliveryDate,
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      '${_isPickup ? 'Ngày nhận' : 'Ngày giao'}: ${DateFormat('dd/MM/yyyy').format(_deliveryDate)}',
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _timeSlot,
                    decoration: InputDecoration(
                      labelText: _isPickup ? 'Khung giờ nhận' : 'Khung giờ giao',
                      border: OutlineInputBorder(),
                    ),
                    items: _timeSlots
                        .map((s) => DropdownMenuItem(value: s, child: Text(s)))
                        .toList(),
                    onChanged: _isSubmitting
                        ? null
                        : (v) {
                            if (v != null) setState(() => _timeSlot = v);
                          },
                  ),
                  const SizedBox(height: 12),
                  _buildCarrierSection(cart.subtotal),
                  const SizedBox(height: 12),
                  _buildVoucherSection(),
                  _buildShippingVoucherSection(cart.subtotal),
                  _buildPriceSummary(cart.subtotal),
                  KeyedSubtree(
                    key: _paymentSectionKey,
                    child: _buildPaymentSection(cart.subtotal),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _noteCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Ghi chú giao hàng (tùy chọn)',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
              ),
            ),
                ],
              ),
            ),
            _buildBottomCheckoutBar(cart.subtotal),
          ],
        );
      },
    );
  }
}
