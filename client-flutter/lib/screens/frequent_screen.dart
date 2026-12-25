import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/api_client.dart';
import '../services/cart_controller.dart';
import '../services/frequent_notification_service.dart';
import '../widgets/dispose_on_unmount.dart';
import '../widgets/product_image.dart';

class FrequentScreen extends StatefulWidget {
  final CartController cartController;
  final FrequentService? frequentService;
  final VoidCallback? onAddedToCart;

  const FrequentScreen({
    super.key,
    required this.cartController,
    this.frequentService,
    this.onAddedToCart,
  });

  @override
  State<FrequentScreen> createState() => _FrequentScreenState();
}

class _FrequentScreenState extends State<FrequentScreen> {
  late final FrequentService _service;
  List<Map<String, dynamic>> _items = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _service = widget.frequentService ?? FrequentService();
    _loadItems();
  }

  Future<void> _loadItems() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final data = await _service.listItems();
      if (!mounted) return;
      dynamic raw = data;
      if (data is Map<String, dynamic>) {
        raw =
            data['data'] ?? data['items'] ?? data['muaThuongXuyen'] ?? const [];
      }
      final list = raw is List
          ? raw.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];
      setState(() {
        _items = list;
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
        _errorMessage = 'Không tải được danh sách mua thường xuyên.';
        _isLoading = false;
      });
    }
  }

  int _intVal(dynamic v, {int fallback = 0}) {
    if (v is int) return v;
    return int.tryParse(v?.toString() ?? '') ?? fallback;
  }

  Future<void> _togglePromo(Map<String, dynamic> item, bool value) async {
    final id = _intVal(item['id']);
    if (id <= 0) return;
    try {
      await _service.updateItem(id, nhanThongBaoKm: value);
      if (!mounted) return;
      await _loadItems();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _editQuantity(Map<String, dynamic> item) async {
    final id = _intVal(item['id']);
    if (id <= 0) return;
    final currentQty = _intVal(
      item['so_luong_mac_dinh'] ?? item['soLuongMacDinh'],
      fallback: 1,
    );
    final ctrl = TextEditingController(text: currentQty.toString());

    final nextQty = await showDialog<int>(
      context: context,
      builder: (ctx) => DisposeOnUnmount(
        notifiers: [ctrl],
        child: AlertDialog(
          title: const Text('Số lượng mặc định'),
          content: TextField(
            controller: ctrl,
            keyboardType: TextInputType.number,
            decoration: const InputDecoration(border: OutlineInputBorder()),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () {
                final parsed = int.tryParse(ctrl.text.trim());
                if (parsed != null && parsed > 0) {
                  Navigator.pop(ctx, parsed);
                }
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (nextQty == null) return;

    try {
      await _service.updateItem(id, soLuongMacDinh: nextQty);
      if (!mounted) return;
      await _loadItems();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _deleteWithUndo(Map<String, dynamic> item) async {
    final id = _intVal(item['id']);
    if (id <= 0) return;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xóa khỏi mua thường xuyên'),
        content: const Text('Bạn có chắc muốn xóa mục này không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final productMap = item['san_pham'] is Map<String, dynamic>
        ? item['san_pham'] as Map<String, dynamic>
        : item;
    final productId = _intVal(
      item['san_pham_id'] ?? item['sanPhamId'] ?? productMap['id'],
    );
    final qty = _intVal(
      item['so_luong_mac_dinh'] ?? item['soLuongMacDinh'],
      fallback: 1,
    );
    final promo =
        (item['nhan_thong_bao_km'] ?? item['nhanThongBaoKm'] ?? true) == true;

    try {
      await _service.deleteItem(id);
      if (!mounted) return;
      await _loadItems();
      if (!mounted || productId <= 0) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Đã xóa khỏi mua thường xuyên.'),
          action: SnackBarAction(
            label: 'Hoàn tác',
            onPressed: () async {
              try {
                await _service.addItem(
                  sanPhamId: productId,
                  soLuongMacDinh: qty,
                  nhanThongBaoKm: promo,
                );
                if (mounted) _loadItems();
              } catch (_) {}
            },
          ),
        ),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  void _reorderToCart(Map<String, dynamic> item) {
    final productMap = item['san_pham'] is Map<String, dynamic>
        ? item['san_pham'] as Map<String, dynamic>
        : item;
    final product = ProductModel.fromJson({
      ...productMap,
      'id': item['san_pham_id'] ?? item['sanPhamId'] ?? productMap['id'],
      'ten_san_pham':
          productMap['ten_san_pham'] ?? item['ten_san_pham'] ?? 'Sản phẩm',
      'gia_ban': productMap['gia_ban'] ?? item['gia_ban'] ?? 0,
    });
    final qty = _intVal(
      item['so_luong_mac_dinh'] ?? item['soLuongMacDinh'],
      fallback: 1,
    );

    widget.cartController.addProduct(product, quantity: qty);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('Đã thêm $qty ${product.tenSanPham} vào giỏ hàng.'),
      ),
    );
    widget.onAddedToCart?.call();
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }
    if (_errorMessage != null && _items.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(_errorMessage!),
            const SizedBox(height: 12),
            FilledButton(onPressed: _loadItems, child: const Text('Thử lại')),
          ],
        ),
      );
    }
    if (_items.isEmpty) {
      return RefreshIndicator(
        onRefresh: _loadItems,
        child: ListView(
          children: const [
            SizedBox(height: 140),
            Center(child: Text('Chưa có sản phẩm mua thường xuyên.')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadItems,
      child: ListView.separated(
        padding: const EdgeInsets.all(12),
        itemCount: _items.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          final item = _items[index];
          final productMap = item['san_pham'] is Map<String, dynamic>
              ? item['san_pham'] as Map<String, dynamic>
              : item;
          final name =
              (productMap['ten_san_pham'] ?? item['ten_san_pham'] ?? 'Sản phẩm')
                  .toString();
          final img = (productMap['hinh_anh'] ?? item['hinh_anh'])?.toString();
          final qty = _intVal(
            item['so_luong_mac_dinh'] ?? item['soLuongMacDinh'],
            fallback: 1,
          );
          final promo =
              (item['nhan_thong_bao_km'] ?? item['nhanThongBaoKm'] ?? true) ==
              true;
          final statusLabel = stockStatusLabel(
            (productMap['tinh_trang_ton'] ?? item['tinh_trang_ton'])
                ?.toString(),
          );

          return Card(
            child: Padding(
              padding: const EdgeInsets.all(10),
              child: Column(
                children: [
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: ClipRRect(
                      borderRadius: BorderRadius.circular(6),
                      child: ProductNetworkImage(
                        imageUrl: img,
                        height: 52,
                        width: 52,
                      ),
                    ),
                    title: Text(name),
                    subtitle: Text('SL mặc định: $qty · $statusLabel'),
                    trailing: FilledButton.tonal(
                      onPressed: () => _reorderToCart(item),
                      child: const Text('Đặt lại'),
                    ),
                  ),
                  Row(
                    children: [
                      Switch(
                        value: promo,
                        onChanged: (v) => _togglePromo(item, v),
                      ),
                      const Text('Nhận tin KM'),
                      const Spacer(),
                      TextButton(
                        onPressed: () => _editQuantity(item),
                        child: const Text('Sửa SL'),
                      ),
                      IconButton(
                        onPressed: () => _deleteWithUndo(item),
                        icon: const Icon(Icons.delete_outline),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }
}
