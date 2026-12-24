import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../models/order_status.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/cart_controller.dart';
import '../services/catalog_service.dart';
import '../services/order_service.dart';
import '../services/review_storage_service.dart';
import '../widgets/dispose_on_unmount.dart';
import '../widgets/product_image.dart';
import '../widgets/product_recommendation_grid.dart';

class _ReviewTarget {
  final String reviewKey;
  final int orderId;
  final int productId;
  final String orderCode;
  final String productName;
  final String? imageUrl;
  final int quantity;

  const _ReviewTarget({
    required this.reviewKey,
    required this.orderId,
    required this.productId,
    required this.orderCode,
    required this.productName,
    required this.imageUrl,
    required this.quantity,
  });
}

class MyReviewsScreen extends StatefulWidget {
  final UserModel user;
  final CartController cartController;
  final CatalogService catalogService;

  const MyReviewsScreen({
    super.key,
    required this.user,
    required this.cartController,
    required this.catalogService,
  });

  @override
  State<MyReviewsScreen> createState() => _MyReviewsScreenState();
}

class _MyReviewsScreenState extends State<MyReviewsScreen>
    with SingleTickerProviderStateMixin {
  static const _accent = Color(0xFF00897B);

  final OrderService _orderService = OrderService();
  final ReviewStorageService _reviewStorage = ReviewStorageService();
  late final TabController _tabController;

  List<_ReviewTarget> _targets = const [];
  List<Map<String, dynamic>> _reviews = const [];
  bool _isLoading = true;
  String? _errorMessage;
  final Map<String, int> _selectedRatings = {};

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  int _intValue(dynamic value) =>
      value is int ? value : int.tryParse(value?.toString() ?? '') ?? 0;

  OrderStatusStage _status(Map<String, dynamic> order) =>
      orderStatusStage(
        order['trang_thai'] ?? order['trangThai'] ?? order['status'],
      );

  List<Map<String, dynamic>> _extractOrders(dynamic data) {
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

  List<Map<String, dynamic>> _extractItems(dynamic data) {
    if (data is! Map<String, dynamic>) return const [];
    final order = data['donHang'] ?? data['don_hang'] ?? data['data'] ?? data;
    final rawItems =
        data['chiTiet'] ??
        data['chi_tiet'] ??
        (order is Map<String, dynamic>
            ? order['chiTiet'] ?? order['chi_tiet']
            : null) ??
        const [];
    if (rawItems is! List) return const [];
    return rawItems.whereType<Map<String, dynamic>>().toList();
  }

  String _orderCode(Map<String, dynamic> order, int orderId) =>
      (order['ma_don_hang'] ??
              order['ma_don'] ??
              order['maDon'] ??
              '#$orderId')
          .toString();

  List<_ReviewTarget> _targetsFromItems(
    Map<String, dynamic> order,
    int orderId,
    List<Map<String, dynamic>> items,
  ) {
    final orderCode = _orderCode(order, orderId);
    return [
      for (var index = 0; index < items.length; index++)
        _targetFromItem(items[index], orderId, orderCode, index),
    ];
  }

  _ReviewTarget _targetFromItem(
    Map<String, dynamic> item,
    int orderId,
    String orderCode,
    int index,
  ) {
    final rawProduct =
        item['sanPham'] ?? item['san_pham'] ?? item['product'];
    final product = rawProduct is Map<String, dynamic> ? rawProduct : null;
    final productId = _intValue(
      item['san_pham_id'] ??
          item['sanPhamId'] ??
          product?['id'] ??
          item['productId'],
    );
    final lineId = _intValue(
      item['id'] ?? item['chi_tiet_id'] ?? item['chiTietId'],
    );
    final rowKey = lineId > 0
        ? lineId.toString()
        : 'p${productId}_$index';
    final image = item['hinh_anh'] ??
        item['hinh_anh_url'] ??
        item['hinhAnh'] ??
        product?['hinh_anh'] ??
        product?['hinh_anh_url'] ??
        product?['hinhAnhUrl'];
    final name = item['ten_san_pham'] ??
        item['tenSanPham'] ??
        product?['ten_san_pham'] ??
        product?['tenSanPham'] ??
        'Sản phẩm';
    return _ReviewTarget(
      reviewKey: '$orderId:$rowKey',
      orderId: orderId,
      productId: productId,
      orderCode: orderCode,
      productName: name.toString(),
      imageUrl: image?.toString(),
      quantity: _intValue(item['so_luong'] ?? item['soLuong']),
    );
  }

  Future<void> _loadData() async {
    if (!mounted) return;
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final reviews = await _reviewStorage.getReviews(widget.user.id);
      if (!mounted) return;
      setState(() => _reviews = reviews);

      final orders = _extractOrders(await _orderService.getOrders())
          .where((order) => _status(order) == OrderStatusStage.delivered)
          .toList();
      final targetGroups = await Future.wait(
        orders.map((order) async {
          final orderId = _intValue(order['id']);
          if (orderId <= 0) return const <_ReviewTarget>[];
          final detail = await _orderService.getOrderDetail(orderId);
          return _targetsFromItems(
            order,
            orderId,
            _extractItems(detail),
          );
        }),
      );
      if (!mounted) return;
      setState(() {
        _targets = targetGroups.expand((group) => group).toList();
        _isLoading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không tải được dữ liệu đánh giá: $e';
        _isLoading = false;
      });
    }
  }

  Map<String, Map<String, dynamic>> get _reviewByKey => {
    for (final review in _reviews)
      review['reviewKey'].toString(): review,
  };

  List<_ReviewTarget> get _pendingTargets {
    final savedKeys = _reviewByKey.keys.toSet();
    return _targets.where((target) => !savedKeys.contains(target.reviewKey)).toList();
  }

  int get _ratingCount => _reviews.length;

  Future<void> _showReviewEditor(_ReviewTarget target) async {
    final commentController = TextEditingController();
    var rating = _selectedRatings[target.reviewKey] ?? 0;
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (sheetContext) => DisposeOnUnmount(
        notifiers: [commentController],
        child: StatefulBuilder(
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
                  'Đánh giá ${target.productName}',
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: List.generate(
                    5,
                    (index) => IconButton(
                      onPressed: () => setSheetState(() => rating = index + 1),
                      icon: Icon(
                        index < rating ? Icons.star : Icons.star_border,
                        color: const Color(0xFFFFB300),
                        size: 32,
                      ),
                    ),
                  ),
                ),
                TextField(
                  controller: commentController,
                  maxLines: 4,
                  maxLength: 500,
                  decoration: const InputDecoration(
                    labelText: 'Chia sẻ nhận xét của bạn',
                    border: OutlineInputBorder(),
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: rating == 0
                        ? null
                        : () => Navigator.pop(sheetContext, {
                            'rating': rating,
                            'comment': commentController.text.trim(),
                          }),
                    child: const Text('Gửi đánh giá'),
                  ),
                ),
              ],
            ),
          ),
        ),
        ),
      ),
    );
    if (result == null || !mounted) return;

    final savedAt = DateTime.now().toIso8601String();
    final review = <String, dynamic>{
      'reviewKey': target.reviewKey,
      'orderId': target.orderId,
      'productId': target.productId,
      'productName': target.productName,
      'imageUrl': target.imageUrl,
      'orderCode': target.orderCode,
      'quantity': target.quantity,
      'rating': result['rating'],
      'comment': result['comment'],
      'createdAt': savedAt,
    };
    try {
      await _reviewStorage.saveReview(widget.user.id, review);
      if (!mounted) return;
      setState(() {
        _selectedRatings.remove(target.reviewKey);
        _reviews = [
          ..._reviews.where(
            (item) => item['reviewKey'] != target.reviewKey,
          ),
          review,
        ];
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã lưu đánh giá trên thiết bị này.')),
      );
      _tabController.animateTo(1);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Không lưu được đánh giá: $e')),
      );
    }
  }

  Widget _buildHeader() {
    final avatar = widget.user.anhDaiDien?.trim() ?? '';
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [Color(0xFF00897B), Color(0xFF26A69A)],
        ),
      ),
      child: SafeArea(
        bottom: false,
        child: Column(
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 25,
                  backgroundColor: Colors.white,
                  backgroundImage: avatar.isEmpty ? null : NetworkImage(avatar),
                  child: avatar.isEmpty
                      ? const Icon(Icons.person, color: _accent)
                      : null,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    widget.user.hoTen.isEmpty
                        ? 'Khách hàng'
                        : widget.user.hoTen,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 17,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Row(
              children: [
                _buildMetric('Đánh giá', '$_ratingCount'),
                _buildMetric('Xu đã nhận', '0'),
                _buildMetric('Lượt thích', '0'),
                _buildMetric('Lượt xem', '0'),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildMetric(String label, String value) => Expanded(
    child: Column(
      children: [
        Text(
          value,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 3),
        Text(
          label,
          textAlign: TextAlign.center,
          style: const TextStyle(color: Colors.white70, fontSize: 11),
        ),
      ],
    ),
  );

  Widget _buildStars(int rating, {ValueChanged<int>? onSelected}) => Row(
    mainAxisSize: MainAxisSize.min,
    children: List.generate(
      5,
      (index) => IconButton(
        visualDensity: VisualDensity.compact,
        onPressed: onSelected == null ? null : () => onSelected(index + 1),
        icon: Icon(
          index < rating ? Icons.star : Icons.star_border,
          color: const Color(0xFFFFB300),
        ),
      ),
    ),
  );

  Widget _buildPendingCard(_ReviewTarget target) {
    final selectedRating = _selectedRatings[target.reviewKey] ?? 0;
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Đơn ${target.orderCode}',
              style: const TextStyle(color: Colors.black54, fontSize: 12),
            ),
            const SizedBox(height: 8),
            Row(
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: ProductNetworkImage(
                    imageUrl: target.imageUrl,
                    width: 66,
                    height: 66,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        target.productName,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                      Text('Số lượng: ${target.quantity}'),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildStars(
                  selectedRating,
                  onSelected: (value) => setState(
                    () => _selectedRatings[target.reviewKey] = value,
                  ),
                ),
                Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonal(
                    onPressed: () => _showReviewEditor(target),
                    child: const Text('Đánh giá'),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  String _reviewDate(dynamic value) {
    final date = DateTime.tryParse(value?.toString() ?? '');
    if (date == null) return 'Thời gian chưa xác định';
    return DateFormat('dd/MM/yyyy HH:mm').format(date.toLocal());
  }

  Widget _buildSavedReview(Map<String, dynamic> review) {
    final rating = _intValue(review['rating']).clamp(0, 5);
    final imageUrl = review['imageUrl']?.toString();
    final comment = review['comment']?.toString() ?? '';
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(12),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(8),
              child: ProductNetworkImage(
                imageUrl: imageUrl,
                width: 62,
                height: 62,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    review['productName']?.toString() ?? 'Sản phẩm',
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  Row(
                    children: List.generate(
                      5,
                      (index) => Icon(
                        index < rating ? Icons.star : Icons.star_border,
                        size: 18,
                        color: const Color(0xFFFFB300),
                      ),
                    ),
                  ),
                  if (comment.isNotEmpty) Text(comment),
                  const SizedBox(height: 4),
                  Text(
                    _reviewDate(review['createdAt']),
                    style: const TextStyle(fontSize: 11, color: Colors.black54),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTabContent({required bool reviewed}) {
    final pending = _pendingTargets;
    final visibleItems = reviewed
        ? _reviews.map(_buildSavedReview).toList()
        : pending.map(_buildPendingCard).toList();

    return RefreshIndicator(
      onRefresh: _loadData,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(14, 12, 14, 24),
        children: [
          if (_errorMessage != null)
            Card(
              child: ListTile(
                leading: const Icon(Icons.error_outline, color: Colors.red),
                title: Text(_errorMessage!),
                trailing: IconButton(
                  onPressed: _loadData,
                  icon: const Icon(Icons.refresh),
                ),
              ),
            ),
          if (_isLoading && visibleItems.isEmpty)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            )
          else if (visibleItems.isNotEmpty)
            ...visibleItems
          else if (reviewed || _errorMessage == null)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 22),
              child: Center(
                child: Text(
                  reviewed
                      ? 'Bạn chưa có đánh giá nào.'
                      : 'Không còn sản phẩm nào đang chờ bạn đánh giá.',
                ),
              ),
            ),
          if (!reviewed && pending.isNotEmpty) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: const Color(0xFFE0F2F1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                children: [
                  Icon(Icons.stars_outlined, color: _accent),
                  SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Chia sẻ trải nghiệm để giúp khách hàng khác chọn hàng. Xu thưởng hiện ghi nhận 0 khi chưa có hệ thống điểm.',
                    ),
                  ),
                ],
              ),
            ),
          ],
          ProductRecommendationGrid(
            catalogService: widget.catalogService,
            cartController: widget.cartController,
            userId: widget.user.id.toString(),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F7),
      appBar: AppBar(title: const Text('Đánh giá của tôi')),
      body: Column(
        children: [
          _buildHeader(),
          Material(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              labelColor: _accent,
              unselectedLabelColor: Colors.black54,
              indicatorColor: _accent,
              tabs: [
                Tab(text: 'Chưa đánh giá (${_pendingTargets.length})'),
                Tab(text: 'Đã đánh giá ($_ratingCount)'),
              ],
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildTabContent(reviewed: false),
                _buildTabContent(reviewed: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
