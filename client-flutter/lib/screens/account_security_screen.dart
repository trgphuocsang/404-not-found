import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/user.dart';
import '../services/api_client.dart';
import '../services/avatar_picker.dart' as avatar_picker;
import '../services/passkey_service.dart';
import '../services/security_local_store.dart';
import '../utils/role_guard.dart';

class _SecuritySettingItem {
  final String title;
  final IconData icon;
  final VoidCallback onTap;
  final Widget? subtitle;
  final Widget? trailing;

  const _SecuritySettingItem({
    required this.title,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.trailing,
  });
}

class _SecurityAvatarPreset {
  final String id;
  final String label;
  final Color color;
  final IconData icon;

  const _SecurityAvatarPreset(this.id, this.label, this.color, this.icon);
}

class AccountSecurityScreen extends StatefulWidget {
  final UserModel initialUser;
  final ValueChanged<UserModel> onProfileUpdated;

  const AccountSecurityScreen({
    super.key,
    required this.initialUser,
    required this.onProfileUpdated,
  });

  @override
  State<AccountSecurityScreen> createState() => _AccountSecurityScreenState();
}

class _AccountSecurityScreenState extends State<AccountSecurityScreen>
    with WidgetsBindingObserver {
  static const _accent = Color(0xFF00897B);
  static const _background = Color(0xFFF5F5F5);
  static const _avatarPresets = [
    _SecurityAvatarPreset('teal', 'Xanh ngọc', Color(0xFF00897B), Icons.person),
    _SecurityAvatarPreset('blue', 'Xanh dương', Color(0xFF1976D2), Icons.face),
    _SecurityAvatarPreset('orange', 'Cam', Color(0xFFEF6C00), Icons.pets),
    _SecurityAvatarPreset('purple', 'Tím', Color(0xFF7E57C2), Icons.eco),
  ];
  static const _socialNetworks = ['Google', 'Facebook', 'Apple'];

  late String _name;
  late String _phone;
  late String _username;
  late String _email;
  String _bio = '';
  String _gender = '';
  String _birthDate = '';
  String? _avatarOverride;
  String? _passkeyCredentialId;
  String? _passkeyRegisteredAt;
  List<LoginDevice> _loginDevices = const [];
  bool _passkeyEnabled = false;
  bool _faceAuthenticationEnabled = false;
  bool _faceAuthInProgress = false;
  bool _quickLoginEnabled = false;
  Map<String, bool> _socialLinks = const {};
  Map<String, String> _socialAccounts = const {};
  late Future<void> _settingsLoad;
  Completer<void>? _socialReturnCompleter;
  bool _leftAppForSocialFlow = false;

  bool get _isRestrictedStaffAccount =>
      ClientRoleGuard.isBlockedStaffRole(widget.initialUser.vaiTro);

  String get _userId => widget.initialUser.id.toString();
  late final SecurityLocalStore _localStore = SecurityLocalStore.forUser(
    userId: widget.initialUser.id,
    email: widget.initialUser.email,
  );
  String get _nameKey => 'profile_name_$_userId';
  String get _phoneKey => 'profile_phone_$_userId';
  String get _emailKey => 'invoice_email_$_userId';
  String get _avatarKey => 'profile_avatar_$_userId';
  String get _bioKey => 'profile_bio_$_userId';
  String get _genderKey => 'profile_gender_$_userId';
  String get _birthDateKey => 'profile_birth_date_$_userId';
  String get _usernameKey => _localStore.key('security_username');
  String get _passkeyCredentialIdKey =>
      _localStore.key('security_passkey_credential_id');
  String get _passkeyRegisteredAtKey =>
      _localStore.key('security_passkey_registered_at');
  String get _passwordHashKey => _localStore.key('security_password_hash');
  static const _biometricLockKey = 'biometric_lock_enabled';
  String get _biometricUserKey => _localStore.key('biometric_lock_enabled');
  String get _quickLoginKey => _localStore.key('security_quick_login');
  final PasskeyService _passkeyService = PasskeyService();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _name = widget.initialUser.hoTen;
    _phone = widget.initialUser.soDienThoai;
    _email = widget.initialUser.email ?? '';
    _username = _email.contains('@')
        ? _email.substring(0, _email.indexOf('@'))
        : 'ziitran0501';
    _settingsLoad = _loadSettings();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _passkeyService.dispose();
    final completer = _socialReturnCompleter;
    if (completer != null && !completer.isCompleted) completer.complete();
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _leftAppForSocialFlow = true;
    } else if (state == AppLifecycleState.resumed &&
        _leftAppForSocialFlow) {
      final completer = _socialReturnCompleter;
      if (completer != null && !completer.isCompleted) completer.complete();
    }
  }

  Future<void> _loadSettings() async {
    try {
      final preferences = await SharedPreferences.getInstance();
      if (_isRestrictedStaffAccount) {
        await preferences.setBool(_quickLoginKey, false);
      }
      if (!mounted) return;
      setState(() {
        _name = preferences.getString(_nameKey) ?? _name;
        _phone = preferences.getString(_phoneKey) ?? _phone;
        _email = preferences.getString(_emailKey) ?? _email;
        _username = preferences.getString(_usernameKey) ?? _username;
        _bio = preferences.getString(_bioKey) ?? '';
        _gender = preferences.getString(_genderKey) ?? '';
        _birthDate = preferences.getString(_birthDateKey) ?? '';
        final avatar = preferences.getString(_avatarKey)?.trim();
        _avatarOverride = avatar == null || avatar.isEmpty ? null : avatar;
        _passkeyCredentialId =
            preferences.getString(_passkeyCredentialIdKey);
        _passkeyRegisteredAt =
            preferences.getString(_passkeyRegisteredAtKey);
        _passkeyEnabled = _passkeyCredentialId?.trim().isNotEmpty == true;
        _faceAuthenticationEnabled =
            preferences.getBool(_biometricUserKey) ??
            preferences.getBool(_biometricLockKey) ??
            false;
        _quickLoginEnabled = _isRestrictedStaffAccount
            ? false
            : (preferences.getBool(_quickLoginKey) ?? false);
        _socialLinks = {
          for (final network in _socialNetworks)
            network: preferences.getBool(_socialKey(network)) ?? false,
        };
        _socialAccounts = {
          for (final network in _socialNetworks)
            network: preferences.getString(_socialAccountKey(network)) ?? '',
        };
      });
      final devices = await _localStore.readLoginDevices();
      if (!mounted) return;
      setState(() => _loginDevices = devices);
      widget.onProfileUpdated(_currentUser);
    } catch (error) {
      _showMessage('Không tải được thiết lập bảo mật: $error');
    }
  }

  String _socialKey(String network) =>
      _localStore.key('security_social_${network.toLowerCase()}');
  String _socialAccountKey(String network) =>
      _localStore.key('security_social_account_${network.toLowerCase()}');
  String _socialLinkedAtKey(String network) =>
      _localStore.key('security_social_linked_at_${network.toLowerCase()}');

  String get _socialAccountsSubtitle {
    final linkedNetworks = _socialNetworks.where(
      (network) => _socialLinks[network] == true,
    );
    if (linkedNetworks.isEmpty) return 'Chưa liên kết';
    return linkedNetworks
        .map((network) {
          final account = _socialAccounts[network]?.trim() ?? '';
          return account.isEmpty ? network : '$network: $account';
        })
        .join(' · ');
  }

  UserModel get _currentUser => UserModel(
    id: widget.initialUser.id,
    hoTen: _name,
    soDienThoai: _phone,
    email: _email.isEmpty ? null : _email,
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

  Future<void> _recordActivity(String activity) async {
    try {
      await _localStore.recordActivity(activity);
    } catch (error) {
      _showMessage('Không lưu được nhật ký bảo mật: $error');
    }
  }

  String _maskedPhone(String value) {
    if (value.isEmpty) return 'Chưa thiết lập';
    final visibleDigits =
        value.length < 2 ? value : value.substring(value.length - 2);
    return '*****$visibleDigits';
  }

  Widget _avatarView(String? source, {double size = 68}) {
    if (source == 'preset:default') {
      return CircleAvatar(
        radius: size / 2,
        backgroundColor: const Color(0xFFE0F2F1),
        child: Icon(Icons.person, size: size * 0.55, color: _accent),
      );
    }
    for (final preset in _avatarPresets) {
      if (source == 'preset:${preset.id}') {
        return CircleAvatar(
          radius: size / 2,
          backgroundColor: preset.color,
          child: Icon(preset.icon, size: size * 0.55, color: Colors.white),
        );
      }
    }
    final isNetworkImage =
        source != null &&
        (source.startsWith('http://') || source.startsWith('https://'));
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: const Color(0xFFE0F2F1),
      child: ClipOval(
        child: source == null || source.isEmpty
            ? Icon(Icons.person, size: size * 0.55, color: _accent)
            : isNetworkImage
            ? Image.network(
                source,
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(Icons.person, size: size * 0.55, color: _accent),
              )
            : Image.file(
                File(source),
                width: size,
                height: size,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) =>
                    Icon(Icons.person, size: size * 0.55, color: _accent),
              ),
      ),
    );
  }

  Future<String?> _pickAvatarFromGallery() =>
      avatar_picker.pickAvatarFromGallery(_userId);

  Future<void> _editProfile() async {
    await _settingsLoad;
    if (!mounted) return;
    final nameController = TextEditingController(text: _name);
    final phoneController = TextEditingController(text: _phone);
    final emailController = TextEditingController(text: _email);
    final bioController = TextEditingController(text: _bio);
    final initialAvatar = _avatarOverride ?? widget.initialUser.anhDaiDien ?? '';
    final avatarController = TextEditingController(
      text: initialAvatar.startsWith('http') ? initialAvatar : '',
    );
    var selectedAvatar =
        _avatarOverride ?? widget.initialUser.anhDaiDien?.trim();
    var selectedGender = _gender;
    var selectedBirthDate = _birthDate;
    String? errorText;

    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, setSheetState) => SafeArea(
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              20,
              8,
              20,
              MediaQuery.of(sheetContext).viewInsets.bottom + 16,
            ),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Hồ sơ của tôi',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 14),
                  Center(child: _avatarView(selectedAvatar, size: 76)),
                  Center(
                    child: TextButton.icon(
                      onPressed: () async {
                        try {
                          final path = await _pickAvatarFromGallery();
                          if (path == null || !mounted) return;
                          if (sheetContext.mounted) {
                            avatarController.clear();
                            setSheetState(() => selectedAvatar = path);
                          }
                          setState(() => _avatarOverride = path);
                          widget.onProfileUpdated(_currentUser);
                          await _recordActivity('Đã cập nhật ảnh đại diện');
                          _showMessage('Đã cập nhật ảnh đại diện.');
                        } catch (error) {
                          final message =
                              'Không chọn được ảnh đại diện: $error';
                          if (sheetContext.mounted) {
                            setSheetState(() => errorText = message);
                          } else {
                            _showMessage(message);
                          }
                        }
                      },
                      icon: const Icon(Icons.photo_library_outlined),
                      label: const Text('Chọn ảnh từ thư viện'),
                    ),
                  ),
                  TextField(
                    controller: avatarController,
                    keyboardType: TextInputType.url,
                    decoration: const InputDecoration(
                      labelText: 'URL ảnh đại diện (tùy chọn)',
                      hintText: 'https://...',
                      border: OutlineInputBorder(),
                    ),
                    onChanged: (value) {
                      setSheetState(() {
                        selectedAvatar = value.trim().isEmpty
                            ? null
                            : value.trim();
                      });
                    },
                  ),
                  const SizedBox(height: 10),
                  Wrap(
                    alignment: WrapAlignment.center,
                    spacing: 12,
                    children: [
                      for (final preset in _avatarPresets)
                        InkWell(
                          onTap: () {
                            avatarController.clear();
                            setSheetState(
                              () => selectedAvatar = 'preset:${preset.id}',
                            );
                          },
                          child: CircleAvatar(
                            radius: 21,
                            backgroundColor: preset.color,
                            child: Icon(
                              preset.icon,
                              color: Colors.white,
                              size: 22,
                            ),
                          ),
                        ),
                      TextButton(
                        onPressed: () {
                          avatarController.clear();
                          setSheetState(
                            () => selectedAvatar = 'preset:default',
                          );
                        },
                        child: const Text('Mặc định'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: const InputDecoration(
                      labelText: 'Họ và tên',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: phoneController,
                    keyboardType: TextInputType.phone,
                    decoration: InputDecoration(
                      labelText: 'Số điện thoại',
                      errorText: errorText,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: emailController,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(
                      labelText: 'Email',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: bioController,
                    maxLength: 160,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'Tiểu sử',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  DropdownButtonFormField<String>(
                    initialValue: selectedGender.isEmpty
                        ? null
                        : selectedGender,
                    decoration: const InputDecoration(
                      labelText: 'Giới tính',
                      border: OutlineInputBorder(),
                    ),
                    items: const [
                      DropdownMenuItem(value: 'Nam', child: Text('Nam')),
                      DropdownMenuItem(value: 'Nữ', child: Text('Nữ')),
                      DropdownMenuItem(value: 'Khác', child: Text('Khác')),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setSheetState(() => selectedGender = value);
                      }
                    },
                  ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: const BorderSide(color: _accent),
                    ),
                    onPressed: () async {
                      final now = DateTime.now();
                      final currentDate = DateTime.tryParse(selectedBirthDate);
                      final picked = await showDatePicker(
                        context: sheetContext,
                        initialDate: currentDate ?? DateTime(now.year - 20),
                        firstDate: DateTime(1900),
                        lastDate: now,
                      );
                      if (picked == null || !sheetContext.mounted) return;
                      setSheetState(() {
                        selectedBirthDate =
                            '${picked.year.toString().padLeft(4, '0')}-'
                            '${picked.month.toString().padLeft(2, '0')}-'
                            '${picked.day.toString().padLeft(2, '0')}';
                      });
                    },
                    icon: const Icon(Icons.calendar_today_outlined),
                    label: Text(
                      selectedBirthDate.isEmpty
                          ? 'Ngày sinh'
                          : 'Ngày sinh: ${_formatDateOnly(selectedBirthDate)}',
                    ),
                  ),
                  const SizedBox(height: 14),
                  FilledButton(
                    style: FilledButton.styleFrom(backgroundColor: _accent),
                    onPressed: () async {
                      final name = nameController.text.trim();
                      final phone = phoneController.text.trim();
                      final email = emailController.text.trim();
                      if (name.isEmpty) {
                        setSheetState(
                          () => errorText = 'Vui lòng nhập họ và tên.',
                        );
                        return;
                      }
                      if (email.isNotEmpty &&
                          !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                              .hasMatch(email)) {
                        setSheetState(
                          () => errorText = 'Vui lòng nhập email hợp lệ.',
                        );
                        return;
                      }
                      if (!RegExp(r'^\d{10,11}$').hasMatch(phone)) {
                        setSheetState(
                          () => errorText =
                              'Số điện thoại gồm 10–11 chữ số.',
                        );
                        return;
                      }
                      final typedAvatar = avatarController.text.trim();
                      if (typedAvatar.isNotEmpty && !_isHttpUrl(typedAvatar)) {
                        setSheetState(
                          () => errorText =
                              'URL ảnh phải bắt đầu bằng http hoặc https.',
                        );
                        return;
                      }

                      try {
                        final preferences =
                            await SharedPreferences.getInstance();
                        final nameSaved = await preferences.setString(
                          _nameKey,
                          name,
                        );
                        final phoneSaved = await preferences.setString(
                          _phoneKey,
                          phone,
                        );
                        final emailSaved = await preferences.setString(
                          _emailKey,
                          email,
                        );
                        final bioSaved = await preferences.setString(
                          _bioKey,
                          bioController.text.trim(),
                        );
                        final genderSaved = await preferences.setString(
                          _genderKey,
                          selectedGender,
                        );
                        final birthDateSaved = await preferences.setString(
                          _birthDateKey,
                          selectedBirthDate,
                        );
                        final avatarSaved = selectedAvatar == null
                            ? await preferences.remove(_avatarKey)
                            : await preferences.setString(
                                _avatarKey,
                                selectedAvatar!,
                              );
                        if (!nameSaved ||
                            !phoneSaved ||
                            !emailSaved ||
                            !bioSaved ||
                            !genderSaved ||
                            !birthDateSaved ||
                            !avatarSaved) {
                          throw StateError('Không thể lưu hồ sơ.');
                        }
                        if (!mounted) return;
                        final changedActions = <String>[
                          if (name != _name) 'Đã cập nhật họ tên',
                          if (phone != _phone) 'Đã cập nhật số điện thoại',
                          if (email != _email)
                            'Đã thiết lập email nhận hóa đơn',
                          if (bioController.text.trim() != _bio ||
                              selectedGender != _gender ||
                              selectedBirthDate != _birthDate)
                            'Đã cập nhật thông tin hồ sơ',
                          if (selectedAvatar !=
                              (_avatarOverride ??
                                  widget.initialUser.anhDaiDien?.trim()))
                            'Đã cập nhật ảnh đại diện',
                        ];
                        setState(() {
                          _name = name;
                          _phone = phone;
                          _email = email;
                          _bio = bioController.text.trim();
                          _gender = selectedGender;
                          _birthDate = selectedBirthDate;
                          _avatarOverride = selectedAvatar;
                        });
                        widget.onProfileUpdated(_currentUser);
                        for (final action in changedActions) {
                          await _recordActivity(action);
                        }
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        _showMessage('Đã lưu hồ sơ trên thiết bị.');
                      } catch (error) {
                        setSheetState(
                          () => errorText = 'Không lưu được hồ sơ: $error',
                        );
                      }
                    },
                    child: const Text('Lưu hồ sơ'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ).whenComplete(() {
      nameController.dispose();
      phoneController.dispose();
      emailController.dispose();
      bioController.dispose();
      avatarController.dispose();
    });
  }

  bool _isHttpUrl(String value) {
    final uri = Uri.tryParse(value);
    return uri != null &&
        {'http', 'https'}.contains(uri.scheme.toLowerCase()) &&
        uri.host.isNotEmpty;
  }

  Future<String?> _requestText({
    required String title,
    required String label,
    required String initialValue,
    required TextInputType keyboardType,
    required String? Function(String value) validate,
  }) async {
    final controller = TextEditingController(text: initialValue);
    String? errorText;
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text(title),
            content: TextField(
              controller: controller,
              keyboardType: keyboardType,
              decoration: InputDecoration(
                labelText: label,
                errorText: errorText,
                border: const OutlineInputBorder(),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Hủy'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _accent),
                onPressed: () {
                  final value = controller.text.trim();
                  final error = validate(value);
                  if (error != null) {
                    setDialogState(() => errorText = error);
                    return;
                  }
                  Navigator.pop(dialogContext, value);
                },
                child: const Text('Lưu'),
              ),
            ],
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<bool> _saveLocalValue({
    required String key,
    required String value,
    required String failureMessage,
  }) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setString(key, value);
      if (!saved) throw StateError(failureMessage);
      return true;
    } catch (error) {
      _showMessage('$failureMessage $error');
      return false;
    }
  }

  Future<void> _editUsername() async {
    await _settingsLoad;
    if (!mounted) return;
    final value = await _requestText(
      title: 'Tên người dùng',
      label: 'Tên người dùng',
      initialValue: _username,
      keyboardType: TextInputType.text,
      validate: (value) {
        if (value.isEmpty) return 'Vui lòng nhập tên người dùng.';
        if (RegExp(r'\s').hasMatch(value)) {
          return 'Tên người dùng không được chứa khoảng trắng.';
        }
        return null;
      },
    );
    if (value == null) return;
    final saved = await _saveLocalValue(
      key: _usernameKey,
      value: value,
      failureMessage: 'Không lưu được tên người dùng.',
    );
    if (!saved || !mounted) return;
    setState(() => _username = value);
    await _recordActivity('Đã đổi tên người dùng');
  }

  Future<void> _editPhone() async {
    await _settingsLoad;
    if (!mounted) return;
    final value = await _requestText(
      title: 'Điện thoại',
      label: 'Số điện thoại',
      initialValue: _phone,
      keyboardType: TextInputType.phone,
      validate: (value) => RegExp(r'^\d{10,11}$').hasMatch(value)
          ? null
          : 'Số điện thoại gồm 10–11 chữ số.',
    );
    if (value == null) return;
    final saved = await _saveLocalValue(
      key: _phoneKey,
      value: value,
      failureMessage: 'Không lưu được số điện thoại.',
    );
    if (!saved || !mounted) return;
    setState(() => _phone = value);
    widget.onProfileUpdated(_currentUser);
    await _recordActivity('Đã cập nhật số điện thoại');
  }

  Future<void> _editInvoiceEmail() async {
    await _settingsLoad;
    if (!mounted) return;
    final value = await _requestText(
      title: 'Email nhận hóa đơn',
      label: 'Địa chỉ email',
      initialValue: _email,
      keyboardType: TextInputType.emailAddress,
      validate: (value) => RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
              .hasMatch(value)
          ? null
          : 'Vui lòng nhập email hợp lệ.',
    );
    if (value == null) return;
    final saved = await _saveLocalValue(
      key: _emailKey,
      value: value,
      failureMessage: 'Không lưu được email.',
    );
    if (!saved || !mounted) return;
    setState(() => _email = value);
    widget.onProfileUpdated(_currentUser);
    await _recordActivity('Đã thiết lập email nhận hóa đơn');
  }

  Future<void> _manageSocialAccounts() async {
    await _settingsLoad;
    if (!mounted) return;
    final selected = Map<String, bool>.from(_socialLinks);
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
                const ListTile(
                  title: Text(
                    'Tài khoản mạng xã hội',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  subtitle: Text('Liên kết mô phỏng, lưu trên thiết bị này.'),
                ),
                for (final network in _socialNetworks)
                  SwitchListTile(
                    value: selected[network] ?? false,
                    activeTrackColor: _accent,
                    title: Text(network),
                    subtitle: Text(
                      selected[network] == true
                          ? (_socialAccounts[network]?.isNotEmpty == true
                                ? _socialAccounts[network]!
                                : 'Đã liên kết')
                          : network == 'Apple'
                          ? 'Liên kết Apple ID cục bộ'
                          : 'Mở ứng dụng để xác nhận liên kết',
                    ),
                    onChanged: (value) => _handleSocialToggle(
                      network,
                      value,
                      selected,
                      sheetContext,
                      setSheetState,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _handleSocialToggle(
    String network,
    bool enabled,
    Map<String, bool> selected,
    BuildContext sheetContext,
    StateSetter setSheetState,
  ) async {
    if (enabled) {
      if (network != 'Apple') {
        final opened = await _openSocialProvider(network);
        if (!opened || !mounted || !sheetContext.mounted) return;
      }
      final account = await _requestSocialAccount(network);
      if (account == null || !mounted || !sheetContext.mounted) return;
      final saved = await _saveSocialLink(network, account);
      if (!saved || !mounted || !sheetContext.mounted) return;
      setSheetState(() => selected[network] = true);
      return;
    }

    final confirmed = await _confirmSocialUnlink(network);
    if (!confirmed || !mounted || !sheetContext.mounted) return;
    final saved = await _removeSocialLink(network);
    if (!saved || !mounted || !sheetContext.mounted) return;
    setSheetState(() => selected[network] = false);
  }

  Future<bool> _openSocialProvider(String network) async {
    if (network == 'Google') {
      try {
        final opened = await _launchExternalAndWait(
          Uri.parse('https://accounts.google.com/'),
        );
        if (!opened) throw StateError('Không mở được trang Google.');
        return true;
      } catch (error) {
        _showMessage('Không mở được luồng đăng nhập Google: $error');
        return false;
      }
    }

    var opened = false;
    Object? appError;
    try {
      opened = await _launchExternalAndWait(
        Uri.parse(
          'fb://facewebmodal/f?href=https://m.facebook.com/',
        ),
      );
    } on TimeoutException catch (error) {
      _showMessage('Chưa quay lại từ Facebook: $error');
      return false;
    } catch (error) {
      appError = error;
    }

    if (!opened) {
      try {
        opened = await _launchExternalAndWait(
          Uri.parse('https://m.facebook.com/'),
        );
      } on TimeoutException catch (error) {
        _showMessage('Chưa quay lại từ Facebook: $error');
        return false;
      } catch (error) {
        _showMessage(
          'Không mở được Facebook bằng ứng dụng hoặc trình duyệt: '
          '$appError; $error',
        );
        return false;
      }
    }
    if (!opened) {
      _showMessage(
        'Không mở được Facebook bằng ứng dụng hoặc trình duyệt. '
        'Lỗi ứng dụng: $appError',
      );
    }
    return opened;
  }

  Future<bool> _launchExternalAndWait(Uri uri) async {
    final completer = Completer<void>();
    _socialReturnCompleter = completer;
    _leftAppForSocialFlow = false;
    try {
      final launched = await launchUrl(
        uri,
        mode: LaunchMode.externalApplication,
      );
      if (!launched) return false;
      await completer.future.timeout(const Duration(minutes: 5));
      return mounted;
    } finally {
      if (identical(_socialReturnCompleter, completer)) {
        _socialReturnCompleter = null;
        _leftAppForSocialFlow = false;
      }
    }
  }

  Future<String?> _requestSocialAccount(String network) async {
    final controller = TextEditingController(
      text: _socialAccounts[network]?.isNotEmpty == true
          ? _socialAccounts[network]!
          : network == 'Google'
          ? 'ziitran0501@gmail.com'
          : '',
    );
    String? errorText;
    try {
      return await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: Text('Xác nhận liên kết $network'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text(
                  'Nhập thông tin tài khoản đã chọn. Thông tin liên kết '
                  'được lưu cục bộ trên thiết bị này.',
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: controller,
                  keyboardType: (network == 'Google' || network == 'Apple')
                      ? TextInputType.emailAddress
                      : TextInputType.text,
                  decoration: InputDecoration(
                    labelText: network == 'Google'
                        ? 'Email Google'
                        : network == 'Apple'
                        ? 'Email Apple ID'
                        : 'Tên hoặc ID Facebook',
                    errorText: errorText,
                  ),
                  onChanged: (_) {
                    if (errorText != null) {
                      setDialogState(() => errorText = null);
                    }
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Hủy'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _accent),
                onPressed: () {
                  final account = controller.text.trim();
                  if (account.isEmpty) {
                    setDialogState(
                      () => errorText = 'Vui lòng nhập thông tin tài khoản.',
                    );
                    return;
                  }
                  if ((network == 'Google' || network == 'Apple') &&
                      !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                          .hasMatch(account)) {
                    setDialogState(
                      () => errorText = 'Vui lòng nhập email hợp lệ.',
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, account);
                },
                child: const Text('Xác nhận liên kết'),
              ),
            ],
          ),
        ),
      );
    } finally {
      controller.dispose();
    }
  }

  Future<bool> _confirmSocialUnlink(String network) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: Text('Hủy liên kết $network?'),
            content: Text(
              'Tài khoản ${_socialAccounts[network] ?? network} sẽ bị gỡ khỏi '
              'thiết bị này.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Giữ liên kết'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _accent),
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Hủy liên kết'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<bool> _saveSocialLink(String network, String account) async {
    final linkedAt = DateTime.now().toIso8601String();
    try {
      final preferences = await SharedPreferences.getInstance();
      final accountSaved = await preferences.setString(
        _socialAccountKey(network),
        account,
      );
      final timeSaved = await preferences.setString(
        _socialLinkedAtKey(network),
        linkedAt,
      );
      final statusSaved = await preferences.setBool(_socialKey(network), true);
      if (!accountSaved || !timeSaved || !statusSaved) {
        throw StateError('Không thể lưu thông tin liên kết.');
      }
      if (mounted) {
        setState(() {
          _socialLinks[network] = true;
          _socialAccounts[network] = account;
        });
      }
      await _recordSecurityEvent('Đã liên kết $network');
      return true;
    } catch (error) {
      _showMessage('Không lưu được liên kết $network: $error');
      return false;
    }
  }

  Future<bool> _removeSocialLink(String network) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final statusSaved = await preferences.setBool(_socialKey(network), false);
      if (!statusSaved) throw StateError('Không thể cập nhật trạng thái.');
      await preferences.remove(_socialAccountKey(network));
      await preferences.remove(_socialLinkedAtKey(network));
      if (mounted) {
        setState(() {
          _socialLinks[network] = false;
          _socialAccounts.remove(network);
        });
      }
      await _recordSecurityEvent('Đã hủy liên kết $network');
      return true;
    } catch (error) {
      _showMessage('Không hủy được liên kết $network: $error');
      return false;
    }
  }

  Future<void> _recordSecurityEvent(String activity) async {
    await _recordActivity(activity);
  }

  Future<bool> _saveBool(String key, bool value, String failure) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = await preferences.setBool(key, value);
      if (!saved) throw StateError(failure);
      return true;
    } catch (error) {
      _showMessage('$failure $error');
      return false;
    }
  }

  Future<void> _setQuickLogin(bool enabled) async {
    if (enabled && _isRestrictedStaffAccount) {
      await _saveBool(
        _quickLoginKey,
        false,
        'Không lưu được thiết lập đăng nhập nhanh.',
      );
      if (!mounted) return;
      setState(() => _quickLoginEnabled = false);
      _showMessage(const StaffAccountNotAllowedException().message);
      return;
    }

    final saved = await _saveBool(
      _quickLoginKey,
      enabled,
      'Không lưu được thiết lập đăng nhập nhanh.',
    );
    if (!saved || !mounted) return;
    setState(() => _quickLoginEnabled = enabled);
    await _recordActivity(
      enabled ? 'Đã bật đăng nhập nhanh' : 'Đã tắt đăng nhập nhanh',
    );
  }

  Future<bool> _authenticateForBiometricSetting() async {
    try {
      final authentication = LocalAuthentication();
      final canCheck = await authentication.canCheckBiometrics;
      final available = await authentication.getAvailableBiometrics();
      if (!canCheck || available.isEmpty) {
        _showMessage(
          'Thiết bị chưa thiết lập sinh trắc học. Hãy đăng ký khuôn mặt hoặc '
          'vân tay trong cài đặt thiết bị.',
        );
        return false;
      }

      final authenticated = await authentication.authenticate(
        localizedReason: 'Xác thực để thay đổi khóa sinh trắc học Bách Hóa 404',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (!authenticated) {
        _showMessage('Xác thực bị hủy hoặc không thành công.');
      }
      return authenticated;
    } catch (error) {
      _showMessage('Không thể xác thực sinh trắc học: $error');
      return false;
    }
  }

  Future<void> _setBiometricLock(bool enabled) async {
    if (_faceAuthInProgress) return;
    setState(() => _faceAuthInProgress = true);
    try {
      final authenticated = await _authenticateForBiometricSetting();
      if (!authenticated || !mounted) return;

      final preferences = await SharedPreferences.getInstance();
      final userSaved = await preferences.setBool(_biometricUserKey, enabled);
      final gateSaved = await preferences.setBool(_biometricLockKey, enabled);
      if (!userSaved || !gateSaved) {
        throw StateError('Không thể lưu thiết lập khóa sinh trắc học.');
      }
      if (!mounted) return;

      setState(() => _faceAuthenticationEnabled = enabled);
      await _recordSecurityEvent(
        enabled ? 'Đã bật xác thực khuôn mặt' : 'Đã tắt xác thực khuôn mặt',
      );
      _showMessage(
        enabled
            ? 'Đã bật xác thực sinh trắc học khi mở ứng dụng.'
            : 'Đã tắt xác thực sinh trắc học.',
      );
    } catch (error) {
      _showMessage('Không lưu được thiết lập sinh trắc học: $error');
    } finally {
      if (mounted) setState(() => _faceAuthInProgress = false);
    }
  }

  Future<void> _changePassword() async {
    final oldPassword = TextEditingController();
    final newPassword = TextEditingController();
    final confirmPassword = TextEditingController();
    String? errorText;
    try {
      final preferences = await SharedPreferences.getInstance();
      if (!mounted) return;
      final existingHash = preferences.getString(_passwordHashKey);
      bool? submitted;
      submitted = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Đổi mật khẩu'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(
                    controller: oldPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mật khẩu cũ',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: newPassword,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'Mật khẩu mới',
                      border: OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: confirmPassword,
                    obscureText: true,
                    decoration: InputDecoration(
                      labelText: 'Xác nhận mật khẩu mới',
                      errorText: errorText,
                      border: const OutlineInputBorder(),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Chưa có API server để đổi hoặc xác minh mật khẩu. Lần đầu, '
                    'mật khẩu hiện tại chỉ được kiểm tra không để trống; những '
                    'lần sau được so sánh với bản hash cục bộ. Thao tác này '
                    'không đổi mật khẩu đăng nhập trên server.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Hủy'),
              ),
              FilledButton(
                style: FilledButton.styleFrom(backgroundColor: _accent),
                onPressed: () {
                  if (oldPassword.text.isEmpty) {
                    setDialogState(
                      () => errorText = 'Vui lòng nhập mật khẩu cũ.',
                    );
                  } else if (newPassword.text.length < 6) {
                    setDialogState(
                      () => errorText =
                          'Mật khẩu mới phải có ít nhất 6 ký tự.',
                    );
                  } else if (newPassword.text == oldPassword.text) {
                    setDialogState(
                      () => errorText =
                          'Mật khẩu mới phải khác mật khẩu hiện tại.',
                    );
                  } else if (newPassword.text != confirmPassword.text) {
                    setDialogState(
                      () => errorText = 'Mật khẩu xác nhận chưa khớp.',
                    );
                  } else if (existingHash != null &&
                      !SecurityLocalStore.verifySecretHash(
                        oldPassword.text,
                        existingHash,
                      )) {
                    setDialogState(
                      () => errorText = 'Mật khẩu hiện tại không chính xác.',
                    );
                  } else {
                    Navigator.pop(dialogContext, true);
                  }
                },
                child: const Text('Ghi nhận'),
              ),
            ],
          ),
        ),
      );
      if (submitted != true) return;
      final hashSaved = await preferences.setString(
        _passwordHashKey,
        SecurityLocalStore.createSecretHash(newPassword.text),
      );
      final timeSaved = await preferences.setString(
        _localStore.key('security_password_changed_at'),
        DateTime.now().toIso8601String(),
      );
      if (!hashSaved || !timeSaved) {
        throw StateError('Không thể lưu trạng thái mật khẩu cục bộ.');
      }
      await _recordActivity('Đã đổi mật khẩu (lưu hash cục bộ)');
      _showMessage(
        'Đã cập nhật trạng thái mật khẩu cục bộ; mật khẩu server không đổi.',
      );
    } catch (error) {
      _showMessage('Không ghi nhận được yêu cầu đổi mật khẩu: $error');
    } finally {
      oldPassword.dispose();
      newPassword.dispose();
      confirmPassword.dispose();
    }
  }

  Future<void> _managePasskey() async {
    await _settingsLoad;
    if (!mounted) return;
    var requestedEnabled = _passkeyEnabled;
    var loading = false;
    final registeredAt = DateTime.tryParse(_passkeyRegisteredAt ?? '');
    String? errorText;
    await showDialog<void>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Passkey'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Text(
                'Đăng ký hoặc thu hồi Passkey bằng phiên đăng nhập hiện tại.',
              ),
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                activeTrackColor: _accent,
                title: const Text('Passkey'),
                subtitle: Text(
                  _passkeyEnabled
                      ? 'Đã đăng ký máy chủ'
                      : 'Chưa đăng ký với máy chủ',
                ),
                value: requestedEnabled,
                onChanged: loading
                    ? null
                    : (value) => setDialogState(() {
                        requestedEnabled = value;
                        errorText = null;
                      }),
              ),
              if (_passkeyEnabled && registeredAt != null)
                Text(
                  'Đăng ký lúc ${_formatDateTime(registeredAt)}',
                  style: const TextStyle(fontSize: 12, color: Colors.black54),
                ),
              if (loading) ...[
                const SizedBox(height: 12),
                const LinearProgressIndicator(color: _accent),
                const SizedBox(height: 8),
                const Text(
                  'Đang chờ phản hồi từ máy chủ…',
                  textAlign: TextAlign.center,
                ),
              ],
              if (errorText != null) ...[
                const SizedBox(height: 12),
                Text(
                  errorText!,
                  style: const TextStyle(color: Colors.red),
                ),
              ],
            ],
          ),
          actions: [
            TextButton(
              onPressed: loading
                  ? null
                  : () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _accent),
              onPressed: loading
                  ? null
                  : requestedEnabled == _passkeyEnabled
                  ? () => Navigator.pop(dialogContext)
                  : () async {
                      setDialogState(() {
                        loading = true;
                        errorText = null;
                      });
                      try {
                        final preferences =
                            await SharedPreferences.getInstance();
                        if (requestedEnabled) {
                          final registration =
                              await _passkeyService.register();
                          final credentialSaved = await preferences.setString(
                            _passkeyCredentialIdKey,
                            registration.credentialId,
                          );
                          final registeredAtSaved =
                              await preferences.setString(
                                _passkeyRegisteredAtKey,
                                registration.registeredAt.toIso8601String(),
                              );
                          if (!credentialSaved || !registeredAtSaved) {
                            await preferences.remove(_passkeyCredentialIdKey);
                            await preferences.remove(_passkeyRegisteredAtKey);
                            throw StateError(
                              'Máy chủ đã phản hồi nhưng không lưu được '
                              'thông tin đăng ký cục bộ.',
                            );
                          }
                          if (!mounted) return;
                          setState(() {
                            _passkeyCredentialId = registration.credentialId;
                            _passkeyRegisteredAt = registration.registeredAt
                                .toIso8601String();
                            _passkeyEnabled = true;
                          });
                          await _recordSecurityEvent(
                            'Đã đăng ký Passkey với máy chủ',
                          );
                        } else {
                          final credentialId = _passkeyCredentialId?.trim();
                          if (credentialId == null || credentialId.isEmpty) {
                            throw StateError(
                              'Không tìm thấy credentialId để thu hồi.',
                            );
                          }
                          await _passkeyService.revoke(
                            credentialId: credentialId,
                          );
                          final credentialRemoved = await preferences.remove(
                            _passkeyCredentialIdKey,
                          );
                          final registeredAtRemoved =
                              await preferences.remove(
                                _passkeyRegisteredAtKey,
                              );
                          if (!credentialRemoved || !registeredAtRemoved) {
                            throw StateError(
                              'Máy chủ đã thu hồi Passkey nhưng không xóa '
                              'được trạng thái cục bộ.',
                            );
                          }
                          if (!mounted) return;
                          setState(() {
                            _passkeyCredentialId = null;
                            _passkeyRegisteredAt = null;
                            _passkeyEnabled = false;
                          });
                          await _recordSecurityEvent(
                            'Đã thu hồi Passkey từ máy chủ',
                          );
                        }
                        if (dialogContext.mounted) {
                          Navigator.pop(dialogContext);
                        }
                      } catch (error) {
                        if (!dialogContext.mounted) return;
                        setDialogState(() {
                          loading = false;
                          requestedEnabled = _passkeyEnabled;
                          errorText = _passkeyErrorMessage(error);
                        });
                      }
                    },
              child: Text(
                requestedEnabled == _passkeyEnabled
                    ? 'Đóng'
                    : requestedEnabled
                    ? 'Đăng ký Passkey'
                    : 'Thu hồi Passkey',
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _passkeyErrorMessage(Object error) {
    if (error is ApiException) {
      final statusCode = error.statusCode;
      if (statusCode == null) {
        return 'Lỗi mạng khi gọi API Passkey (không nhận được mã HTTP): '
            '${error.message}';
      }
      if (statusCode == 404 || statusCode == 405 || statusCode == 501) {
        return 'API Passkey chưa được hỗ trợ trên máy chủ (HTTP $statusCode). '
            'Vui lòng bàn giao mã này cho admin. ${error.message}';
      }
      if (statusCode == 401) {
        return 'Phiên đăng nhập không hợp lệ hoặc đã hết hạn (HTTP 401). '
            '${error.message}';
      }
      if (statusCode == 200 || statusCode == 201) {
        return 'Máy chủ đã nhận yêu cầu nhưng phản hồi Passkey thiếu dữ liệu '
            '(HTTP $statusCode): ${error.message}';
      }
      return 'Máy chủ từ chối yêu cầu Passkey (HTTP $statusCode): '
          '${error.message}';
    }
    return 'Không hoàn tất được yêu cầu Passkey: $error';
  }

  void _showActivityLog() {
    var activityFuture = _localStore.readActivity();
    showDialog<void>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) =>
            FutureBuilder<List<SecurityActivity>>(
          future: activityFuture,
          builder: (context, snapshot) {
            final events = snapshot.data ?? const <SecurityActivity>[];
            final cutoff = DateTime.now().subtract(const Duration(days: 30));
            final recentEvents = events
                .where((event) => event.timestamp.isAfter(cutoff))
                .toList();
            return AlertDialog(
              title: const Text('Kiểm tra hoạt động của tài khoản'),
              content: SizedBox(
                width: double.maxFinite,
                child: snapshot.connectionState != ConnectionState.done
                    ? const Center(
                        child: Padding(
                          padding: EdgeInsets.all(16),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    : snapshot.hasError
                    ? Text('Không đọc được nhật ký hoạt động: ${snapshot.error}')
                    : ListView(
                        shrinkWrap: true,
                        children: [
                          for (final event in recentEvents)
                            ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.history, color: _accent),
                              title: Text(event.action),
                              subtitle: Text(
                                '${_formatDateTime(event.timestamp)} · '
                                '${event.device}',
                              ),
                            ),
                          if (recentEvents.isEmpty)
                            const Padding(
                              padding: EdgeInsets.symmetric(vertical: 8),
                              child: Text(
                                'Chưa có hoạt động trong 30 ngày gần đây.',
                              ),
                            ),
                        ],
                      ),
              ),
              actions: [
                TextButton.icon(
                  onPressed: () async {
                    try {
                      await _localStore.clearActivity();
                      if (!dialogContext.mounted) return;
                      setDialogState(
                        () => activityFuture = _localStore.readActivity(),
                      );
                    } catch (error) {
                      _showMessage('Không xóa được nhật ký: $error');
                    }
                  },
                  icon: const Icon(Icons.delete_outline),
                  label: const Text('Xóa lịch sử'),
                ),
                TextButton(
                  onPressed: () => Navigator.pop(dialogContext),
                  child: const Text('Đóng'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  String _formatDateTime(DateTime value) {
    final local = value.toLocal();
    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year} ${local.hour.toString().padLeft(2, '0')}:'
        '${local.minute.toString().padLeft(2, '0')}';
  }

  String _formatDateOnly(String value) {
    final date = DateTime.tryParse(value);
    if (date == null) return value;
    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  Future<void> _manageDevices() async {
    late final List<LoginDevice> initialDevices;
    try {
      initialDevices = await _localStore.readLoginDevices();
    } catch (error) {
      _showMessage('Không tải được danh sách thiết bị: $error');
      return;
    }
    if (!mounted) return;
    setState(() => _loginDevices = initialDevices);
    final devices = List<LoginDevice>.from(initialDevices);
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
              MediaQuery.of(sheetContext).viewInsets.bottom + 20,
            ),
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(sheetContext).size.height * 0.75,
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text(
                    'Quản lý thiết bị đăng nhập',
                    style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Danh sách được lưu trên thiết bị này. Chưa có API server '
                    'để đăng xuất phiên từ thiết bị khác từ xa.',
                    style: TextStyle(fontSize: 12, color: Colors.black54),
                  ),
                  const SizedBox(height: 8),
                  Flexible(
                    child: ListView(
                      shrinkWrap: true,
                      children: [
                        for (final device in devices)
                          ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              device.isCurrent
                                  ? Icons.phone_android
                                  : Icons.devices,
                              color: _accent,
                            ),
                            title: Text(
                              device.isCurrent
                                  ? '${device.name} · Đang hoạt động'
                                  : device.name,
                            ),
                            subtitle: Text(
                              '${device.isCurrent ? 'Thiết bị hiện tại' : 'Hoạt động gần nhất'} · '
                              '${_formatDateTime(device.lastActiveAt)}',
                            ),
                            trailing: device.isCurrent
                                ? const Icon(
                                    Icons.check_circle,
                                    color: _accent,
                                  )
                                : IconButton(
                                    tooltip: 'Đăng xuất thiết bị',
                                    icon: const Icon(
                                      Icons.logout,
                                      color: Colors.red,
                                    ),
                                    onPressed: () async {
                                      try {
                                        final updated = devices
                                            .where(
                                              (item) => item.id != device.id,
                                            )
                                            .toList();
                                        await _localStore.saveLoginDevices(
                                          updated,
                                        );
                                        if (!sheetContext.mounted) return;
                                        devices
                                          ..clear()
                                          ..addAll(updated);
                                        setSheetState(() {});
                                        setState(
                                          () => _loginDevices = updated,
                                        );
                                        await _recordActivity(
                                          'Đã đăng xuất thiết bị ${device.name}',
                                        );
                                      } catch (error) {
                                        _showMessage(
                                          'Không cập nhật được thiết bị: $error',
                                        );
                                      }
                                    },
                                  ),
                          ),
                        if (!devices.any((device) => !device.isCurrent))
                          const Padding(
                            padding: EdgeInsets.symmetric(vertical: 12),
                            child: Text(
                              'Không có thiết bị đăng nhập nào khác được lưu trên tài khoản này.',
                              textAlign: TextAlign.center,
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 12),
                  OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _accent,
                      side: const BorderSide(color: _accent),
                    ),
                    onPressed: devices.any((device) => !device.isCurrent)
                        ? () async {
                            try {
                              final updated = devices
                                  .where((device) => device.isCurrent)
                                  .toList();
                              await _localStore.saveLoginDevices(updated);
                              if (!sheetContext.mounted) return;
                              devices
                                ..clear()
                                ..addAll(updated);
                              setSheetState(() {});
                              setState(() => _loginDevices = updated);
                              await _recordActivity(
                                'Đã đăng xuất tất cả thiết bị khác',
                              );
                            } catch (error) {
                              _showMessage(
                                'Không cập nhật được danh sách thiết bị: $error',
                              );
                            }
                          }
                        : null,
                    child: const Text('Đăng xuất tất cả thiết bị khác'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  ListTile _row(_SecuritySettingItem item) {
    return ListTile(
      leading: Icon(item.icon, color: _accent),
      title: Text(item.title),
      subtitle: item.subtitle,
      trailing:
          item.trailing ??
          const Icon(Icons.chevron_right, color: Colors.black45),
      onTap: item.onTap,
    );
  }

  Widget _group(String title, List<Widget> children) {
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
              for (var index = 0; index < children.length; index++) ...[
                if (index > 0)
                  const Divider(height: 1, indent: 54, endIndent: 12),
                children[index],
              ],
            ],
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final accountItems = [
      _row(
        _SecuritySettingItem(
          title: 'Hồ sơ của tôi',
          icon: Icons.person_outline,
          onTap: _editProfile,
          subtitle: Text(_name),
        ),
      ),
      _row(
        _SecuritySettingItem(
          title: 'Tên người dùng',
          icon: Icons.alternate_email,
          onTap: _editUsername,
          subtitle: Text(_username),
        ),
      ),
      _row(
        _SecuritySettingItem(
          title: 'Điện thoại',
          icon: Icons.phone_android,
          onTap: _editPhone,
          subtitle: Text(_maskedPhone(_phone)),
        ),
      ),
      _row(
        _SecuritySettingItem(
          title: 'Email nhận hóa đơn',
          icon: Icons.email_outlined,
          onTap: _editInvoiceEmail,
          subtitle: Text(
            _email.isEmpty ? 'Thiết lập ngay bây giờ' : _email,
            style: TextStyle(
              color: _email.isEmpty ? _accent : Colors.black54,
            ),
          ),
        ),
      ),
      _row(
        _SecuritySettingItem(
          title: 'Tài khoản mạng xã hội',
          icon: Icons.people_outline,
          onTap: _manageSocialAccounts,
          subtitle: Text(_socialAccountsSubtitle),
        ),
      ),
      _row(
        _SecuritySettingItem(
          title: 'Đổi mật khẩu',
          icon: Icons.lock_outline,
          onTap: _changePassword,
        ),
      ),
      _row(
        _SecuritySettingItem(
          title: 'Passkey',
          icon: Icons.key_outlined,
          onTap: _managePasskey,
          subtitle: Text(
            _passkeyEnabled ? 'Đã đăng ký máy chủ' : 'Đăng ký Passkey',
            style: TextStyle(color: _passkeyEnabled ? Colors.black54 : _accent),
          ),
        ),
      ),
      SwitchListTile(
        secondary: const Icon(Icons.face_retouching_natural, color: _accent),
        title: const Text('Xác Thực Bằng Khuôn Mặt'),
        subtitle: const Text(
          'Hình ảnh Khuôn Mặt có trên thiết bị của bạn, Bách Hóa 404 không '
          'lưu trữ thông tin đó. Thiết bị sẽ yêu cầu sinh trắc học khi mở lại app.',
        ),
        value: _faceAuthenticationEnabled,
        activeTrackColor: _accent,
        onChanged: _faceAuthInProgress ? null : _setBiometricLock,
      ),
      SwitchListTile(
        secondary: const Icon(Icons.flash_on_outlined, color: _accent),
        title: const Text('Đăng nhập nhanh'),
        subtitle: Text(
          _isRestrictedStaffAccount
              ? 'Không khả dụng cho tài khoản quản trị hoặc nhân viên.'
              : 'Cho phép đăng nhập nhanh trên thiết bị này · Samsung Galaxy S10+.',
        ),
        value: _isRestrictedStaffAccount ? false : _quickLoginEnabled,
        activeTrackColor: _accent,
        onChanged: _isRestrictedStaffAccount ? null : _setQuickLogin,
      ),
    ];
    final securityItems = [
      _row(
        _SecuritySettingItem(
          title: 'Kiểm tra hoạt động của tài khoản',
          icon: Icons.history,
          onTap: _showActivityLog,
          subtitle: const Text(
            'Kiểm tra những lần đăng nhập và thay đổi tài khoản trong 30 ngày gần nhất',
          ),
        ),
      ),
      _row(
        _SecuritySettingItem(
          title: 'Quản lý thiết bị đăng nhập',
          icon: Icons.devices_outlined,
          onTap: _manageDevices,
          subtitle: const Text(
            'Quản lý các thiết bị đã đăng nhập vào tài khoản Bách Hóa 404',
          ),
          trailing: _loginDevices.where((device) => !device.isCurrent).isNotEmpty
              ? const Stack(
                  clipBehavior: Clip.none,
                  children: [
                    Icon(Icons.chevron_right, color: Colors.black45),
                    Positioned(
                      right: -2,
                      top: -1,
                      child: Icon(Icons.circle, color: Colors.red, size: 7),
                    ),
                  ],
                )
              : const Icon(Icons.chevron_right, color: Colors.black45),
        ),
      ),
    ];

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: Colors.white,
        title: const Text('Tài khoản & Bảo mật'),
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 20),
        children: [
          _group('Tài Khoản', accountItems),
          _group('Bảo Mật', securityItems),
        ],
      ),
    );
  }
}