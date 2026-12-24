import 'package:flutter/material.dart';

import '../models/product.dart';
import 'cart_screen.dart';
import '../services/api_client.dart';
import '../services/cart_controller.dart';
import '../services/catalog_service.dart';
import '../services/frequent_notification_service.dart';
import '../widgets/product_image.dart';

class ProductDetailScreen extends StatefulWidget {
  final ProductModel initialProduct;
  final CartController cartController;
  final String userId;
  final CatalogService? catalogService;
  final FrequentService? frequentService;

  const ProductDetailScreen({
    super.key,
    required this.initialProduct,
    required this.cartController,
    required this.userId,
    this.catalogService,
    this.frequentService,
  });

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  static const Color _greenPrimary = Color(0xFF1B5E20);
  static const Color _greenAccent = Color(0xFF2E7D32);
  static const Color _surfaceTint = Color(0xFFF5F8F5);

  late final CatalogService _catalogService;
  late final FrequentService _frequentService;
  late ProductModel _product;
  int _quantity = 1;
  bool _isLoadingDetail = false;
  bool _isSavingFrequent = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _catalogService = widget.catalogService ?? CatalogService();
    _frequentService = widget.frequentService ?? FrequentService();
    _product = widget.initialProduct;
    _loadDetail();
  }

  Future<void> _loadDetail() async {
    if (_product.id <= 0) return;
    setState(() {
      _isLoadingDetail = true;
      _errorMessage = null;
    });
    try {
      final fresh = await _catalogService.getProductDetail(_product.id);
      if (!mounted) return;
      setState(() {
        _product = fresh;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Không tải được chi tiết sản phẩm.');
    } finally {
      if (mounted) {
        setState(() => _isLoadingDetail = false);
      }
    }
  }

  Future<void> _addToFrequent() async {
    setState(() => _isSavingFrequent = true);
    try {
      await _frequentService.addItem(
        sanPhamId: _product.id,
        soLuongMacDinh: _quantity,
        nhanThongBaoKm: true,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã thêm vào danh sách mua thường xuyên.')),
      );
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Không thể lưu mua thường xuyên.')),
      );
    } finally {
      if (mounted) {
        setState(() => _isSavingFrequent = false);
      }
    }
  }

  Future<void> _buyNow() async {
    final checkoutCart = CartController()
      ..addProduct(_product, quantity: _quantity);
    bool? orderPlaced;
    try {
      orderPlaced = await Navigator.of(context).push<bool>(
        MaterialPageRoute<bool>(
          builder: (checkoutContext) => Scaffold(
            appBar: AppBar(title: const Text('Thanh toán')),
            body: CartScreen(
              cartController: checkoutCart,
              userId: widget.userId,
              onOrderSuccess: () =>
                  Navigator.of(checkoutContext).pop(true),
            ),
          ),
        ),
      );
    } finally {
      checkoutCart.dispose();
    }

    if (orderPlaced == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đặt hàng thành công.')),
      );
    }
  }

  String _formatVnd(double value) {
    final rounded = value.round().toString();
    final buf = StringBuffer();
    for (int i = 0; i < rounded.length; i++) {
      if (i > 0 && (rounded.length - i) % 3 == 0) buf.write('.');
      buf.write(rounded[i]);
    }
    return '${buf.toString()} đ';
  }

  @override
  Widget build(BuildContext context) {
    final isOutOfStock =
        (_product.tinhTrangTon ?? '').toUpperCase() == 'HET_HANG';

    return Scaffold(
      backgroundColor: _surfaceTint,
      appBar: AppBar(
        backgroundColor: _surfaceTint,
        title: const Text('Chi tiết sản phẩm'),
        actions: [
          IconButton(
            onPressed: _isLoadingDetail ? null : _loadDetail,
            icon: const Icon(Icons.refresh),
            tooltip: 'Tải lại',
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadDetail,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
          children: [
            if (_isLoadingDetail) ...[
              const LinearProgressIndicator(),
              const SizedBox(height: 8),
            ],
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE0E7E0)),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: ProductNetworkImage(
                  imageUrl: _product.hinhAnhUrl,
                  height: 220,
                  width: double.infinity,
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text(
              _product.tenSanPham,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: Theme.of(context).textTheme.titleLarge?.copyWith(
                    fontWeight: FontWeight.w700,
                  ),
            ),
            const SizedBox(height: 10),
            Wrap(
              spacing: 10,
              runSpacing: 6,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Text(
                  '${_formatVnd(_product.giaBan)} / ${_product.donViTinh}',
                  style: Theme.of(context).textTheme.titleMedium?.copyWith(
                        fontWeight: FontWeight.w800,
                        color: _greenPrimary,
                      ),
                ),
                Chip(
                  label: Text(stockStatusLabel(_product.tinhTrangTon)),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ),
            if (_product.tenDanhMuc != null &&
                _product.tenDanhMuc!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Danh mục: ${_product.tenDanhMuc}',
                style: const TextStyle(color: Colors.black54, fontSize: 13),
              ),
            ],
            if (_errorMessage != null) ...[
              const SizedBox(height: 12),
              Text(
                _errorMessage!,
                style: TextStyle(color: Theme.of(context).colorScheme.error),
              ),
            ],
            const SizedBox(height: 16),
            const Text(
              'Mô tả sản phẩm',
              style: TextStyle(fontWeight: FontWeight.w700),
            ),
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: const Color(0xFFE0E7E0)),
              ),
              child: Text(
                (_product.moTa?.trim().isNotEmpty ?? false)
                    ? _product.moTa!.trim()
                    : 'Chưa có mô tả chi tiết.',
                style: const TextStyle(height: 1.4),
              ),
            ),
            const SizedBox(height: 20),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Text(
                      'Số lượng:',
                      style: TextStyle(fontWeight: FontWeight.w600),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: _quantity > 1
                          ? () => setState(() => _quantity--)
                          : null,
                      icon: const Icon(Icons.remove_circle_outline, size: 20),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 4),
                      child: Text(
                        '$_quantity',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    IconButton(
                      visualDensity: VisualDensity.compact,
                      constraints: const BoxConstraints(
                        minWidth: 34,
                        minHeight: 34,
                      ),
                      padding: EdgeInsets.zero,
                      onPressed: () => setState(() => _quantity++),
                      icon: const Icon(Icons.add_circle_outline, size: 20),
                    ),
                  ],
                ),
                OutlinedButton.icon(
                  onPressed: _isSavingFrequent ? null : _addToFrequent,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _greenAccent,
                    backgroundColor: Colors.white,
                    side: const BorderSide(color: Color(0xFFB7D4BC)),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                  ),
                  icon: const Icon(Icons.repeat, size: 16),
                  label: const Text(
                    'Lưu mua thường xuyên',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      bottomNavigationBar: SafeArea(
        top: false,
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 12),
          decoration: const BoxDecoration(
            color: Colors.white,
            boxShadow: [
              BoxShadow(
                color: Color(0x16000000),
                blurRadius: 8,
                offset: Offset(0, -2),
              ),
            ],
          ),
          child: Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isOutOfStock
                      ? null
                      : () {
                          widget.cartController.addProduct(
                            _product,
                            quantity: _quantity,
                          );
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Đã thêm vào giỏ hàng.'),
                            ),
                          );
                        },
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _greenPrimary,
                    backgroundColor: const Color(0xFFE8F5E9),
                    side: const BorderSide(color: _greenAccent),
                    minimumSize: const Size.fromHeight(54),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.add_shopping_cart, size: 18),
                      const SizedBox(height: 2),
                      Text(
                        isOutOfStock ? 'Hết hàng' : 'Thêm vào giỏ hàng',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: FilledButton(
                  onPressed: isOutOfStock ? null : _buyNow,
                  style: FilledButton.styleFrom(
                    backgroundColor: _greenPrimary,
                    foregroundColor: Colors.white,
                    minimumSize: const Size.fromHeight(54),
                    padding: const EdgeInsets.symmetric(horizontal: 6),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.flash_on, size: 18),
                      const SizedBox(height: 2),
                      Text(
                        isOutOfStock ? 'Hết hàng' : 'Mua ngay',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}