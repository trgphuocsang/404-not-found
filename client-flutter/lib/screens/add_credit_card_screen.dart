import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

class CreditCardDetails {
  final String id;
  final String brand;
  final String lastFour;
  final String holderName;
  final String billingAddress;

  const CreditCardDetails({
    required this.id,
    required this.brand,
    required this.lastFour,
    required this.holderName,
    required this.billingAddress,
  });
}

class _ValidationIssue {
  final String message;
  final GlobalKey targetKey;
  final FocusNode focusNode;

  const _ValidationIssue({
    required this.message,
    required this.targetKey,
    required this.focusNode,
  });
}

class AddCreditCardScreen extends StatefulWidget {
  final String userId;

  const AddCreditCardScreen({super.key, required this.userId});

  @override
  State<AddCreditCardScreen> createState() => _AddCreditCardScreenState();
}

class _AddCreditCardScreenState extends State<AddCreditCardScreen> {
  static const _accent = Color(0xFF00897B);
  static const _background = Color(0xFFF5F5F5);

  final _cardNumberKey = GlobalKey();
  final _expiryKey = GlobalKey();
  final _cvvKey = GlobalKey();
  final _holderKey = GlobalKey();
  final _addressKey = GlobalKey();
  final _postalCodeKey = GlobalKey();
  final _cardNumberFocus = FocusNode();
  final _expiryFocus = FocusNode();
  final _cvvFocus = FocusNode();
  final _holderFocus = FocusNode();
  final _addressFocus = FocusNode();
  final _postalCodeFocus = FocusNode();
  final _cardNumberController = TextEditingController();
  final _expiryController = TextEditingController();
  final _cvvController = TextEditingController();
  final _holderController = TextEditingController();
  final _addressController = TextEditingController();
  final _postalCodeController = TextEditingController();

  bool _isLoadingAddress = true;
  bool _isSaving = false;
  bool _isCapturingCard = false;
  XFile? _capturedCardImage;
  String? _selectedBrand;
  String? _addressLoadError;

  String get _cardNumber =>
      _cardNumberController.text.replaceAll(RegExp(r'\D'), '');
  String get _detectedBrand => _detectCardBrand(_cardNumber);
  String get _effectiveBrand =>
      _detectedBrand.isNotEmpty ? _detectedBrand : (_selectedBrand ?? '');
  bool get _isFormValid => _firstValidationIssue() == null;

  @override
  void initState() {
    super.initState();
    _loadDefaultAddress();
  }

  @override
  void dispose() {
    _cardNumberController.dispose();
    _expiryController.dispose();
    _cvvController.dispose();
    _holderController.dispose();
    _addressController.dispose();
    _postalCodeController.dispose();
    _cardNumberFocus.dispose();
    _expiryFocus.dispose();
    _cvvFocus.dispose();
    _holderFocus.dispose();
    _addressFocus.dispose();
    _postalCodeFocus.dispose();
    super.dispose();
  }

  Future<void> _loadDefaultAddress() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final address =
          preferences.getString('default_delivery_address_${widget.userId}') ??
          '';
      if (!mounted) return;
      setState(() {
        if (_addressController.text.trim().isEmpty) {
          _addressController.text = address;
        }
        _isLoadingAddress = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _addressLoadError = 'Không tải được địa chỉ mặc định: $error';
        _isLoadingAddress = false;
      });
    }
  }

  String _detectCardBrand(String digits) {
    if (digits.startsWith('34') || digits.startsWith('37')) return 'AMEX';
    if (digits.startsWith('35')) return 'JCB';
    if (digits.startsWith('62')) return 'UnionPay';
    if (digits.startsWith('4')) return 'VISA';
    if (digits.startsWith('5')) return 'Mastercard';
    return '';
  }

  bool _isValidExpiry(String value) {
    final match = RegExp(r'^(\d{2})/(\d{2})$').firstMatch(value.trim());
    if (match == null) return false;
    final month = int.parse(match.group(1)!);
    final year = 2000 + int.parse(match.group(2)!);
    if (month < 1 || month > 12) return false;
    final now = DateTime.now();
    return year > now.year || (year == now.year && month >= now.month);
  }

  _ValidationIssue? _firstValidationIssue() {
    if (_cardNumber.length < 15 || _cardNumber.length > 16) {
      return _ValidationIssue(
        message: 'Vui lòng nhập số thẻ gồm 15–16 chữ số.',
        targetKey: _cardNumberKey,
        focusNode: _cardNumberFocus,
      );
    }
    if (_detectedBrand.isEmpty && _selectedBrand == null) {
      return _ValidationIssue(
        message: 'Không nhận diện được loại thẻ. Vui lòng chọn logo thẻ.',
        targetKey: _cardNumberKey,
        focusNode: _cardNumberFocus,
      );
    }
    if (!_isValidExpiry(_expiryController.text)) {
      return _ValidationIssue(
        message: 'Ngày hết hạn không hợp lệ hoặc thẻ đã hết hạn.',
        targetKey: _expiryKey,
        focusNode: _expiryFocus,
      );
    }
    if (!RegExp(r'^\d{3,4}$').hasMatch(_cvvController.text)) {
      return _ValidationIssue(
        message: 'Mã CVV cần có 3–4 chữ số.',
        targetKey: _cvvKey,
        focusNode: _cvvFocus,
      );
    }
    if (_holderController.text.trim().isEmpty) {
      return _ValidationIssue(
        message: 'Vui lòng nhập họ và tên chủ thẻ.',
        targetKey: _holderKey,
        focusNode: _holderFocus,
      );
    }
    if (_addressController.text.trim().isEmpty) {
      return _ValidationIssue(
        message: 'Vui lòng nhập địa chỉ đăng ký thẻ.',
        targetKey: _addressKey,
        focusNode: _addressFocus,
      );
    }
    final postalCode = _postalCodeController.text.trim();
    if (postalCode.isNotEmpty && !RegExp(r'^\d{1,10}$').hasMatch(postalCode)) {
      return _ValidationIssue(
        message: 'Mã bưu chính chỉ được gồm tối đa 10 chữ số.',
        targetKey: _postalCodeKey,
        focusNode: _postalCodeFocus,
      );
    }
    return null;
  }

  void _updateForm(void Function() update) {
    setState(update);
  }

  void _updateHolderName(String value) {
    final uppercase = value.toUpperCase();
    if (uppercase != value) {
      final selection = _holderController.selection;
      _holderController.value = TextEditingValue(
        text: uppercase,
        selection: TextSelection.collapsed(
          offset: selection.extentOffset
              .clamp(0, uppercase.length)
              .toInt(),
        ),
      );
    }
    setState(() {});
  }

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _captureCardPhoto() async {
    if (_isCapturingCard) return;
    setState(() => _isCapturingCard = true);
    try {
      final image = await ImagePicker().pickImage(
        source: ImageSource.camera,
        imageQuality: 85,
      );
      if (!mounted || image == null) return;
      setState(() => _capturedCardImage = image);
      _showMessage(
        'Đã chụp ảnh thẻ để đối chiếu, vui lòng kiểm tra/nhập dãy số thẻ lên ô phía trên',
      );
    } catch (error) {
      _showMessage('Không mở được camera: $error');
    } finally {
      if (mounted) setState(() => _isCapturingCard = false);
    }
  }

  void _removeCardPhoto() {
    setState(() => _capturedCardImage = null);
  }

  Future<void> _showCvvHelp() async {
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Mã CVV là gì?'),
        content: const Text(
          'CVV/CVC là mã bảo mật gồm 3 hoặc 4 chữ số, thường được in ở mặt '
          'sau thẻ. Mã này chỉ dùng để kiểm tra biểu mẫu và không được lưu.',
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

  Future<void> _submit() async {
    if (_isSaving) return;
    final issue = _firstValidationIssue();
    if (issue != null) {
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(issue.message)));
      final targetContext = issue.targetKey.currentContext;
      if (targetContext != null) {
        await Scrollable.ensureVisible(
          targetContext,
          duration: const Duration(milliseconds: 300),
          alignment: 0.25,
        );
      }
      if (!mounted) return;
      FocusScope.of(context).requestFocus(issue.focusNode);
      return;
    }
    setState(() => _isSaving = true);
    final cardNumber = _cardNumber;
    Navigator.pop(
      context,
      CreditCardDetails(
        id: 'card-${DateTime.now().microsecondsSinceEpoch}',
        brand: _effectiveBrand,
        lastFour: cardNumber.substring(cardNumber.length - 4),
        holderName: _holderController.text.trim().toUpperCase(),
        billingAddress: _addressController.text.trim(),
      ),
    );
  }

  Widget _buildBrandBadges() {
    const brands = ['VISA', 'Mastercard', 'JCB', 'UnionPay', 'AMEX'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: [
          for (final brand in brands)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Material(
                color: _effectiveBrand == brand
                    ? const Color(0xFFE0F2F1)
                    : Colors.white,
                borderRadius: BorderRadius.circular(7),
                child: InkWell(
                  borderRadius: BorderRadius.circular(7),
                  onTap: () {
                    if (_detectedBrand.isNotEmpty &&
                        _detectedBrand != brand) {
                      _showMessage('Số thẻ đang được nhận diện là $_detectedBrand.');
                      return;
                    }
                    setState(() => _selectedBrand = brand);
                  },
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(
                      minWidth: 48,
                      minHeight: 48,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 7),
                      child: Center(
                        child: Text(
                          brand,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.bold,
                            color: _effectiveBrand == brand
                                ? _accent
                                : Colors.black87,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildCardPhotoPreview() {
    final image = _capturedCardImage;
    if (image == null) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(top: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(10),
            child: Image.file(
              File(image.path),
              width: double.infinity,
              height: 170,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                width: double.infinity,
                height: 100,
                color: const Color(0xFFECEFF1),
                alignment: Alignment.center,
                child: const Text('Không thể hiển thị ảnh vừa chụp.'),
              ),
            ),
          ),
          const SizedBox(height: 6),
          const Text(
            'Ảnh chỉ dùng để đối chiếu trong phiên này, không được lưu vào hồ sơ thẻ.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 4),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: _isCapturingCard ? null : _captureCardPhoto,
                icon: const Icon(Icons.camera_alt_outlined),
                label: const Text('Chụp lại'),
              ),
              TextButton.icon(
                onPressed: _removeCardPhoto,
                icon: const Icon(Icons.delete_outline),
                label: const Text('Xóa ảnh'),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSecurityBanner() {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFE6F4F1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.shield_outlined, color: _accent, size: 26),
          SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Thông tin thẻ của bạn được bảo vệ.',
                  style: TextStyle(
                    color: _accent,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4),
                Text(
                  'Bách Hóa 404 mã hóa và bảo vệ thông tin thẻ của bạn an '
                  'toàn. Hệ thống chỉ lưu 4 số cuối để hiển thị, không lưu '
                  'số thẻ đầy đủ hay mã CVV.',
                  style: TextStyle(fontSize: 12, color: Colors.black87),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required String label,
    required TextEditingController controller,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? hintText,
    Widget? suffixIcon,
    bool obscureText = false,
    bool readOnly = false,
    TextCapitalization? textCapitalization,
    ValueChanged<String>? onChanged,
    FocusNode? focusNode,
  }) {
    return TextField(
      controller: controller,
      focusNode: focusNode,
      keyboardType: keyboardType,
      inputFormatters: inputFormatters,
      obscureText: obscureText,
      readOnly: readOnly,
      textCapitalization:
          textCapitalization ?? TextCapitalization.none,
      onChanged: onChanged,
      decoration: InputDecoration(
        labelText: label,
        hintText: hintText,
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: Color(0xFFD8DFDC)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: _accent, width: 1.5),
        ),
      ),
    );
  }

  Widget _buildExpiryAndCvv() {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: KeyedSubtree(
            key: _expiryKey,
            child: _buildField(
              label: 'Ngày hết hạn (MM/YY)',
              controller: _expiryController,
              focusNode: _expiryFocus,
              keyboardType: TextInputType.number,
              inputFormatters: [_ExpiryInputFormatter()],
              hintText: 'MM/YY',
              onChanged: (_) => _updateForm(() {}),
            ),
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: KeyedSubtree(
            key: _cvvKey,
            child: _buildField(
              label: 'Mã CVV',
              controller: _cvvController,
              focusNode: _cvvFocus,
              keyboardType: TextInputType.number,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(4),
              ],
              obscureText: true,
              suffixIcon: IconButton(
                tooltip: 'Giải thích mã CVV',
                onPressed: _showCvvHelp,
                icon: const Icon(Icons.help_outline, color: _accent),
              ),
              onChanged: (_) => _updateForm(() {}),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildForm() {
    final detectedBrand = _detectedBrand;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 22),
      children: [
        _buildSecurityBanner(),
        const SizedBox(height: 22),
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Flexible(
              flex: 2,
              child: Text(
                'Chi tiết thẻ',
                style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              flex: 3,
              child: _buildBrandBadges(),
            ),
          ],
        ),
        const SizedBox(height: 14),
        KeyedSubtree(
          key: _cardNumberKey,
          child: _buildField(
            label: 'Số thẻ',
            controller: _cardNumberController,
            focusNode: _cardNumberFocus,
            keyboardType: TextInputType.number,
            inputFormatters: [_CardNumberInputFormatter()],
            hintText: 'XXXX XXXX XXXX XXXX',
            suffixIcon: SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                tooltip: 'Chụp ảnh thẻ',
                onPressed: _isCapturingCard ? null : _captureCardPhoto,
                icon: _isCapturingCard
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.camera_alt_outlined, color: _accent),
              ),
            ),
            onChanged: (_) => _updateForm(() {}),
          ),
        ),
        _buildCardPhotoPreview(),
        if (detectedBrand.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 3),
            child: Text(
              'Loại thẻ: $detectedBrand',
              style: const TextStyle(
                color: _accent,
                fontSize: 12,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        const SizedBox(height: 12),
        _buildExpiryAndCvv(),
        const SizedBox(height: 12),
        KeyedSubtree(
          key: _holderKey,
          child: _buildField(
            label: 'Họ và tên chủ thẻ',
            controller: _holderController,
            focusNode: _holderFocus,
            textCapitalization: TextCapitalization.characters,
            onChanged: _updateHolderName,
          ),
        ),
        const SizedBox(height: 24),
        const Text(
          'Địa chỉ đăng ký thẻ Tín dụng/Ghi nợ',
          style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 12),
        KeyedSubtree(
          key: _addressKey,
          child: _buildField(
            label: 'Địa chỉ',
            controller: _addressController,
            focusNode: _addressFocus,
            suffixIcon: _isLoadingAddress
                ? const Padding(
                    padding: EdgeInsets.all(14),
                    child: SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    ),
                  ),
                : null,
            onChanged: (_) => _updateForm(() {}),
          ),
        ),
        if (_addressLoadError != null)
          Padding(
            padding: const EdgeInsets.only(top: 5, left: 3),
            child: Text(
              _addressLoadError!,
              style: TextStyle(color: Colors.red.shade700, fontSize: 12),
            ),
          ),
        const SizedBox(height: 12),
        KeyedSubtree(
          key: _postalCodeKey,
          child: _buildField(
            label: 'Mã bưu chính (không bắt buộc)',
            controller: _postalCodeController,
            focusNode: _postalCodeFocus,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
              LengthLimitingTextInputFormatter(10),
            ],
            onChanged: (_) => _updateForm(() {}),
          ),
        ),
        const SizedBox(height: 18),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: const Color(0xFFECEFF1),
            borderRadius: BorderRadius.circular(10),
          ),
          child: const Text(
            '1.000 VND có thể bị trừ trong thẻ của bạn trong quá trình xác '
            'minh thẻ. Số tiền này sẽ được hoàn trả trong vòng 14 ngày.',
            style: TextStyle(fontSize: 12, color: Colors.black54),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final isFormValid = _isFormValid;
    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        title: const Text('Thêm thẻ tín dụng'),
        backgroundColor: _background,
        foregroundColor: Colors.black87,
      ),
      body: _buildForm(),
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
                backgroundColor: isFormValid ? _accent : Colors.grey.shade300,
                foregroundColor: isFormValid ? Colors.white : Colors.black45,
              ),
              onPressed: _isSaving ? null : _submit,
              child: _isSaving
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Text('Hoàn thành'),
            ),
          ),
        ),
      ),
    );
  }
}

class _CardNumberInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limitedDigits = digits.length > 16 ? digits.substring(0, 16) : digits;
    final cursorOffset = newValue.selection.extentOffset.clamp(
      0,
      newValue.text.length,
    );
    final digitsBeforeCursor = newValue.text
        .substring(0, cursorOffset)
        .replaceAll(RegExp(r'\D'), '')
        .length
        .clamp(0, limitedDigits.length)
        .toInt();
    final formatted = _groupDigits(limitedDigits, 4);
    var formattedCursor = 0;
    var countedDigits = 0;
    while (formattedCursor < formatted.length &&
        countedDigits < digitsBeforeCursor) {
      if (formatted[formattedCursor] != ' ') countedDigits++;
      formattedCursor++;
    }
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(offset: formattedCursor),
    );
  }
}

class _ExpiryInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) {
    final digits = newValue.text.replaceAll(RegExp(r'\D'), '');
    final limitedDigits = digits.length > 4 ? digits.substring(0, 4) : digits;
    final cursorOffset = newValue.selection.extentOffset.clamp(
      0,
      newValue.text.length,
    );
    final digitsBeforeCursor = newValue.text
        .substring(0, cursorOffset)
        .replaceAll(RegExp(r'\D'), '')
        .length
        .clamp(0, limitedDigits.length)
        .toInt();
    final formatted = limitedDigits.length > 2
        ? '${limitedDigits.substring(0, 2)}/${limitedDigits.substring(2)}'
        : limitedDigits;
    final formattedCursor = digitsBeforeCursor > 2
        ? digitsBeforeCursor + 1
        : digitsBeforeCursor;
    return TextEditingValue(
      text: formatted,
      selection: TextSelection.collapsed(
        offset: formattedCursor.clamp(0, formatted.length).toInt(),
      ),
    );
  }
}

String _groupDigits(String digits, int groupSize) {
  final groups = <String>[];
  for (var start = 0; start < digits.length; start += groupSize) {
    final end = (start + groupSize).clamp(0, digits.length).toInt();
    groups.add(digits.substring(start, end));
  }
  return groups.join(' ');
}
