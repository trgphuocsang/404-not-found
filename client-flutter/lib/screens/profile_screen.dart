import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../models/member_tier.dart';
import '../models/order_status.dart';
import '../models/user.dart';
import '../services/avatar_picker.dart' as avatar_picker;
import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../services/cart_controller.dart';
import '../services/catalog_service.dart';
import '../services/order_service.dart';
import '../services/review_storage_service.dart';
import '../services/support_chat_service.dart';
import '../widgets/dispose_on_unmount.dart';
import 'account_security_screen.dart';
import 'account_settings_screen.dart';
import 'frequent_screen.dart';
import 'loyalty_tiers_screen.dart';
import 'my_reviews_screen.dart';
import 'notification_screen.dart';

class _AvatarPreset {
  final String id;
  final String label;
  final Color color;
  final IconData icon;

  const _AvatarPreset({
    required this.id,
    required this.label,
    required this.color,
    required this.icon,
  });
}

class ProfileScreen extends StatefulWidget {
  final UserModel initialUser;
  final CartController cartController;
  final CatalogService? catalogService;
  final AuthService? authService;
  final VoidCallback onLogout;
  final VoidCallback? onGoToCart;
  final ValueChanged<String>? onGoToOrders;
  final VoidCallback? onUnreadChanged;
  final int refreshKey;

  const ProfileScreen({
    super.key,
    required this.initialUser,
    required this.cartController,
    required this.onLogout,
    this.catalogService,
    this.authService,
    this.onGoToCart,
    this.onGoToOrders,
    this.onUnreadChanged,
    this.refreshKey = 0,
  });

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  static const _accent = Color(0xFF00897B);
  static const _avatarPresets = [
    _AvatarPreset(
      id: 'teal',
      label: 'Xanh ngọc',
      color: Color(0xFF00897B),
      icon: Icons.person,
    ),
    _AvatarPreset(
      id: 'blue',
      label: 'Xanh dương',
      color: Color(0xFF1976D2),
      icon: Icons.face,
    ),
    _AvatarPreset(
      id: 'orange',
      label: 'Cam',
      color: Color(0xFFEF6C00),
      icon: Icons.pets,
    ),
    _AvatarPreset(
      id: 'purple',
      label: 'Tím',
      color: Color(0xFF7E57C2),
      icon: Icons.eco,
    ),
  ];

  late UserModel _user;
  String? _avatarOverride;
  final OrderService _orderService = OrderService();
  final ReviewStorageService _reviewStorage = ReviewStorageService();
  List<Map<String, dynamic>> _orders = const [];
  List<Map<String, dynamic>> _reviews = const [];
  bool _isRefreshing = false;
  bool _hasLoadedOrders = false;
  String? _errorMessage;
  String? _ordersError;
  String? _reviewsError;

  @override
  void initState() {
    super.initState();
    _user = widget.initialUser;
    _loadSavedAvatar();
    _refreshData();
  }

  @override
  void didUpdateWidget(covariant ProfileScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialUser.id != widget.initialUser.id) {
      _user = widget.initialUser;
      _avatarOverride = null;
      _loadSavedAvatar();
    }
    if (oldWidget.refreshKey != widget.refreshKey) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _refreshData();
      });
    }
  }

  Future<void> _refreshData() async {
    if (!mounted) return;
    setState(() {
      _isRefreshing = true;
      _errorMessage = null;
      _ordersError = null;
    });
    await Future.wait([
      _refreshProfile(),
      _refreshOrders(),
      _refreshReviews(),
    ]);
    if (mounted) setState(() => _isRefreshing = false);
  }

  Future<void> _refreshProfile() async {
    final auth = widget.authService;
    if (auth == null) return;
    try {
      final fresh = await auth.getCurrentUser();
      final preferences = await SharedPreferences.getInstance();
      final updated = _withLocalProfileOverrides(fresh, preferences);
      if (mounted) setState(() => _user = updated);
    } on ApiException catch (e) {
      if (mounted) setState(() => _errorMessage = e.message);
    } catch (e) {
      if (mounted) setState(() => _errorMessage = 'Không làm mới được hồ sơ: $e');
    }
  }

  Future<void> _refreshOrders() async {
    try {
      final data = await _orderService.getOrders();
      dynamic raw = data;
      if (data is Map<String, dynamic>) {
        raw = data['data'] ?? data['items'] ?? data['donHang'] ?? data['don_hang'];
      }
      if (raw is! List) {
        throw const FormatException('Danh sách đơn hàng có định dạng không hợp lệ.');
      }
      if (!mounted) return;
      setState(() {
        _orders = raw.whereType<Map<String, dynamic>>().toList();
        _hasLoadedOrders = true;
        _ordersError = null;
      });
    } on ApiException catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = e.message;
          _ordersError = e.message;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _errorMessage = 'Không tải được dữ liệu đơn hàng: $e';
          _ordersError = _errorMessage;
        });
      }
    }
  }

  Future<void> _refreshReviews() async {
    try {
      final reviews = await _reviewStorage.getReviews(_user.id);
      if (!mounted) return;
      setState(() {
        _reviews = reviews;
        _reviewsError = null;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _reviewsError = 'Không đọc được đánh giá đã lưu: $e');
    }
  }

  OrderStatusStage _status(Map<String, dynamic> order) =>
      orderStatusStage(
        order['trang_thai'] ?? order['trangThai'] ?? order['status'],
      );

  DateTime? _orderDate(Map<String, dynamic> order) => DateTime.tryParse(
    (order['ngay_dat'] ?? order['created_at'] ?? order['createdAt'] ?? '')
        .toString(),
  );

  int get _validOrdersThisMonth {
    final now = DateTime.now();
    return _orders.where((order) {
      if (_status(order) == OrderStatusStage.cancelled) return false;
      final date = _orderDate(order)?.toLocal();
      return date != null && date.year == now.year && date.month == now.month;
    }).length;
  }

  List<Map<String, dynamic>> get _deliveredOrders => _orders
      .where((order) => _status(order) == OrderStatusStage.delivered)
      .toList();

  int get _pendingRatingCount => _deliveredOrders
      .where(_hasPendingReview)
      .length;

  MemberTier get _currentMemberTier =>
      MemberTier.fromMonthlyOrderCount(_validOrdersThisMonth);

  String? get _voucherOffer {
    if (!_hasLoadedOrders || _ordersError != null) return null;
    final tier = _currentMemberTier;
    return '${tier.voucherCode} · Giảm ${tier.discountPercent}% tiền hàng';
  }

  int _countOrders(OrderStatusStage stage) => _orders
      .where((order) => _status(order) == stage)
      .length;

  bool _hasPendingReview(Map<String, dynamic> order) {
    final orderId =
        int.tryParse((order['id'] ?? '').toString()) ?? 0;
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

  Widget _buildAvatar({double size = 58}) {
    final avatar = _avatarOverride ?? _user.anhDaiDien?.trim() ?? '';
    if (avatar == 'preset:default') {
      return CircleAvatar(
        radius: size / 2,
        backgroundColor: Colors.white,
        child: Icon(Icons.person, size: size * 0.6, color: _accent),
      );
    }
    for (final preset in _avatarPresets) {
      if (avatar == 'preset:${preset.id}') {
        return CircleAvatar(
          radius: size / 2,
          backgroundColor: preset.color,
          child: Icon(
            preset.icon,
            size: size * 0.6,
            color: Colors.white,
          ),
        );
      }
    }
    return CircleAvatar(
      radius: size / 2,
      backgroundColor: Colors.white,
      child: ClipOval(
        child: avatar.isEmpty
            ? Icon(Icons.person, size: size * 0.6, color: _accent)
            : _avatarImage(avatar, size),
      ),
    );
  }

  Widget _avatarImage(String avatar, double size) {
    final isNetworkImage =
        avatar.startsWith('http://') || avatar.startsWith('https://');
    return isNetworkImage
        ? Image.network(
            avatar,
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                Icon(Icons.person, size: size * 0.6, color: _accent),
          )
        : Image.file(
            File(avatar),
            width: size,
            height: size,
            fit: BoxFit.cover,
            errorBuilder: (_, _, _) =>
                Icon(Icons.person, size: size * 0.6, color: _accent),
          );
  }

  String get _avatarPreferencesKey => 'profile_avatar_${_user.id}';

  Future<void> _pickAvatarFromGallery() async {
    final userId = _user.id.toString();
    try {
      final path = await avatar_picker.pickAvatarFromGallery(userId);
      if (path == null || !mounted || _user.id.toString() != userId) return;
      setState(() => _avatarOverride = path);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã cập nhật ảnh đại diện.')),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không chọn được ảnh đại diện: $error')),
      );
    }
  }

  Future<void> _loadSavedAvatar() async {
    try {
      final userId = _user.id;
      final preferences = await SharedPreferences.getInstance();
      final savedAvatar = preferences.getString('profile_avatar_$userId')?.trim();
      if (!mounted || _user.id != userId) return;
      setState(() {
        _avatarOverride = savedAvatar == null || savedAvatar.isEmpty
            ? null
            : savedAvatar;
        _user = _withLocalProfileOverrides(_user, preferences);
      });
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không tải được ảnh đại diện đã lưu: $error')),
      );
    }
  }

  UserModel _withLocalProfileOverrides(
    UserModel user,
    SharedPreferences preferences,
  ) {
    final name = preferences.getString('profile_name_${user.id}')?.trim();
    final phone = preferences.getString('profile_phone_${user.id}')?.trim();
    final email = preferences.getString('invoice_email_${user.id}')?.trim();
    return UserModel(
      id: user.id,
      hoTen: name == null || name.isEmpty ? user.hoTen : name,
      soDienThoai: phone == null || phone.isEmpty ? user.soDienThoai : phone,
      email: email == null || email.isEmpty ? user.email : email,
      anhDaiDien: user.anhDaiDien,
      vaiTro: user.vaiTro,
      trangThai: user.trangThai,
    );
  }

  Future<void> _saveAvatar(String? avatar) async {
    try {
      final preferences = await SharedPreferences.getInstance();
      final saved = avatar == null
          ? await preferences.remove(_avatarPreferencesKey)
          : await preferences.setString(_avatarPreferencesKey, avatar);
      if (!saved) {
        throw StateError('Không thể lưu thay đổi ảnh đại diện.');
      }
      if (!mounted) return;
      setState(() => _avatarOverride = avatar);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            avatar == null
                ? 'Đã khôi phục ảnh đại diện mặc định.'
                : 'Đã cập nhật ảnh đại diện.',
          ),
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được ảnh đại diện: $error')),
      );
    }
  }

  Widget _buildHeader() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 10, 8, 24),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF00897B), Color(0xFF26A69A)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Tooltip(
                  message: 'Đổi ảnh đại diện',
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: _showAvatarOptions,
                    child: _buildAvatar(),
                  ),
                ),
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    width: 22,
                    height: 22,
                    decoration: BoxDecoration(
                      color: Colors.white,
                      shape: BoxShape.circle,
                      border: Border.all(color: _accent),
                    ),
                    child: const Icon(
                      Icons.camera_alt,
                      size: 13,
                      color: _accent,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    _user.hoTen.isEmpty ? 'Khách hàng' : _user.hoTen,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      Flexible(
                        child: InkWell(
                          borderRadius: BorderRadius.circular(20),
                          onTap: _openLoyaltyTiers,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withValues(alpha: 0.2),
                              borderRadius: BorderRadius.circular(20),
                              border: Border.all(color: Colors.white54),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Flexible(
                                  child: Text(
                                    _currentMemberTier.name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: Colors.white,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 3),
                                const Icon(
                                  Icons.info_outline,
                                  color: Colors.white,
                                  size: 12,
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 6),
                      Flexible(
                        child: Text(
                          '$_validOrdersThisMonth đơn tháng này',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 11,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              onPressed: _showSettings,
              tooltip: 'Cài đặt tài khoản',
              color: Colors.white,
              icon: const Icon(Icons.settings_outlined),
            ),
            AnimatedBuilder(
              animation: widget.cartController,
              builder: (context, _) {
                final quantity = widget.cartController.totalQuantity;
                return IconButton(
                  onPressed: widget.onGoToCart,
                  tooltip: 'Giỏ hàng',
                  color: Colors.white,
                  icon: Badge(
                    isLabelVisible: quantity > 0,
                    label: Text('$quantity'),
                    child: const Icon(Icons.shopping_cart_outlined),
                  ),
                );
              },
            ),
            IconButton(
              onPressed: _showSupportChat,
              tooltip: 'Chat hỗ trợ',
              color: Colors.white,
              icon: const Icon(Icons.chat_bubble_outline),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildVoucherBanner() {
    final offer = _voucherOffer;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: _showVoucherList,
      child: Ink(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFFF3D6), Color(0xFFFFE6B3)],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFFFC45C)),
        ),
        child: Row(
          children: [
            const CircleAvatar(
              backgroundColor: Color(0xFFFFD98A),
              child: Icon(Icons.local_offer_outlined, color: Color(0xFFB05A00)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    'Ưu đãi dành cho bạn',
                    style: TextStyle(
                      color: Color(0xFF8A4700),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    _isRefreshing
                        ? 'Đang kiểm tra voucher...'
                        : _ordersError != null
                        ? 'Không thể xác minh voucher. Chạm để thử lại'
                        : offer ?? 'Tích lũy đơn trong tháng để mở voucher',
                    style: const TextStyle(color: Color(0xFF744000)),
                  ),
                ],
              ),
            ),
            const Icon(Icons.chevron_right, color: Color(0xFF8A4700)),
          ],
        ),
      ),
    );
  }

  Widget _buildPurchaseCard() {
    final shortcuts = [
      (
        'Chờ xác nhận',
        Icons.pending_actions_outlined,
        _countOrders(OrderStatusStage.pending),
        () => widget.onGoToOrders?.call('pending'),
      ),
      (
        'Chờ lấy hàng',
        Icons.inventory_2_outlined,
        _countOrders(OrderStatusStage.preparing),
        () => widget.onGoToOrders?.call('preparing'),
      ),
      (
        'Chờ giao hàng',
        Icons.local_shipping_outlined,
        _countOrders(OrderStatusStage.delivering),
        () => widget.onGoToOrders?.call('delivering'),
      ),
      (
        'Đánh giá',
        Icons.star_outline,
        _pendingRatingCount,
        _openReviews,
      ),
    ];

    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
        child: Column(
          children: [
            Row(
              children: [
                const Expanded(
                  child: Text(
                    'Đơn mua',
                    style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
                TextButton(
                  onPressed: () => widget.onGoToOrders?.call('all'),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text('Xem lịch sử mua hàng'),
                      Icon(Icons.chevron_right, size: 18),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Row(
              children: shortcuts.map((item) {
                final (label, icon, count, onTap) = item;
                return Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(12),
                    onTap: onTap,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Column(
                        children: [
                          Badge(
                            isLabelVisible: count > 0,
                            label: Text('$count'),
                            child: Icon(icon, size: 27, color: _accent),
                          ),
                          const SizedBox(height: 8),
                          Text(
                            label,
                            textAlign: TextAlign.center,
                            style: const TextStyle(fontSize: 11),
                          ),
                        ],
                      ),
                    ),
                  ),
                );
              }).toList(),
            ),
            if (_reviewsError != null) ...[
              const SizedBox(height: 8),
              Text(
                _reviewsError!,
                style: TextStyle(
                  color: Theme.of(context).colorScheme.error,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildAccountTools() {
    return Card(
      color: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: Column(
        children: [
          ListTile(
            leading: const Icon(Icons.repeat, color: _accent),
            title: const Text('Mua thường xuyên'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => Scaffold(
                    appBar: AppBar(title: const Text('Mua thường xuyên')),
                    body: FrequentScreen(
                      cartController: widget.cartController,
                      onAddedToCart: () {
                        Navigator.of(context).pop();
                        widget.onGoToCart?.call();
                      },
                    ),
                  ),
                ),
              );
            },
          ),
          const Divider(height: 1),
          ListTile(
            leading: const Icon(Icons.notifications_outlined, color: _accent),
            title: const Text('Thông báo'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Navigator.of(context).push(
                MaterialPageRoute(
                  builder: (_) => NotificationScreen(
                    onUnreadChanged: widget.onUnreadChanged,
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  void _showAvatarOptions() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const ListTile(
              title: Text(
                'Ảnh đại diện',
                style: TextStyle(fontWeight: FontWeight.bold),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_outlined, color: _accent),
              title: const Text('Chọn ảnh từ thư viện'),
              onTap: () async {
                Navigator.pop(sheetContext);
                await _pickAvatarFromGallery();
              },
            ),
            ListTile(
              leading: const Icon(Icons.link, color: _accent),
              title: const Text('Dán URL ảnh'),
              onTap: () {
                Navigator.pop(sheetContext);
                _showAvatarUrlDialog();
              },
            ),
            ListTile(
              leading: const Icon(Icons.face_retouching_natural, color: _accent),
              title: const Text('Chọn avatar mẫu'),
              onTap: () {
                Navigator.pop(sheetContext);
                _showAvatarPresets();
              },
            ),
            ListTile(
              leading: const Icon(Icons.restore, color: _accent),
              title: const Text('Khôi phục mặc định'),
              onTap: () {
                Navigator.pop(sheetContext);
                _saveAvatar(null);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _showAvatarUrlDialog() async {
    final currentAvatar = _avatarOverride ?? '';
    final controller = TextEditingController(
      text: currentAvatar.startsWith('http') ? currentAvatar : '',
    );
    String? errorText;
    final url = await showDialog<String>(
      context: context,
      builder: (dialogContext) => DisposeOnUnmount(
        notifiers: [controller],
        child: StatefulBuilder(
          builder: (dialogContext, setDialogState) => AlertDialog(
            title: const Text('Dán URL ảnh'),
            content: TextField(
              controller: controller,
              keyboardType: TextInputType.url,
              textInputAction: TextInputAction.done,
              decoration: InputDecoration(
                hintText: 'https://...',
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
                  final uri = Uri.tryParse(value);
                  if (uri == null ||
                      !{'http', 'https'}.contains(uri.scheme.toLowerCase()) ||
                      uri.host.isEmpty) {
                    setDialogState(
                      () => errorText = 'Vui lòng nhập URL ảnh http hoặc https hợp lệ.',
                    );
                    return;
                  }
                  Navigator.pop(dialogContext, value);
                },
                child: const Text('Lưu'),
              ),
            ],
          ),
        ),
      ),
    );
    if (url != null) await _saveAvatar(url);
  }

  void _showAvatarPresets() {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text(
                'Chọn avatar mẫu',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 18),
              Wrap(
                alignment: WrapAlignment.center,
                spacing: 20,
                runSpacing: 12,
                children: [
                  for (final preset in _avatarPresets)
                    InkWell(
                      borderRadius: BorderRadius.circular(12),
                      onTap: () {
                        Navigator.pop(sheetContext);
                        _saveAvatar('preset:${preset.id}');
                      },
                      child: SizedBox(
                        width: 72,
                        child: Column(
                          children: [
                            CircleAvatar(
                              radius: 25,
                              backgroundColor: preset.color,
                              child: Icon(
                                preset.icon,
                                color: Colors.white,
                                size: 28,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              preset.label,
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 12),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _openLoyaltyTiers() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => LoyaltyTiersScreen(
          user: _user,
          monthlyOrderCount: _validOrdersThisMonth,
          orders: _orders,
          hasLoadedOrders: _hasLoadedOrders,
          orderLoadError: _ordersError,
          onOpenCart: widget.onGoToCart,
        ),
      ),
    );
  }

  Future<void> _openReviews() async {
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => MyReviewsScreen(
          user: _user,
          cartController: widget.cartController,
          catalogService: widget.catalogService ?? CatalogService(),
        ),
      ),
    );
    if (mounted) await _refreshReviews();
  }

  Future<void> _showSettings() async {
    await Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AccountSettingsScreen(
          initialUser: _user,
          onProfileUpdated: (updatedUser) {
            if (mounted) {
              setState(() {
                _user = updatedUser;
                _avatarOverride = null;
              });
            }
          },
          onLogout: widget.onLogout,
        ),
      ),
    );
  }

  void _showVoucherList() {
    final offer = _voucherOffer;
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'Voucher khả dụng',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              if (_isRefreshing)
                const LinearProgressIndicator()
              else if (_ordersError != null)
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Không tải được điều kiện voucher: $_ordersError',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(sheetContext);
                        _refreshData();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Thử lại'),
                    ),
                  ],
                )
              else if (offer == null)
                const Text(
                  'Hiện chưa có voucher phù hợp. Hãy đặt đơn hợp lệ trong tháng để nhận ưu đãi thân thiết.',
                )
              else
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: const Color(0xFFE0F2F1),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: _accent),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.local_offer_outlined, color: _accent),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          '$offer\nChỉ áp dụng một voucher tốt nhất; không giảm phí ship.',
                          style: const TextStyle(fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 12),
              const Text(
                'Voucher sẽ được kiểm tra lại khi đặt hàng.',
                style: TextStyle(fontSize: 12, color: Colors.black54),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSupportChat() {
    final service = SupportChatService(userId: _user.id.toString());
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => _SupportChatSheet(
        service: service,
        orders: _orders,
        monthlyOrderCount: _validOrdersThisMonth,
        orderLoadError: _ordersError,
        onViewOrders: widget.onGoToOrders == null
            ? null
            : () => widget.onGoToOrders?.call('all'),
        onOpenCart: widget.onGoToCart,
        onOpenSecurity: _openSecuritySettings,
      ),
    );
  }

  void _openSecuritySettings() {
    Navigator.of(context).push<void>(
      MaterialPageRoute<void>(
        builder: (_) => AccountSecurityScreen(
          initialUser: _user,
          onProfileUpdated: (updatedUser) {
            if (mounted) setState(() => _user = updatedUser);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F7),
      body: RefreshIndicator(
        onRefresh: _refreshData,
        child: ListView(
          padding: EdgeInsets.zero,
          children: [
            _buildHeader(),
            Padding(
              padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
              child: Column(
                children: [
                  if (_isRefreshing) const LinearProgressIndicator(minHeight: 2),
                  if (_errorMessage != null) ...[
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.error_outline, color: Colors.red),
                        title: Text(_errorMessage!),
                        trailing: IconButton(
                          onPressed: _refreshData,
                          icon: const Icon(Icons.refresh),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                  ],
                  _buildVoucherBanner(),
                  const SizedBox(height: 12),
                  _buildPurchaseCard(),
                  const SizedBox(height: 12),
                  _buildAccountTools(),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _SupportChatSheet extends StatefulWidget {
  final SupportChatService service;
  final List<Map<String, dynamic>> orders;
  final int monthlyOrderCount;
  final String? orderLoadError;
  final VoidCallback? onViewOrders;
  final VoidCallback? onOpenCart;
  final VoidCallback? onOpenSecurity;

  const _SupportChatSheet({
    required this.service,
    required this.orders,
    required this.monthlyOrderCount,
    required this.orderLoadError,
    required this.onViewOrders,
    required this.onOpenCart,
    required this.onOpenSecurity,
  });

  @override
  State<_SupportChatSheet> createState() => _SupportChatSheetState();
}

class _SupportChatSheetState extends State<_SupportChatSheet> {
  static const _accent = Color(0xFF00897B);
  static const _paleTeal = Color(0xFFE0F2F1);
  static const _maxMessages = 50;

  final _messageController = TextEditingController();
  final _scrollController = ScrollController();
  final List<SupportChatMessage> _messages = [];

  SupportChatSnapshot? _snapshot;
  String? _errorMessage;
  bool _isLoading = true;
  bool _isTyping = false;

  @override
  void initState() {
    super.initState();
    _loadChat();
  }

  @override
  void dispose() {
    _messageController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadChat() async {
    var historyLoaded = false;
    try {
      final history = await widget.service.loadHistory();
      if (!mounted) return;
      _messages
        ..clear()
        ..addAll(history);
      historyLoaded = true;
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Không tải được lịch sử chat: $error');
    }

    try {
      final snapshot = await widget.service.loadSnapshot(
        orders: widget.orders,
        monthlyOrderCount: widget.monthlyOrderCount,
        orderLoadError: widget.orderLoadError,
      );
      if (!mounted) return;
      setState(() {
        _snapshot = snapshot;
        _isLoading = false;
        if (historyLoaded && _messages.isEmpty) {
          _messages.add(
            const SupportChatMessage(
              isUser: false,
              text:
                  'Xin chào! Mình có thể hỗ trợ bạn về đơn hàng, giao hàng, voucher và tài khoản.',
            ),
          );
        }
      });
      if (historyLoaded && _messages.length == 1) await _saveHistory();
      _scrollToLatest();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không tải được dữ liệu hỗ trợ: $error';
        _isLoading = false;
      });
    }
  }

  Future<void> _sendMessage(String value) async {
    final text = value.trim();
    if (text.isEmpty || _isTyping || _snapshot == null) return;

    _messageController.clear();
    setState(() {
      _appendMessage(SupportChatMessage(isUser: true, text: text));
      _isTyping = true;
      _errorMessage = null;
    });
    _scrollToLatest();
    await _saveHistory();

    await Future<void>.delayed(const Duration(milliseconds: 400));
    if (!mounted) return;
    final reply = widget.service.replyTo(text, _snapshot!);
    setState(() {
      _isTyping = false;
      _appendMessage(reply);
    });
    _scrollToLatest();
    await _saveHistory();
  }

  void _appendMessage(SupportChatMessage message) {
    _messages.add(message);
    if (_messages.length > _maxMessages) {
      _messages.removeRange(0, _messages.length - _maxMessages);
    }
  }

  Future<void> _saveHistory() async {
    try {
      await widget.service.saveHistory(_messages);
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Không lưu được lịch sử chat: $error');
    }
  }

  Future<void> _clearHistory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa lịch sử chat?'),
        content: const Text('Toàn bộ tin nhắn hỗ trợ đã lưu trên thiết bị sẽ bị xóa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa lịch sử'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await widget.service.clearHistory();
      if (!mounted) return;
      setState(() {
        _messages.clear();
        _errorMessage = null;
      });
      _scrollToLatest();
    } catch (error) {
      if (mounted) setState(() => _errorMessage = 'Không xóa được lịch sử chat: $error');
    }
  }

  void _scrollToLatest() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!_scrollController.hasClients) return;
      _scrollController.animateTo(
        _scrollController.position.maxScrollExtent,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOut,
      );
    });
  }

  Future<void> _runAction(SupportChatAction action) async {
    switch (action.type) {
      case SupportChatActionType.viewOrders:
        final callback = widget.onViewOrders;
        if (callback == null) return;
        Navigator.of(context).pop();
        callback();
        break;
      case SupportChatActionType.openCart:
        final callback = widget.onOpenCart;
        if (callback == null) return;
        Navigator.of(context).pop();
        callback();
        break;
      case SupportChatActionType.openSecurity:
        final callback = widget.onOpenSecurity;
        if (callback == null) return;
        Navigator.of(context).pop();
        callback();
        break;
      case SupportChatActionType.copyAdminReport:
        final snapshot = _snapshot;
        if (snapshot == null) return;
        try {
          await Clipboard.setData(
            ClipboardData(text: widget.service.buildAdminReport(snapshot)),
          );
          if (!mounted) return;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Đã sao chép báo cáo cho admin.')),
          );
        } catch (error) {
          if (mounted) {
            setState(() => _errorMessage = 'Không sao chép được báo cáo: $error');
          }
        }
    }
  }

  @override
  Widget build(BuildContext context) {
    final snapshot = _snapshot;
    final bottomInset = MediaQuery.viewInsetsOf(context).bottom;
    final screenHeight = MediaQuery.sizeOf(context).height;
    return SafeArea(
      child: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: SizedBox(
          height:
              (screenHeight - bottomInset).clamp(0.0, screenHeight).toDouble() *
              0.78,
          child: Column(
            children: [
              _buildHeader(),
              if (_errorMessage != null) _buildErrorBanner(_errorMessage!),
              if (_isLoading)
                const LinearProgressIndicator(color: _accent, minHeight: 2)
              else if (snapshot != null)
                _buildSuggestions(snapshot),
              const Divider(height: 1),
              Expanded(
                child: _isLoading
                    ? const Center(
                        child: CircularProgressIndicator(color: _accent),
                      )
                    : _buildMessageList(),
              ),
              _buildComposer(),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildHeader() => Padding(
    padding: const EdgeInsets.fromLTRB(16, 2, 8, 8),
    child: Row(
      children: [
        const CircleAvatar(
          radius: 17,
          backgroundColor: _paleTeal,
          child: Icon(Icons.support_agent, color: _accent, size: 21),
        ),
        const SizedBox(width: 10),
        const Expanded(
          child: Text(
            'Chat hỗ trợ Bách Hóa 404',
            style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
          ),
        ),
        IconButton(
          onPressed: _clearHistory,
          tooltip: 'Xóa lịch sử chat',
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    ),
  );

  Widget _buildErrorBanner(String message) => Container(
    width: double.infinity,
    margin: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    padding: const EdgeInsets.all(9),
    decoration: BoxDecoration(
      color: const Color(0xFFFFEBEE),
      borderRadius: BorderRadius.circular(10),
    ),
    child: Text(
      message,
      style: const TextStyle(color: Color(0xFFB71C1C), fontSize: 12),
    ),
  );

  Widget _buildSuggestions(SupportChatSnapshot snapshot) => Padding(
    padding: const EdgeInsets.fromLTRB(12, 0, 12, 8),
    child: Wrap(
      spacing: 7,
      runSpacing: 4,
      children: widget.service
          .suggestedQuestions(snapshot)
          .map(
            (question) => ActionChip(
              visualDensity: VisualDensity.compact,
              side: const BorderSide(color: _accent),
              label: Text(question),
              labelStyle: const TextStyle(color: _accent, fontSize: 12),
              onPressed: () => _sendMessage(question),
            ),
          )
          .toList(),
    ),
  );

  Widget _buildMessageList() => ListView.builder(
    controller: _scrollController,
    padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
    itemCount: _messages.length + (_isTyping ? 1 : 0),
    itemBuilder: (context, index) {
      if (_isTyping && index == _messages.length) {
        return _buildTypingIndicator();
      }
      return _buildMessage(_messages[index]);
    },
  );

  Widget _buildMessage(SupportChatMessage message) {
    final alignment = message.isUser
        ? CrossAxisAlignment.end
        : CrossAxisAlignment.start;
    final bubbleColor = message.isUser ? _paleTeal : const Color(0xFFF3F5F5);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 5),
      child: Column(
        crossAxisAlignment: alignment,
        children: [
          Container(
            constraints: BoxConstraints(
              maxWidth: MediaQuery.sizeOf(context).width * 0.78,
            ),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
            decoration: BoxDecoration(
              color: bubbleColor,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Text(message.text),
          ),
          if (!message.isUser && message.cardTitle != null)
            _buildMessageCard(message),
          if (!message.isUser && message.actions.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 5),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: message.actions
                    .take(2)
                    .map(
                      (action) => OutlinedButton(
                        onPressed: _isLoading
                            ? null
                            : () => _runAction(action),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: _accent,
                          visualDensity: VisualDensity.compact,
                          side: const BorderSide(color: _accent),
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                        ),
                        child: Text(
                          action.label,
                          style: const TextStyle(fontSize: 12),
                        ),
                      ),
                    )
                    .toList(),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildMessageCard(SupportChatMessage message) => Container(
    constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.82),
    width: double.infinity,
    margin: const EdgeInsets.only(top: 5),
    padding: const EdgeInsets.all(11),
    decoration: BoxDecoration(
      color: Colors.white,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: _accent.withValues(alpha: 0.28)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          message.cardTitle!,
          style: const TextStyle(
            color: _accent,
            fontWeight: FontWeight.w700,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 4),
        for (final line in message.cardLines)
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Text(line, style: const TextStyle(fontSize: 12)),
          ),
      ],
    ),
  );

  Widget _buildTypingIndicator() => Align(
    alignment: Alignment.centerLeft,
    child: Container(
      margin: const EdgeInsets.symmetric(vertical: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: BoxDecoration(
        color: const Color(0xFFF3F5F5),
        borderRadius: BorderRadius.circular(14),
      ),
      child: const Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          SizedBox(
            width: 14,
            height: 14,
            child: CircularProgressIndicator(
              color: _accent,
              strokeWidth: 2,
            ),
          ),
          SizedBox(width: 8),
          Text('Đang nhập...', style: TextStyle(fontSize: 12)),
        ],
      ),
    ),
  );

  Widget _buildComposer() => Padding(
    padding: const EdgeInsets.fromLTRB(12, 8, 8, 10),
    child: Row(
      children: [
        Expanded(
          child: TextField(
            controller: _messageController,
            enabled: !_isLoading && _snapshot != null,
            textInputAction: TextInputAction.send,
            onSubmitted: _sendMessage,
            decoration: InputDecoration(
              hintText: 'Nhập tin nhắn...',
              isDense: true,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 15,
                vertical: 11,
              ),
            ),
          ),
        ),
        const SizedBox(width: 6),
        IconButton.filled(
          onPressed: _isTyping || _isLoading || _snapshot == null
              ? null
              : () => _sendMessage(_messageController.text),
          style: IconButton.styleFrom(backgroundColor: _accent),
          tooltip: 'Gửi tin nhắn',
          icon: const Icon(Icons.send),
        ),
      ],
    ),
  );
}
