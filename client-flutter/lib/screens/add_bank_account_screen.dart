import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../widgets/dispose_on_unmount.dart';
import 'select_bank_screen.dart';

class BankAccountDetails {
  final String bankCode;
  final String bankName;
  final String branch;
  final String holderName;
  final String last4Account;
  final String maskedCccd;
  final bool isDefault;

  const BankAccountDetails({
    required this.bankCode,
    required this.bankName,
    required this.branch,
    required this.holderName,
    required this.last4Account,
    required this.maskedCccd,
    required this.isDefault,
  });
}

class AddBankAccountScreen extends StatefulWidget {
  final BankOption? initialBank;
  final Future<void> Function(BankAccountDetails) onSave;

  const AddBankAccountScreen({
    super.key,
    this.initialBank,
    required this.onSave,
  });

  @override
  State<AddBankAccountScreen> createState() => _AddBankAccountScreenState();
}

class _AddBankAccountScreenState extends State<AddBankAccountScreen> {
  static const _accent = Color(0xFF00897B);
  static const _background = Color(0xFFF5F5F5);
  static const _branches = [
    'CN TP.HCM',
    'CN Phú Định',
    'CN Quận 1',
    'CN Hà Nội',
    'CN Đà Nẵng',
    'CN Cần Thơ',
  ];

  final _branchController = TextEditingController();
  final _accountController = TextEditingController();
  final _holderController = TextEditingController();
  final _cccdController = TextEditingController();

  late BankOption _selectedBank;
  bool _isDefault = false;
  bool _isChecking = false;

  bool get _canCheck =>
      !_isChecking &&
      RegExp(r'^\d{6,20}$').hasMatch(_accountController.text) &&
      _holderController.text.trim().isNotEmpty &&
      RegExp(r'^\d{12}$').hasMatch(_cccdController.text);

  @override
  void initState() {
    super.initState();
    _selectedBank = widget.initialBank ?? availableBanks.first;
  }

  @override
  void dispose() {
    _branchController.dispose();
    _accountController.dispose();
    _holderController.dispose();
    _cccdController.dispose();
    super.dispose();
  }

  Future<void> _showHelp() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Thông tin tài khoản ngân hàng'),
        content: const Text(
          'Tên chi nhánh có thể xem trên hồ sơ mở tài khoản hoặc hỏi ngân '
          'hàng. Số tài khoản và CCCD cần nhập đúng theo thông tin ngân hàng '
          'đã cấp. CCCD chỉ được dùng để đối chiếu trong bước kiểm tra; ứng '
          'dụng chỉ lưu dạng đã che.',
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

  Future<void> _changeBank() async {
    final bank = await Navigator.of(context).push<BankOption>(
      MaterialPageRoute<BankOption>(
        builder: (_) => SelectBankScreen(selectedBank: _selectedBank),
      ),
    );
    if (bank != null && mounted) {
      setState(() => _selectedBank = bank);
    }
  }

  Future<void> _chooseBranch() async {
    final manualBranchController = TextEditingController(
      text: _branchController.text,
    );
    final branch = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => DisposeOnUnmount(
        notifiers: [manualBranchController],
        child: StatefulBuilder(
          builder: (sheetContext, setSheetState) => SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(
                16,
                4,
                16,
                MediaQuery.of(sheetContext).viewInsets.bottom + 16,
              ),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const Text(
                      'Chọn hoặc nhập chi nhánh',
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(height: 8),
                    for (final branch in _branches)
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.location_on_outlined,
                          color: _accent,
                        ),
                        title: Text(branch),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: () => Navigator.pop(sheetContext, branch),
                      ),
                    const Divider(),
                    TextField(
                      controller: manualBranchController,
                      textCapitalization: TextCapitalization.words,
                      onChanged: (_) => setSheetState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Nhập tên chi nhánh',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                      ),
                      onPressed: manualBranchController.text.trim().isEmpty
                          ? null
                          : () => Navigator.pop(
                              sheetContext,
                              manualBranchController.text.trim(),
                            ),
                      child: const Text('Dùng chi nhánh này'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
    if (branch != null && mounted) {
      setState(() => _branchController.text = branch);
    }
  }

  Future<void> _checkAccount() async {
    if (!_canCheck) return;
    setState(() => _isChecking = true);
    try {
      await Future<void>.delayed(const Duration(seconds: 1));
      if (!mounted) return;
      final accountNumber = _accountController.text;
      final cccd = _cccdController.text;
      final details = BankAccountDetails(
        bankCode: _selectedBank.code,
        bankName: _selectedBank.name,
        branch: _branchController.text.trim(),
        holderName: _holderController.text.trim().toUpperCase(),
        last4Account: accountNumber.substring(accountNumber.length - 4),
        maskedCccd: '********${cccd.substring(cccd.length - 4)}',
        isDefault: _isDefault,
      );
      await widget.onSave(details);
      if (mounted) Navigator.pop(context);
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được tài khoản ngân hàng: $error')),
      );
    } finally {
      if (mounted) setState(() => _isChecking = false);
    }
  }

  Widget _buildBankCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          CircleAvatar(
            backgroundColor: _selectedBank.badgeColor,
            child: Text(
              _selectedBank.code.length > 3
                  ? _selectedBank.code.substring(0, 3)
                  : _selectedBank.code,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 10,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _selectedBank.name,
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
                Text(
                  _selectedBank.fullName,
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              ],
            ),
          ),
          TextButton(
            onPressed: _changeBank,
            child: const Text(
              'Thay đổi  >',
              style: TextStyle(color: _accent),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildFieldCard() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(
        children: [
          TextField(
            controller: _branchController,
            readOnly: true,
            onTap: _chooseBranch,
            decoration: const InputDecoration(
              labelText: 'Tên chi nhánh',
              hintText: 'Chọn hoặc nhập tên chi nhánh',
              suffixIcon: Icon(Icons.keyboard_arrow_down),
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _accountController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(20),
            ],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Số tài khoản',
              hintText: 'Nhập từ 6 đến 20 chữ số',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _holderController,
            textCapitalization: TextCapitalization.characters,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Tên chủ tài khoản',
              hintText: 'Nhập tên như đăng ký tại ngân hàng',
            ),
          ),
          const SizedBox(height: 10),
          TextField(
            controller: _cccdController,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(12),
            ],
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Số CCCD',
              hintText: 'Nhập đúng 12 chữ số',
            ),
          ),
          const SizedBox(height: 6),
          const Align(
            alignment: Alignment.centerLeft,
            child: Text(
              'CCCD chỉ dùng để đối chiếu bước kiểm tra; ứng dụng không lưu số đầy đủ.',
              style: TextStyle(fontSize: 11, color: Colors.black54),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDefaultSwitch() {
    return Container(
      margin: const EdgeInsets.only(top: 14),
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
      ),
      child: SwitchListTile(
        contentPadding: EdgeInsets.zero,
        activeTrackColor: _accent,
        title: const Text(
          'Đặt làm tài khoản thanh toán mặc định',
          style: TextStyle(fontWeight: FontWeight.w600),
        ),
        value: _isDefault,
        onChanged: (value) => setState(() => _isDefault = value),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final canCheck = _canCheck;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Thêm tài khoản ngân hàng'),
        backgroundColor: _background,
        foregroundColor: Colors.black87,
        actions: [
          IconButton(
            tooltip: 'Trợ giúp',
            onPressed: _showHelp,
            icon: const Icon(Icons.help_outline),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
        children: [
          _buildBankCard(),
          const SizedBox(height: 14),
          _buildFieldCard(),
          _buildDefaultSwitch(),
        ],
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x18000000),
                blurRadius: 8,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: SizedBox(
            width: double.infinity,
            height: 48,
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: canCheck ? _accent : Colors.grey.shade300,
                foregroundColor: canCheck ? Colors.white : Colors.black45,
              ),
              onPressed: canCheck ? _checkAccount : null,
              child: _isChecking
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : const Text('Kiểm tra tài khoản ngân hàng'),
            ),
          ),
        ),
      ),
    );
  }
}
