import 'package:flutter/material.dart';

import '../models/product.dart';
import '../screens/product_detail_screen.dart';
import '../services/api_client.dart';
import '../services/cart_controller.dart';
import '../services/catalog_service.dart';
import 'product_image.dart';

class ProductRecommendationGrid extends StatefulWidget {
  final CatalogService catalogService;
  final CartController cartController;
  final String userId;
  final int limit;

  const ProductRecommendationGrid({
    super.key,
    required this.catalogService,
    required this.cartController,
    required this.userId,
    this.limit = 4,
  });

  @override
  State<ProductRecommendationGrid> createState() =>
      _ProductRecommendationGridState();
}

class _ProductRecommendationGridState extends State<ProductRecommendationGrid> {
  static const _accent = Color(0xFF00897B);

  List<ProductModel> _products = const [];
  bool _isLoading = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });
    try {
      final products = await widget.catalogService.getProducts(
        limit: widget.limit,
        offset: 0,
      );
      if (!mounted) return;
      setState(() {
        _products = products;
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
        _errorMessage = 'Không tải được sản phẩm gợi ý: $e';
        _isLoading = false;
      });
    }
  }

  String _formatVnd(double value) {
    final rounded = value.round().toString();
    final buffer = StringBuffer();
    for (var index = 0; index < rounded.length; index++) {
      if (index > 0 && (rounded.length - index) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(rounded[index]);
    }
    return '$bufferđ';
  }

  void _openProduct(ProductModel product) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => ProductDetailScreen(
          initialProduct: product,
          cartController: widget.cartController,
          catalogService: widget.catalogService,
          userId: widget.userId,
        ),
      ),
    );
  }

  void _addToCart(ProductModel product) {
    if ((product.tinhTrangTon ?? '').toUpperCase() == 'HET_HANG') {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Sản phẩm hiện đã hết hàng.')),
      );
      return;
    }
    widget.cartController.addProduct(product);
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Đã thêm ${product.tenSanPham} vào giỏ hàng.')),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Padding(
          padding: EdgeInsets.fromLTRB(4, 18, 4, 10),
          child: Text(
            'Có thể bạn cũng thích',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold),
          ),
        ),
        if (_isLoading)
          const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          )
        else if (_errorMessage != null)
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              children: [
                Text(_errorMessage!, textAlign: TextAlign.center),
                TextButton.icon(
                  onPressed: _loadProducts,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Thử lại'),
                ),
              ],
            ),
          )
        else if (_products.isEmpty)
          const Padding(
            padding: EdgeInsets.all(12),
            child: Text('Hiện chưa có sản phẩm phù hợp để gợi ý.'),
          )
        else
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            padding: EdgeInsets.zero,
            itemCount: _products.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 0.6,
            ),
            itemBuilder: (context, index) {
              final product = _products[index];
              return Card(
                clipBehavior: Clip.antiAlias,
                child: InkWell(
                  onTap: () => _openProduct(product),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      ProductNetworkImage(
                        imageUrl: product.hinhAnhUrl,
                        height: 112,
                        width: double.infinity,
                      ),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                product.tenSanPham,
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _formatVnd(product.giaBan),
                                maxLines: 1,
                                style: const TextStyle(
                                  color: _accent,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(
                                width: double.infinity,
                                height: 34,
                                child: TextButton(
                                  onPressed: () => _addToCart(product),
                                  child: const Text('Thêm vào giỏ'),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
      ],
    );
  }
}
