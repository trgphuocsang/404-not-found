import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/user.dart';
import '../widgets/dispose_on_unmount.dart';
import 'account_security_screen.dart';
import 'payment_methods_screen.dart';

class _AccountSettingItem {
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final String? subtitle;

  const _AccountSettingItem({
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
  });
}

class _PreferenceToggle {
  final String key;
  final String title;
  final String subtitle;

  const _PreferenceToggle(this.key, this.title, this.subtitle);
}

class AccountSettingsScreen extends StatefulWidget {
  final UserModel initialUser;
  final ValueChanged<UserModel> onProfileUpdated;
  final VoidCallback onLogout;

  const AccountSettingsScreen({
    super.key,
    required this.initialUser,
    required this.onProfileUpdated,
    required this.onLogout,
  });

  @override
  State<AccountSettingsScreen> createState() => _AccountSettingsScreenState();
}

class _AccountSettingsScreenState extends State<AccountSettingsScreen> {
  static const _accent = Color(0xFF00897B);
  static const _background = Color(0xFFF5F5F5);
  static const _toggleDefaults = <String, bool>{
    'chat_preview': true,
    'chat_sound': true,
    'order_reminder': true,
    'notify_orders': true,
    'notify_promotions': true,
    'notify_system': true,
  };
  static const _toggleDefinitions = <String, _PreferenceToggle>{
    'chat_preview': _PreferenceToggle(
      'chat_preview',
      'Xem trước tin nhắn',
      'Hiển thị nội dung tin nhắn trong thông báo.',
    ),
    'chat_sound': _PreferenceToggle(
      'chat_sound',
      'Âm thanh chat',
      'Phát âm thanh khi có tin nhắn mới.',
    ),
    'order_reminder': _PreferenceToggle(
      'order_reminder',
      'Nhắc lịch giao hàng',
      'Nhận nhắc nhở trước khung giờ giao hàng.',
    ),
    'notify_orders': _PreferenceToggle(
      'notify_orders',
      'Thông báo đơn hàng',
      'Cập nhật trạng thái và lịch giao đơn.',
    ),
    'notify_promotions': _PreferenceToggle(
      'notify_promotions',
      'Khuyến mãi & voucher',
      'Nhận thông tin ưu đãi phù hợp.',
    ),
    'notify_system': _PreferenceToggle(
      'notify_system',
      'Cập nhật hệ thống',
      'Thông tin bảo trì và cập nhật ứng dụng.',
    ),
  };

  late String _name;
  late String _phone;
  late String _email;
  String? _avatarOverride;
  String _defaultAddress = '';
  String _language = 'Tiếng Việt';
  Map<String, bool> _toggles = Map.of(_toggleDefaults);

  String get _userKey => widget.initialUser.id.toString();
  String get _nameKey => 'profile_name_$_userKey';
  String get _phoneKey => 'profile_phone_$_userKey';
  String get _emailKey => 'invoice_email_$_userKey';
  String get _avatarKey => 'profile_avatar_$_userKey';
  String get _addressKey => 'default_delivery_address_$_userKey';
  String get _languageKey => 'account_language_$_userKey';
  String get _appRatingKey => 'app_rating_$_userKey';

  @override
  void initState() {
    super.initState();
    _name = widget.initialUser.hoTen;
    _phone = widget.initialUser.soDienThoai;
    _email = widget.initialUser.email ?? '';
    _loadSettings();
  }

  Future<void> _loadSettings() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      setState(() {
        _name = preferences.getString(_nameKey) ?? _name;
        _phone = preferences.getString(_phoneKey) ?? _phone;
        _email = preferences.getString(_emailKey) ?? _email;
        final avatar = preferences.getString(_avatarKey)?.trim();
        _avatarOverride = avatar == null || avatar.isEmpty ? null : avatar;
        _defaultAddress = preferences.getString(_addressKey) ?? '';
        _language = preferences.getString(_languageKey) ?? 'Tiếng Việt';
        _toggles = {
          for (final entry in _toggleDefaults.entries)
            entry.key: preferences.getBool(entry.key) ?? entry.value,
        };
      });
      widget.onProfileUpdated(_updatedUser(_name, _phone));
    } catch (error) {
      if (!mounted) return;
      _showMessage('Không tải được thiết lập đã lưu: $error');
    }
  }

  UserModel _updatedUser(String name, String phone) => UserModel(
    id: widget.initialUser.id,
    hoTen: name,
    soDienThoai: phone,
    email: _email,
    anhDaiDien: _avatarOverride ?? widget.initialUser.anhDaiDien,
    vaiTro: widget.initialUser.vaiTro,
    trangThai: widget.initialUser.trangThai,
  );

  void _showMessage(String message) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  Future<void> _openAccountSecurity() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AccountSecurityScreen(
          initialUser: _updatedUser(_name, _phone),
          onProfileUpdated: (updatedUser) {
            if (!mounted) return;
            setState(() {
              _name = updatedUser.hoTen;
              _phone = updatedUser.soDienThoai;
              _email = updatedUser.email ?? '';
              _avatarOverride =
                  updatedUser.anhDaiDien == widget.initialUser.anhDaiDien
                  ? null
                  : updatedUser.anhDaiDien;
            });
            widget.onProfileUpdated(updatedUser);
          },
        ),
      ),
    );
  }

  void _editDefaultAddress() {
    final controller = TextEditingController(text: _defaultAddress);
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => DisposeOnUnmount(
        notifiers: [controller],
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Địa chỉ giao hàng mặc định',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  minLines: 2,
                  maxLines: 4,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    hintText: 'Số nhà, đường, phường/xã, quận/huyện...',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _accent),
                  onPressed: () async {
                    try {
                      final preferences = await SharedPreferences.getInstance();
                      final address = controller.text.trim();
                      final saved = await preferences.setString(
                        _addressKey,
                        address,
                      );
                      if (!saved) {
                        throw StateError('Không thể lưu địa chỉ mặc định.');
                      }
                      if (!mounted) return;
                      setState(() => _defaultAddress = address);
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                      _showMessage('Đã lưu địa chỉ giao hàng mặc định.');
                    } catch (error) {
                      _showMessage('Không lưu được địa chỉ: $error');
                    }
                  },
                  child: const Text('Lưu địa chỉ'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _managePaymentMethods() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => PaymentMethodsScreen(userId: _userKey),
      ),
    );
  }

  Future<void> _saveToggle(String key, bool value) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool(key, value);
      if (!saved) throw StateError('Không thể lưu tùy chọn.');
    } catch (error) {
      _showMessage('Không lưu được tùy chọn: $error');
    }
  }

  void _showToggleSettings(String title, List<String> keys) {
    final values = {
      for (final key in keys) key: _toggles[key] ?? true,
    };
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 4, 12, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ListTile(
                  title: Text(
                    title,
                    style: const TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                for (final key in keys)
                  SwitchListTile(
                    value: values[key] ?? true,
                    activeTrackColor: _accent,
                    title: Text(_toggleDefinitions[key]!.title),
                    subtitle: Text(_toggleDefinitions[key]!.subtitle),
                    onChanged: (value) {
                      setSheetState(() => values[key] = value);
                      setState(() => _toggles[key] = value);
                      unawaited(_saveToggle(key, value));
                    },
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showLanguagePicker() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: RadioGroup<String>(
            groupValue: _language,
            onChanged: (value) {
              if (value == null) return;
              setSheetState(() => _language = value);
              setState(() => _language = value);
              unawaited(_saveLanguage(value));
            },
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const ListTile(
                  title: Text(
                    'Ngôn ngữ / Language',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                ),
                for (final language in ['Tiếng Việt', 'English'])
                  RadioListTile<String>(
                    value: language,
                    activeColor: _accent,
                    title: Text(language),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _saveLanguage(String language) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(_languageKey, language);
      if (!saved) throw StateError('Không thể lưu ngôn ngữ.');
    } catch (error) {
      _showMessage('Không lưu được ngôn ngữ: $error');
    }
  }

  void _showInformation(String title, String message) {
    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: Text(message),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext),
            child: const Text('Đóng'),
          ),
        ],
      ),
    );
  }

  Future<void> _showAppRating() async {
    int? stars;
    var tags = <String>[];
    var comment = '';
    try {
      final preferences = await SharedPreferences.getInstance();
      final encoded = preferences.getString(_appRatingKey);
      if (encoded != null && encoded.isNotEmpty) {
        final decoded = jsonDecode(encoded);
        if (decoded is! Map) {
          throw const FormatException('Dữ liệu đánh giá không hợp lệ.');
        }
        final parsedStars = int.tryParse((decoded['stars'] ?? '').toString());
        if (parsedStars != null && parsedStars >= 1 && parsedStars <= 5) {
          stars = parsedStars;
        }
        final rawTags = decoded['tags'];
        if (rawTags is List) {
          tags = rawTags.map((tag) => tag.toString()).toList();
        }
        comment = (decoded['comment'] ?? '').toString();
      }
    } catch (error) {
      _showMessage('Không tải được đánh giá đã lưu: $error');
      return;
    }

    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      backgroundColor: Colors.transparent,
      builder: (_) => _AppRatingSheet(
        initialStars: stars,
        initialTags: tags,
        initialComment: comment,
        onSubmit: (rating) async {
          final preferences = await SharedPreferences.getInstance();
          final saved = await preferences.setString(
            _appRatingKey,
            jsonEncode(rating),
          );
          if (!saved) throw StateError('Không thể lưu đánh giá.');
        },
      ),
    );
  }

  Future<void> _requestAccountCancellation() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Yêu cầu hủy tài khoản?'),
        content: const Text(
          'Đây là thao tác mô phỏng. Nếu xác nhận, yêu cầu hủy tài khoản sẽ '
          'được ghi nhận; dữ liệu tài khoản chưa bị xóa ngay.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Quay lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Gửi yêu cầu'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      _showMessage('Yêu cầu hủy tài khoản đã được ghi nhận (mô phỏng).');
    }
  }

  Future<void> _confirmLogout() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Chuyển tài khoản / Đăng xuất'),
        content: const Text('Bạn có chắc muốn đăng xuất khỏi tài khoản này?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Ở lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: _accent),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Đăng xuất'),
          ),
        ],
      ),
    );
    if (confirmed == true) widget.onLogout();
  }

  Widget _buildGroup(String title, List<_AccountSettingItem> items) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(4, 18, 4, 8),
          child: Text(
            title,
            style: const TextStyle(
              color: _accent,
              fontSize: 14,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        Card(
          margin: EdgeInsets.zero,
          color: Colors.white,
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              for (var index = 0; index < items.length; index++) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 54, endIndent: 12),
                ListTile(
                  leading: Icon(items[index].icon, color: _accent),
                  title: Text(items[index].title),
                  subtitle: items[index].subtitle == null
                      ? null
                      : Text(
                          items[index].subtitle!,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                  trailing: const Icon(
                    Icons.chevron_right,
                    color: Colors.black45,
                  ),
                  onTap: items[index].onTap,
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final groups = [
      _buildGroup('Tài khoản của tôi', [
        _AccountSettingItem(
          title: 'Tài khoản & Bảo mật',
          icon: Icons.manage_accounts_outlined,
          subtitle: _phone,
          onTap: _openAccountSecurity,
        ),
        _AccountSettingItem(
          title: 'Địa chỉ',
          icon: Icons.location_on_outlined,
          subtitle: _defaultAddress.isEmpty ? 'Chưa thiết lập' : _defaultAddress,
          onTap: _editDefaultAddress,
        ),
        _AccountSettingItem(
          title: 'Tài khoản / Thẻ ngân hàng',
          icon: Icons.account_balance_wallet_outlined,
          subtitle: 'Quản lý thẻ và tài khoản ngân hàng đã liên kết',
          onTap: _managePaymentMethods,
        ),
      ]),
      _buildGroup('Cài đặt', [
        _AccountSettingItem(
          title: 'Cài đặt Chat',
          icon: Icons.chat_bubble_outline,
          onTap: () => _showToggleSettings(
            'Cài đặt Chat',
            const ['chat_preview', 'chat_sound'],
          ),
        ),
        _AccountSettingItem(
          title: 'Cài đặt đơn hàng',
          icon: Icons.receipt_long_outlined,
          onTap: () => _showToggleSettings(
            'Cài đặt đơn hàng',
            const ['order_reminder'],
          ),
        ),
        _AccountSettingItem(
          title: 'Cài đặt Thông báo',
          icon: Icons.notifications_outlined,
          onTap: () => _showToggleSettings(
            'Cài đặt Thông báo',
            const ['notify_orders', 'notify_promotions', 'notify_system'],
          ),
        ),
        _AccountSettingItem(
          title: 'Cài đặt riêng tư',
          icon: Icons.lock_outline,
          onTap: () => _showInformation(
            'Cài đặt riêng tư',
            'Thiết lập quyền riêng tư hiện được quản lý theo mặc định của ứng dụng.',
          ),
        ),
        _AccountSettingItem(
          title: 'Người dùng đã bị chặn',
          icon: Icons.block_outlined,
          onTap: () => _showInformation(
            'Người dùng đã bị chặn',
            'Bạn chưa chặn người dùng nào.',
          ),
        ),
        _AccountSettingItem(
          title: 'Ngôn ngữ / Language',
          icon: Icons.language,
          subtitle: _language,
          onTap: _showLanguagePicker,
        ),
      ]),
      _buildGroup('Hỗ trợ', [
        _AccountSettingItem(
          title: 'Trung tâm hỗ trợ',
          icon: Icons.support_agent,
          onTap: () => _showInformation(
            'Trung tâm hỗ trợ',
            'Liên hệ Bách Hóa 404 để được hỗ trợ về tài khoản, đơn hàng và thanh toán.',
          ),
        ),
        _AccountSettingItem(
          title: 'Tiêu chuẩn cộng đồng',
          icon: Icons.groups_2_outlined,
          onTap: () => _showInformation(
            'Tiêu chuẩn cộng đồng',
            'Vui lòng giao tiếp lịch sự, tôn trọng và không chia sẻ nội dung gây hại.',
          ),
        ),
        _AccountSettingItem(
          title: 'Điều khoản Bách Hóa 404',
          icon: Icons.description_outlined,
          onTap: () => _showInformation(
            'Điều khoản Bách Hóa 404',
            'Việc sử dụng ứng dụng tuân theo các điều khoản mua hàng và chính sách hiện hành của Bách Hóa 404.',
          ),
        ),
        _AccountSettingItem(
          title: 'Đánh giá ứng dụng',
          icon: Icons.star_outline,
          onTap: _showAppRating,
        ),
        _AccountSettingItem(
          title: 'Giới thiệu',
          icon: Icons.info_outline,
          onTap: () => _showInformation(
            'Bách Hóa 404',
            'Ứng dụng mua sắm Bách Hóa 404.',
          ),
        ),
        _AccountSettingItem(
          title: 'Yêu cầu hủy tài khoản',
          icon: Icons.person_remove_outlined,
          onTap: _requestAccountCancellation,
        ),
      ]),
    ];

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Thiết lập tài khoản'),
        actions: [
          IconButton(
            tooltip: 'Cài đặt Chat',
            onPressed: () => _showToggleSettings(
              'Cài đặt Chat',
              const ['chat_preview', 'chat_sound'],
            ),
            icon: const Icon(Icons.chat_bubble_outline),
          ),
          IconButton(
            tooltip: 'Cài đặt Thông báo',
            onPressed: () => _showToggleSettings(
              'Cài đặt Thông báo',
              const ['notify_orders', 'notify_promotions', 'notify_system'],
            ),
            icon: const Icon(Icons.notifications_none),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        children: groups,
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          color: _background,
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: _confirmLogout,
              icon: const Icon(Icons.switch_account_outlined),
              label: const Text('Chuyển tài khoản / Đăng xuất'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _accent,
                side: const BorderSide(color: _accent),
                padding: const EdgeInsets.symmetric(vertical: 14),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _AppRatingSheet extends StatefulWidget {
  final int? initialStars;
  final List<String> initialTags;
  final String initialComment;
  final Future<void> Function(Map<String, dynamic>) onSubmit;

  const _AppRatingSheet({
    required this.initialStars,
    required this.initialTags,
    required this.initialComment,
    required this.onSubmit,
  });

  @override
  State<_AppRatingSheet> createState() => _AppRatingSheetState();
}

class _AppRatingSheetState extends State<_AppRatingSheet> {
  static const _accent = Color(0xFF00897B);
  static const _starOn = Color(0xFFFFB300);
  static const _starOff = Color(0xFFD8DDE0);
  static const _positiveTags = [
    'Giao hàng nhanh',
    'Giá tốt',
    'App dễ dùng',
    'Hỗ trợ nhiệt tình',
  ];
  static const _improvementTags = [
    'Giao hàng chậm',
    'Khó tìm sản phẩm',
    'Lỗi thanh toán',
    'Cần thêm ưu đãi',
  ];

  late int? _stars = widget.initialStars;
  late final TextEditingController _commentController = TextEditingController(
    text: widget.initialComment,
  );
  late final List<String> _selectedTags = List.of(widget.initialTags);
  bool _isSaving = false;
  bool _submitted = false;
  String? _errorMessage;

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  List<String> _suggestionsFor(int? stars) {
    if (stars == null || stars == 0) return const [];
    return stars >= 4 ? _positiveTags : _improvementTags;
  }

  String _moodLabel(int? stars) => switch (stars) {
    1 => 'Rất chưa hài lòng',
    2 => 'Chưa hài lòng',
    3 => 'Bình thường',
    4 => 'Hài lòng',
    5 => 'Tuyệt vời!',
    _ => 'Chọn số sao để đánh giá',
  };

  void _selectStars(int value) {
    final availableTags = _suggestionsFor(value).toSet();
    setState(() {
      _stars = value;
      _selectedTags.removeWhere((tag) => !availableTags.contains(tag));
      _errorMessage = null;
    });
  }

  Future<void> _submit() async {
    final stars = _stars;
    if (stars == null || stars < 1 || stars > 5 || _isSaving) return;
    setState(() {
      _isSaving = true;
      _errorMessage = null;
    });
    try {
      await widget.onSubmit({
        'stars': stars,
        'tags': _selectedTags
            .where(_suggestionsFor(stars).contains)
            .toList(),
        'comment': _commentController.text.trim(),
        'updatedAt': DateTime.now().toIso8601String(),
      });
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _submitted = true;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isSaving = false;
        _errorMessage = 'Không lưu được đánh giá: $error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final screenHeight = MediaQuery.sizeOf(context).height;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final availableHeight = screenHeight - bottomInset;
    final sheetHeight = availableHeight < screenHeight * 0.9
        ? availableHeight
        : screenHeight * 0.9;

    return Padding(
      padding: EdgeInsets.only(bottom: bottomInset),
      child: SizedBox(
        height: sheetHeight,
        child: Material(
          color: Colors.white,
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          clipBehavior: Clip.antiAlias,
          child: Column(
            children: [
              Container(
                width: 38,
                height: 4,
                margin: const EdgeInsets.only(top: 10, bottom: 12),
                decoration: BoxDecoration(
                  color: const Color(0xFFD7D7D7),
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              _buildHeader(),
              Expanded(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 220),
                  child: _submitted
                      ? _buildThankYou()
                      : _buildRatingForm(),
                ),
              ),
              SafeArea(
                top: false,
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                  child: SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: _submitted
                          ? () => Navigator.of(context).pop()
                          : _stars == null || _isSaving
                          ? null
                          : _submit,
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                        disabledBackgroundColor: const Color(0xFFB0D6D1),
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _submitted
                            ? 'Đóng'
                            : _isSaving
                            ? 'Đang gửi...'
                            : widget.initialStars == null
                            ? 'Gửi đánh giá'
                            : 'Cập nhật đánh giá',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(24, 0, 24, 8),
    child: Column(
      children: [
        Container(
          width: 58,
          height: 58,
          decoration: const BoxDecoration(
            color: Color(0xFFE0F2F1),
            shape: BoxShape.circle,
          ),
          child: const Icon(Icons.star_rounded, color: _accent, size: 34),
        ),
        const SizedBox(height: 10),
        const Text(
          'Đánh giá Bách Hóa 404',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 4),
        const Text(
          'Ý kiến của bạn giúp chúng tôi phục vụ tốt hơn mỗi ngày',
          textAlign: TextAlign.center,
          style: TextStyle(color: Colors.black54, fontSize: 13),
        ),
      ],
    ),
  );

  Widget _buildRatingForm() => SingleChildScrollView(
    key: const ValueKey('rating-form'),
    padding: const EdgeInsets.fromLTRB(18, 12, 18, 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (var value = 1; value <= 5; value++)
              AnimatedScale(
                scale: _stars == value ? 1.12 : 1,
                duration: const Duration(milliseconds: 150),
                curve: Curves.easeOut,
                child: IconButton(
                  onPressed: _isSaving ? null : () => _selectStars(value),
                  tooltip: '$value sao',
                  iconSize: 42,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(
                    _stars != null && value <= _stars!
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: _stars != null && value <= _stars!
                        ? _starOn
                        : _starOff,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(height: 2),
        AnimatedSwitcher(
          duration: const Duration(milliseconds: 150),
          child: Text(
            _moodLabel(_stars),
            key: ValueKey(_stars),
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _accent,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        const SizedBox(height: 18),
        if (_stars == null)
          const Text(
            'Chọn số sao để xem các gợi ý phù hợp.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.black54, fontSize: 13),
          )
        else
          Wrap(
            alignment: WrapAlignment.center,
            spacing: 8,
            runSpacing: 4,
            children: [
              for (final tag in _suggestionsFor(_stars))
                FilterChip(
                  label: Text(tag),
                  selected: _selectedTags.contains(tag),
                  onSelected: _isSaving
                      ? null
                      : (selected) {
                          setState(() {
                            if (selected) {
                              _selectedTags.add(tag);
                            } else {
                              _selectedTags.remove(tag);
                            }
                          });
                        },
                  selectedColor: const Color(0xFFE0F2F1),
                  checkmarkColor: _accent,
                  side: BorderSide(
                    color: _selectedTags.contains(tag)
                        ? _accent
                        : const Color(0xFFE0E0E0),
                  ),
                ),
            ],
          ),
        const SizedBox(height: 14),
        TextField(
          controller: _commentController,
          enabled: !_isSaving,
          minLines: 3,
          maxLines: 5,
          maxLength: 300,
          textCapitalization: TextCapitalization.sentences,
          onChanged: (_) => setState(() {}),
          decoration: InputDecoration(
            labelText: 'Góp ý thêm (không bắt buộc)',
            alignLabelWithHint: true,
            counterText: '${_commentController.text.length}/300',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _accent, width: 1.5),
            ),
          ),
        ),
        if (_errorMessage != null) ...[
          const SizedBox(height: 4),
          Text(
            _errorMessage!,
            style: const TextStyle(color: Color(0xFFB3261E), fontSize: 13),
          ),
        ],
      ],
    ),
  );

  Widget _buildThankYou() => SingleChildScrollView(
    key: const ValueKey('rating-success'),
    padding: const EdgeInsets.fromLTRB(24, 28, 24, 24),
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Icon(Icons.check_circle, color: _accent, size: 64),
        const SizedBox(height: 12),
        const Text(
          'Cảm ơn bạn đã gửi đánh giá!',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        Text(
          'Bạn đã gửi ${_stars ?? 0}/5 sao · ${_moodLabel(_stars)}',
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.black54),
        ),
        if (_selectedTags.isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(
            _selectedTags.join(' · '),
            textAlign: TextAlign.center,
            style: const TextStyle(color: _accent, fontSize: 13),
          ),
        ],
      ],
    ),
  );
}
