import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/dispose_on_unmount.dart';
import 'add_bank_account_screen.dart';
import 'add_credit_card_screen.dart';
import 'select_bank_screen.dart';

class PaymentMethodsScreen extends StatefulWidget {
  final String userId;

  const PaymentMethodsScreen({super.key, required this.userId});

  @override
  State<PaymentMethodsScreen> createState() => _PaymentMethodsScreenState();
}

class _PaymentMethodsScreenState extends State<PaymentMethodsScreen> {
  static const _accent = Color(0xFF00897B);
  static const _background = Color(0xFFF5F5F5);
  static const _banks = availableBanks;

  List<_SavedCreditCard> _creditCards = [];
  List<_NapasCard> _napasCards = [];
  List<_LinkedBankAccount> _bankAccounts = [];
  bool _isLoading = true;
  String? _loadError;

  String get _storageKey => 'payment_methods_${widget.userId}';

  @override
  void initState() {
    super.initState();
    _loadPaymentMethods();
  }

  Future<void> _loadPaymentMethods() async {
    setState(() {
      _isLoading = true;
      _loadError = null;
    });
    try {
      final preferences = await SharedPreferences.getInstance();
      final stored = preferences.getString(_storageKey);
      if (stored == null) {
        final cards = <_SavedCreditCard>[];
        final napasCards = [
          _NapasCard(
            id: 'seed-napas-vcb',
            bankName: 'Vietcombank',
            lastFour: '2010',
            holderName: 'NGUYEN VAN A',
            isDefault: true,
          ),
        ];
        final accounts = [
          _LinkedBankAccount(
            id: _newBankAccountId(),
            bankCode: 'VCB',
            bankName: 'Vietcombank',
            branch: 'CN TP.HCM',
            holderName: 'NGUYEN VAN A',
            last4Account: '8306',
            maskedCccd: '********1234',
            isDefault: true,
          ),
        ];
        final saved = await preferences.setString(
          _storageKey,
          _encodePaymentMethods(cards, napasCards, accounts),
        );
        if (!saved) throw StateError('Không thể khởi tạo phương thức mẫu.');
        if (!mounted) return;
        setState(() {
          _creditCards = cards;
          _napasCards = napasCards;
          _bankAccounts = accounts;
          _isLoading = false;
        });
        return;
      }

      final decoded = _asJsonObject(jsonDecode(stored));
      final cards = _decodeList<_SavedCreditCard>(
        decoded['creditCards'],
        _SavedCreditCard.fromJson,
      );
      final napasCards = _decodeList<_NapasCard>(
        decoded['napasCards'],
        _NapasCard.fromJson,
      );
      final accounts = _decodeList<_LinkedBankAccount>(
        decoded['bankAccounts'],
        _LinkedBankAccount.fromJson,
      );
      final normalized = _encodePaymentMethods(cards, napasCards, accounts);
      if (normalized != stored) {
        final migrated = await preferences.setString(_storageKey, normalized);
        if (!migrated) {
          throw StateError('Không thể chuẩn hóa dữ liệu tài khoản ngân hàng.');
        }
      }
      if (!mounted) return;
      setState(() {
        _creditCards = cards;
        _napasCards = napasCards;
        _bankAccounts = accounts;
        _isLoading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _loadError = 'Không tải được phương thức thanh toán: $error';
        _isLoading = false;
      });
    }
  }

  List<T> _decodeList<T>(
    Object? value,
    T Function(Object?) fromJson,
  ) {
    if (value is! List) {
      throw const FormatException('Danh sách thanh toán không hợp lệ.');
    }
    return value.map(fromJson).toList();
  }

  String _encodePaymentMethods(
    List<_SavedCreditCard> cards,
    List<_NapasCard> napasCards,
    List<_LinkedBankAccount> accounts,
  ) {
    return jsonEncode({
      'creditCards': cards.map((item) => item.toJson()).toList(),
      'napasCards': napasCards.map((item) => item.toJson()).toList(),
      'bankAccounts': accounts.map((item) => item.toJson()).toList(),
    });
  }

  Future<void> _savePaymentMethods({
    List<_SavedCreditCard>? creditCards,
    List<_NapasCard>? napasCards,
    List<_LinkedBankAccount>? bankAccounts,
  }) async {
    final nextCards = creditCards ?? _creditCards;
    final nextNapasCards = napasCards ?? _napasCards;
    final nextBankAccounts = bankAccounts ?? _bankAccounts;
    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _storageKey,
      _encodePaymentMethods(nextCards, nextNapasCards, nextBankAccounts),
    );
    if (!saved) throw StateError('Không thể lưu phương thức thanh toán.');
    if (!mounted) return;
    setState(() {
      _creditCards = nextCards;
      _napasCards = nextNapasCards;
      _bankAccounts = nextBankAccounts;
    });
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Phương thức thanh toán'),
        backgroundColor: _background,
        foregroundColor: Colors.black87,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator(color: _accent))
          : _loadError != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(_loadError!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _loadPaymentMethods,
                      child: const Text('Thử tải lại'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 28),
              children: [
                _buildCreditCardSection(),
                _buildNapasSection(),
                _buildBankAccountSection(),
              ],
            ),
    );
  }

  Widget _section({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Icon(icon, color: _accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
          ),
          ...children,
          const SizedBox(height: 6),
        ],
      ),
    );
  }

  Widget _buildCreditCardSection() {
    return _section(
      title: 'Thẻ Tín dụng/Ghi nợ',
      icon: Icons.credit_card,
      children: [
        if (_creditCards.isEmpty)
          const _EmptyPaymentHint(message: 'Chưa có thẻ tín dụng hoặc ghi nợ.')
        else
          for (final card in _creditCards)
            _paymentTile(
              icon: Icons.credit_card,
              title: '${card.brand}  ••••  ${card.lastFour}',
              subtitle: 'Thẻ tín dụng / ghi nợ',
              isDefault: card.isDefault,
              onTap: () => _showCreditCardDetails(card),
            ),
        _addButton(
          label: 'Thêm thẻ mới',
          onPressed: _addCreditCard,
        ),
      ],
    );
  }

  Widget _buildNapasSection() {
    return _section(
      title: 'Thẻ nội địa NAPAS',
      icon: Icons.account_balance,
      children: [
        if (_napasCards.isEmpty)
          const _EmptyPaymentHint(message: 'Chưa có thẻ nội địa NAPAS.')
        else
          for (final card in _napasCards)
            _paymentTile(
              icon: Icons.account_balance,
              title: card.bankName,
              subtitle: '*${card.lastFour}',
              isDefault: card.isDefault,
              onTap: () => _showNapasDetails(card),
            ),
        _addButton(
          label: 'Thêm thẻ NAPAS mới',
          onPressed: _addNapasCard,
        ),
      ],
    );
  }

  Widget _buildBankAccountSection() {
    return _section(
      title: 'Ngân hàng liên kết',
      icon: Icons.account_balance_wallet_outlined,
      children: [
        if (_bankAccounts.isEmpty)
          const _EmptyPaymentHint(message: 'Chưa có tài khoản ngân hàng.')
        else
          for (final account in _bankAccounts)
            _paymentTile(
              icon: Icons.account_balance,
              title: account.displayName,
              subtitle: [
                if (account.holderName.isNotEmpty) account.holderName,
                if (account.branch.isNotEmpty) account.branch,
                '*${account.last4Account}',
              ].join(' · '),
              isDefault: account.isDefault,
              isVerified: account.isVerified,
              onTap: () => _showBankAccountDetails(account),
            ),
        _addButton(
          label: 'Thêm tài khoản ngân hàng',
          onPressed: _addBankAccount,
        ),
      ],
    );
  }

  Widget _paymentTile({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isDefault,
    required VoidCallback onTap,
    bool isVerified = false,
  }) {
    final badges = <Widget>[
      if (isVerified) _badge('Đã xác minh', const Color(0xFFE8F5E9), _accent),
      if (isDefault) _badge('MẶC ĐỊNH', const Color(0xFFE0F2F1), _accent),
    ];
    return Column(
      children: [
        ListTile(
          leading: CircleAvatar(
            backgroundColor: const Color(0xFFE0F2F1),
            child: Icon(icon, color: _accent),
          ),
          title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
          subtitle: Text(subtitle),
          trailing: badges.isEmpty
              ? const Icon(Icons.chevron_right)
              : Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: badges,
                ),
          onTap: onTap,
        ),
        const Divider(height: 1, indent: 72),
      ],
    );
  }

  Widget _badge(String label, Color background, Color foreground) {
    return Container(
      margin: const EdgeInsets.only(bottom: 3),
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(5),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: foreground,
          fontSize: 9,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _addButton({required String label, required VoidCallback onPressed}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 8),
      child: OutlinedButton.icon(
        style: OutlinedButton.styleFrom(
          foregroundColor: _accent,
          side: const BorderSide(color: _accent),
        ),
        onPressed: onPressed,
        icon: const Icon(Icons.add),
        label: Text(label),
      ),
    );
  }

  void _showCreditCardDetails(_SavedCreditCard card) {
    _showDetailsSheet(
      title: '${card.brand}  ••••  ${card.lastFour}',
      subtitle: [
        'Thẻ tín dụng / ghi nợ',
        if (card.holderName.isNotEmpty) card.holderName,
      ].join('\n'),
      isDefault: card.isDefault,
      actions: (sheetContext) => [
        if (!card.isDefault)
          _detailAction(
            icon: Icons.check_circle_outline,
            title: 'Đặt làm mặc định',
            onTap: () {
              Navigator.pop(sheetContext);
              _setDefaultCreditCard(card.id);
            },
          ),
        _detailAction(
          icon: Icons.delete_outline,
          title: 'Xóa thẻ',
          isDestructive: true,
          onTap: () {
            Navigator.pop(sheetContext);
            _removeCreditCard(card);
          },
        ),
      ],
    );
  }

  void _showNapasDetails(_NapasCard card) {
    _showDetailsSheet(
      title: card.bankName,
      subtitle: 'Thẻ nội địa NAPAS  •  *${card.lastFour}',
      isDefault: card.isDefault,
      actions: (sheetContext) => [
        if (!card.isDefault)
          _detailAction(
            icon: Icons.check_circle_outline,
            title: 'Đặt làm mặc định',
            onTap: () {
              Navigator.pop(sheetContext);
              _setDefaultNapasCard(card.id);
            },
          ),
        _detailAction(
          icon: Icons.delete_outline,
          title: 'Xóa thẻ',
          isDestructive: true,
          onTap: () {
            Navigator.pop(sheetContext);
            _removeNapasCard(card);
          },
        ),
      ],
    );
  }

  void _showBankAccountDetails(_LinkedBankAccount account) {
    _showDetailsSheet(
      title: account.displayName,
      subtitle: [
        'Tài khoản  •  *${account.last4Account}',
        if (account.holderName.isNotEmpty) account.holderName,
        if (account.branch.isNotEmpty) account.branch,
      ].join('\n'),
      isDefault: account.isDefault,
      isVerified: account.isVerified,
      actions: (sheetContext) => [
        if (!account.isDefault)
          _detailAction(
            icon: Icons.check_circle_outline,
            title: 'Đặt làm mặc định',
            onTap: () {
              Navigator.pop(sheetContext);
              _setDefaultBankAccount(account.id);
            },
          ),
        _detailAction(
          icon: Icons.verified_outlined,
          title: 'Xem trạng thái xác minh',
          onTap: () {
            Navigator.pop(sheetContext);
            _showVerificationStatus(account);
          },
        ),
        _detailAction(
          icon: Icons.link_off,
          title: 'Hủy liên kết',
          isDestructive: true,
          onTap: () {
            Navigator.pop(sheetContext);
            _removeBankAccount(account);
          },
        ),
      ],
    );
  }

  void _showDetailsSheet({
    required String title,
    required String subtitle,
    required bool isDefault,
    required List<Widget> Function(BuildContext sheetContext) actions,
    bool isVerified = false,
  }) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const CircleAvatar(
                  backgroundColor: Color(0xFFE0F2F1),
                  child: Icon(Icons.account_balance_wallet, color: _accent),
                ),
                title: Text(title),
                subtitle: Text(subtitle),
                trailing: isDefault
                    ? _badge('MẶC ĐỊNH', const Color(0xFFE0F2F1), _accent)
                    : null,
              ),
              if (isVerified)
                const Padding(
                  padding: EdgeInsets.only(bottom: 8),
                  child: Text(
                    'Trạng thái: Đã xác minh',
                    style: TextStyle(color: _accent),
                  ),
                ),
              ...actions(sheetContext),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailAction({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return ListTile(
      leading: Icon(icon, color: isDestructive ? Colors.red : _accent),
      title: Text(
        title,
        style: TextStyle(color: isDestructive ? Colors.red : Colors.black87),
      ),
      onTap: onTap,
    );
  }

  void _showVerificationStatus(_LinkedBankAccount account) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Trạng thái xác minh'),
        content: Text(
          account.isVerified
              ? 'Tài khoản ${account.bankCode} • *${account.last4Account} '
                    'đã xác minh. CCCD đối chiếu: ${account.maskedCccd}.'
              : 'Tài khoản ${account.bankCode} • *${account.last4Account} '
                    'chưa được xác minh.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Future<bool> _confirmRemoval(String title, String message) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text(title),
            content: Text(message),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Giữ lại'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: Colors.red),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Xác nhận'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _setDefaultCreditCard(String id) async {
    try {
      await _savePaymentMethods(
        creditCards: [
          for (final card in _creditCards)
            card.copyWith(isDefault: card.id == id),
        ],
      );
      _showMessage('Đã đặt thẻ làm phương thức mặc định.');
    } catch (error) {
      _showMessage('Không cập nhật được thẻ mặc định: $error');
    }
  }

  Future<void> _setDefaultNapasCard(String id) async {
    try {
      await _savePaymentMethods(
        napasCards: [
          for (final card in _napasCards)
            card.copyWith(isDefault: card.id == id),
        ],
      );
      _showMessage('Đã đặt thẻ NAPAS làm mặc định.');
    } catch (error) {
      _showMessage('Không cập nhật được thẻ NAPAS: $error');
    }
  }

  Future<void> _setDefaultBankAccount(String id) async {
    try {
      await _savePaymentMethods(
        bankAccounts: [
          for (final account in _bankAccounts)
            account.copyWith(isDefault: account.id == id),
        ],
      );
      _showMessage('Đã đặt tài khoản ngân hàng làm mặc định.');
    } catch (error) {
      _showMessage('Không cập nhật được tài khoản mặc định: $error');
    }
  }

  Future<void> _removeCreditCard(_SavedCreditCard card) async {
    final confirmed = await _confirmRemoval(
      'Xóa thẻ?',
      'Bạn có chắc muốn xóa thẻ ${card.brand} •••• ${card.lastFour}?',
    );
    if (!confirmed) return;
    final remaining = _creditCards.where((item) => item.id != card.id).toList();
    if (card.isDefault && remaining.isNotEmpty) {
      remaining[0] = remaining[0].copyWith(isDefault: true);
    }
    try {
      await _savePaymentMethods(creditCards: remaining);
      _showMessage('Đã xóa thẻ.');
    } catch (error) {
      _showMessage('Không xóa được thẻ: $error');
    }
  }

  Future<void> _removeNapasCard(_NapasCard card) async {
    final confirmed = await _confirmRemoval(
      'Xóa thẻ NAPAS?',
      'Bạn có chắc muốn xóa thẻ ${card.bankName} • *${card.lastFour}?',
    );
    if (!confirmed) return;
    final remaining = _napasCards.where((item) => item.id != card.id).toList();
    if (card.isDefault && remaining.isNotEmpty) {
      remaining[0] = remaining[0].copyWith(isDefault: true);
    }
    try {
      await _savePaymentMethods(napasCards: remaining);
      _showMessage('Đã xóa thẻ NAPAS.');
    } catch (error) {
      _showMessage('Không xóa được thẻ NAPAS: $error');
    }
  }

  Future<void> _removeBankAccount(_LinkedBankAccount account) async {
    final confirmed = await _confirmRemoval(
      'Hủy liên kết ngân hàng?',
      'Bạn có chắc muốn hủy liên kết ${account.bankCode} • *${account.last4Account}?',
    );
    if (!confirmed) return;
    final remaining = _bankAccounts
        .where((item) => item.id != account.id)
        .toList();
    if (account.isDefault && remaining.isNotEmpty) {
      remaining[0] = remaining[0].copyWith(isDefault: true);
    }
    try {
      await _savePaymentMethods(bankAccounts: remaining);
      _showMessage('Đã hủy liên kết tài khoản ngân hàng.');
    } catch (error) {
      _showMessage('Không hủy được liên kết ngân hàng: $error');
    }
  }

  Future<void> _addCreditCard() async {
    try {
      final details = await Navigator.of(context).push<CreditCardDetails>(
        MaterialPageRoute<CreditCardDetails>(
          builder: (_) => AddCreditCardScreen(userId: widget.userId),
        ),
      );
      if (!mounted || details == null) return;
      final card = _SavedCreditCard(
        id: details.id,
        brand: details.brand,
        lastFour: details.lastFour,
        holderName: details.holderName,
        billingAddress: details.billingAddress,
        isDefault: !_creditCards.any((item) => item.isDefault),
      );
      await _savePaymentMethods(
        creditCards: [..._creditCards, card],
      );
      _showMessage('Đã lưu thẻ; chỉ thông tin cần thiết được lưu.');
    } catch (error) {
      _showMessage('Không thêm được thẻ: $error');
    }
  }

  Future<void> _addNapasCard() async {
    final numberController = TextEditingController();
    final holderController = TextEditingController();
    var bankCode = _banks.first.code;
    String? error;
    try {
      final card = await showModalBottomSheet<_NapasCard>(
        context: context,
        isScrollControlled: true,
        showDragHandle: true,
        builder: (sheetContext) => DisposeOnUnmount(
          notifiers: [numberController, holderController],
          child: StatefulBuilder(
            builder: (sheetContext, setSheetState) => SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                18,
                8,
                18,
                MediaQuery.of(sheetContext).viewInsets.bottom + 18,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Thêm thẻ nội địa NAPAS',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 14),
                    _bankDropdown(
                      bankCode: bankCode,
                      onChanged: (value) =>
                          setSheetState(() => bankCode = value),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: numberController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(19),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Số thẻ',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextField(
                      controller: holderController,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(
                        labelText: 'Tên chủ thẻ',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    if (error != null) ...[
                      const SizedBox(height: 8),
                      Text(
                        error!,
                        style: TextStyle(color: Colors.red.shade700),
                      ),
                    ],
                    const SizedBox(height: 14),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                      ),
                      onPressed: () {
                        final number = numberController.text.trim();
                        final holder = holderController.text.trim();
                        if (!RegExp(r'^\d{16,19}$').hasMatch(number)) {
                          setSheetState(
                            () => error = 'Số thẻ phải gồm 16–19 chữ số.',
                          );
                          return;
                        }
                        if (holder.isEmpty) {
                          setSheetState(
                            () => error = 'Vui lòng nhập tên chủ thẻ.',
                          );
                          return;
                        }
                        final bank = _bankForCode(bankCode);
                        Navigator.pop(
                          sheetContext,
                          _NapasCard(
                            id: 'napas-${DateTime.now().microsecondsSinceEpoch}',
                            bankName: bank.name,
                            lastFour: number.substring(number.length - 4),
                            holderName: holder,
                            isDefault: _napasCards.isEmpty,
                          ),
                        );
                      },
                      child: const Text('Lưu thẻ NAPAS'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
        ),
      );
      if (card == null) return;
      await _savePaymentMethods(
        napasCards: [
          ..._napasCards,
          card.copyWith(
            isDefault: !_napasCards.any((item) => item.isDefault),
          ),
        ],
      );
      _showMessage('Đã lưu thẻ NAPAS; chỉ bốn số cuối được lưu.');
    } catch (error) {
      _showMessage('Không thêm được thẻ NAPAS: $error');
    }
  }

  Future<void> _addBankAccount() async {
    final selectedBank = await Navigator.of(context).push<BankOption>(
      MaterialPageRoute<BankOption>(
        builder: (_) => SelectBankScreen(selectedBank: _banks.first),
      ),
    );
    if (selectedBank == null || !mounted) return;
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AddBankAccountScreen(
          initialBank: selectedBank,
          onSave: _saveNewBankAccount,
        ),
      ),
    );
  }

  Future<void> _saveNewBankAccount(BankAccountDetails details) async {
    final account = _LinkedBankAccount(
      id: _newBankAccountId(),
      bankCode: details.bankCode,
      bankName: details.bankName,
      branch: details.branch,
      holderName: details.holderName,
      last4Account: details.last4Account,
      maskedCccd: details.maskedCccd,
      isDefault:
          details.isDefault || !_bankAccounts.any((item) => item.isDefault),
    );
    final nextAccounts = [
      for (final existing in _bankAccounts)
        existing.copyWith(isDefault: account.isDefault ? false : null),
      account,
    ];
    await _savePaymentMethods(bankAccounts: nextAccounts);
    _showMessage('Đã lưu tài khoản; số tài khoản và CCCD đầy đủ không được lưu.');
  }

  Widget _bankDropdown({
    required String bankCode,
    required ValueChanged<String> onChanged,
  }) {
    return DropdownButtonFormField<String>(
      initialValue: bankCode,
      decoration: const InputDecoration(
        labelText: 'Ngân hàng',
        border: OutlineInputBorder(),
      ),
      items: [
        for (final bank in _banks)
          DropdownMenuItem(
            value: bank.code,
            child: Text('${bank.code} - ${bank.name}'),
          ),
      ],
      onChanged: (value) {
        if (value != null) onChanged(value);
      },
    );
  }

  BankOption _bankForCode(String code) =>
      _banks.firstWhere((bank) => bank.code == code);
}

class _SavedCreditCard {
  final String id;
  final String brand;
  final String lastFour;
  final String holderName;
  final String billingAddress;
  final bool isDefault;

  const _SavedCreditCard({
    required this.id,
    required this.brand,
    required this.lastFour,
    this.holderName = '',
    this.billingAddress = '',
    required this.isDefault,
  });

  _SavedCreditCard copyWith({bool? isDefault}) => _SavedCreditCard(
    id: id,
    brand: brand,
    lastFour: lastFour,
    holderName: holderName,
    billingAddress: billingAddress,
    isDefault: isDefault ?? this.isDefault,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'brand': brand,
    'lastFour': lastFour,
    'holderName': holderName,
    'billingAddress': billingAddress,
    'isDefault': isDefault,
  };

  factory _SavedCreditCard.fromJson(Object? value) {
    final json = _asJsonObject(value);
    return _SavedCreditCard(
      id: _requiredString(json, 'id'),
      brand: _requiredString(json, 'brand'),
      lastFour: _requiredString(json, 'lastFour'),
      holderName: json['holderName'] is String
          ? json['holderName'] as String
          : '',
      billingAddress: json['billingAddress'] is String
          ? json['billingAddress'] as String
          : '',
      isDefault: json['isDefault'] == true,
    );
  }
}

class _NapasCard {
  final String id;
  final String bankName;
  final String lastFour;
  final String holderName;
  final bool isDefault;

  const _NapasCard({
    required this.id,
    required this.bankName,
    required this.lastFour,
    required this.holderName,
    required this.isDefault,
  });

  _NapasCard copyWith({bool? isDefault}) => _NapasCard(
    id: id,
    bankName: bankName,
    lastFour: lastFour,
    holderName: holderName,
    isDefault: isDefault ?? this.isDefault,
  );

  Map<String, Object?> toJson() => {
    'id': id,
    'bankName': bankName,
    'lastFour': lastFour,
    'holderName': holderName,
    'isDefault': isDefault,
  };

  factory _NapasCard.fromJson(Object? value) {
    final json = _asJsonObject(value);
    return _NapasCard(
      id: _requiredString(json, 'id'),
      bankName: _requiredString(json, 'bankName'),
      lastFour: _requiredString(json, 'lastFour'),
      holderName: _requiredString(json, 'holderName'),
      isDefault: json['isDefault'] == true,
    );
  }
}

class _LinkedBankAccount {
  final String id;
  final String bankCode;
  final String bankName;
  final String branch;
  final String holderName;
  final String last4Account;
  final String maskedCccd;
  final bool isDefault;

  const _LinkedBankAccount({
    required this.id,
    required this.bankCode,
    required this.bankName,
    required this.branch,
    required this.holderName,
    required this.last4Account,
    required this.maskedCccd,
    required this.isDefault,
  });

  bool get isVerified => maskedCccd.isNotEmpty;

  String get displayName {
    final bank = availableBanks.firstWhere(
      (option) => option.code == bankCode,
      orElse: () => BankOption(
        code: bankCode,
        name: bankName,
        fullName: bankName,
        badgeColor: Colors.blueGrey,
      ),
    );
    return '$bankCode - ${bank.fullName}';
  }

  _LinkedBankAccount copyWith({bool? isDefault}) =>
      _LinkedBankAccount(
        id: id,
        bankCode: bankCode,
        bankName: bankName,
        branch: branch,
        holderName: holderName,
        last4Account: last4Account,
        maskedCccd: maskedCccd,
        isDefault: isDefault ?? this.isDefault,
      );

  Map<String, Object?> toJson() => {
    'id': id,
    'bankCode': bankCode,
    'bankName': bankName,
    'branch': branch,
    'holderName': holderName,
    'last4Account': last4Account,
    'maskedCccd': maskedCccd,
    'isDefault': isDefault,
  };

  factory _LinkedBankAccount.fromJson(Object? value) {
    final json = _asJsonObject(value);
    final code = _requiredString(json, 'bankCode');
    final bank = availableBanks.firstWhere(
      (option) => option.code == code,
      orElse: () => BankOption(
        code: code,
        name: _stringOrDefault(json['bankName'], code),
        fullName: _stringOrDefault(json['bankName'], code),
        badgeColor: Colors.blueGrey,
      ),
    );
    final lastFour = _stringOrDefault(
      json['last4Account'],
      _stringOrDefault(json['lastFour'], ''),
    );
    final storedId = _stringOrDefault(json['id'], '').trim();
    if (lastFour.isEmpty) {
      throw const FormatException('Thiếu 4 số cuối tài khoản ngân hàng.');
    }
    final oldVerified = json['isVerified'] == true;
    return _LinkedBankAccount(
      id: storedId.isEmpty ? _newBankAccountId() : storedId,
      bankCode: code,
      bankName: bank.name,
      branch: _stringOrDefault(
        json['branch'],
        json['id'] == 'seed-account-vcb' ? 'CN TP.HCM' : '',
      ),
      holderName: _stringOrDefault(json['holderName'], ''),
      last4Account: lastFour,
      maskedCccd: _stringOrDefault(
        json['maskedCccd'],
        oldVerified ? '********1234' : '',
      ),
      isDefault: json['isDefault'] == true,
    );
  }
}

var _bankAccountIdCounter = 0;

String _newBankAccountId() =>
    'bank-${DateTime.now().microsecondsSinceEpoch}-${_bankAccountIdCounter++}';

Map<String, dynamic> _asJsonObject(Object? value) {
  if (value is Map<String, dynamic>) return value;
  if (value is Map) {
    return value.map((key, item) => MapEntry(key.toString(), item));
  }
  throw const FormatException('Dữ liệu thanh toán không hợp lệ.');
}

String _requiredString(Map<String, dynamic> json, String key) {
  final value = json[key];
  if (value is! String || value.isEmpty) {
    throw FormatException('Thiếu trường $key trong dữ liệu thanh toán.');
  }
  return value;
}

String _stringOrDefault(Object? value, String fallback) =>
    value is String ? value : fallback;

class _EmptyPaymentHint extends StatelessWidget {
  final String message;

  const _EmptyPaymentHint({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      child: Text(
        message,
        style: const TextStyle(color: Colors.black54),
      ),
    );
  }
}
