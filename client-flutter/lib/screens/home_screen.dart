import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/product.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/cart_controller.dart';
import '../services/catalog_service.dart';
import '../widgets/product_image.dart';
import 'product_detail_screen.dart';

class HomeScreen extends StatefulWidget {
  final UserModel user;
  final CatalogService catalogService;
  final VoidCallback onLogout;
  final CartController? cartController;
  final VoidCallback? onOpenCart;
  final VoidCallback? onOpenProfile;

  const HomeScreen({
    super.key,
    required this.user,
    required this.catalogService,
    required this.onLogout,
    this.cartController,
    this.onOpenCart,
    this.onOpenProfile,
  });

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const int _pageSize = 15;

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();

  late final CartController _cartController;
  late final bool _ownsCartController;

  List<CategoryModel> _categories = const [];
  int? _selectedCategoryId;
  String _searchQuery = '';

  List<ProductModel> _products = const [];
  bool _isLoadingCategories = true;
  bool _isLoadingProducts = true;
  bool _isLoadingMore = false;
  bool _hasMore = true;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _ownsCartController = widget.cartController == null;
    _cartController = widget.cartController ?? CartController();
    _scrollController.addListener(_onScroll);
    _loadInitialData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    if (_ownsCartController) {
      _cartController.dispose();
    }
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients || _isLoadingMore || !_hasMore) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      _loadProducts(loadMore: true);
    }
  }

  Future<void> _loadInitialData() async {
    setState(() {
      _isLoadingCategories = true;
      _errorMessage = null;
    });

    try {
      final categories = await widget.catalogService.getCategories();
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _isLoadingCategories = false;
      });
    } on ApiException {
      if (!mounted) return;
      setState(() => _isLoadingCategories = false);
    } catch (_) {
      if (!mounted) return;
      setState(() => _isLoadingCategories = false);
    }

    await _loadProducts(loadMore: false);
  }

  String? _resolveCategoryFilter() {
    final selectedId = _selectedCategoryId;
    if (selectedId == null) return null;
    for (final cat in _categories) {
      if (cat.id == selectedId) {
        final code = cat.maDanhMuc?.trim() ?? '';
        return code.isNotEmpty ? code : cat.id.toString();
      }
    }
    return selectedId.toString();
  }

  Future<void> _loadProducts({required bool loadMore}) async {
    if (loadMore) {
      setState(() => _isLoadingMore = true);
    } else {
      setState(() {
        _isLoadingProducts = true;
        _errorMessage = null;
        _hasMore = true;
      });
    }

    try {
      final offset = loadMore ? _products.length : 0;
      final items = await widget.catalogService.getProducts(
        danhMuc: _resolveCategoryFilter(),
        tuKhoa: _searchQuery,
        limit: _pageSize,
        offset: offset,
      );

      if (!mounted) return;
      setState(() {
        if (loadMore) {
          _products = [..._products, ...items];
        } else {
          _products = items;
        }
        _hasMore = items.length >= _pageSize;
        _isLoadingProducts = false;
        _isLoadingMore = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoadingProducts = false;
        _isLoadingMore = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không tải được danh sách sản phẩm.';
        _isLoadingProducts = false;
        _isLoadingMore = false;
      });
    }
  }

  void _onSelectCategory(int? categoryId) {
    if (_selectedCategoryId == categoryId) return;
    setState(() => _selectedCategoryId = categoryId);
    _loadProducts(loadMore: false);
  }

  void _onSearchSubmitted(String value) {
    setState(() => _searchQuery = value.trim());
    _loadProducts(loadMore: false);
  }

  void _openProductDetail(ProductModel product) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ProductDetailScreen(
          initialProduct: product,
          cartController: _cartController,
          catalogService: widget.catalogService,
          userId: widget.user.id.toString(),
        ),
      ),
    );
  }

  String _formatPrice(double price) {
    final rounded = price.round().toString();
    final buffer = StringBuffer();
    for (int i = 0; i < rounded.length; i++) {
      if (i > 0 && (rounded.length - i) % 3 == 0) {
        buffer.write('.');
      }
      buffer.write(rounded[i]);
    }
    return '${buffer.toString()}đ';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Semantics(
          label: 'Mở hồ sơ cá nhân',
          button: true,
          child: InkWell(
            onTap: widget.onOpenProfile,
            customBorder: const CircleBorder(),
            child: Tooltip(
              message: 'Hồ sơ cá nhân',
              child: CircleAvatar(
                radius: 22,
                backgroundColor: Theme.of(context).colorScheme.primaryContainer,
                child: ClipOval(
                  child: (widget.user.anhDaiDien?.trim().isNotEmpty ?? false)
                      ? Image.network(
                          widget.user.anhDaiDien!,
                          width: 44,
                          height: 44,
                          fit: BoxFit.cover,
                          errorBuilder: (_, _, _) =>
                              const Icon(Icons.person_outline),
                        )
                      : const Icon(Icons.person_outline),
                ),
              ),
            ),
          ),
        ),
        actions: [
          if (widget.onOpenCart != null)
            AnimatedBuilder(
              animation: _cartController,
              builder: (context, _) {
                final count = _cartController.totalQuantity;
                return IconButton(
                  onPressed: widget.onOpenCart,
                  tooltip: 'Giỏ hàng',
                  icon: Badge(
                    isLabelVisible: count > 0,
                    label: Text('$count'),
                    child: const Icon(Icons.shopping_cart_outlined),
                  ),
                );
              },
            ),
          IconButton(
            onPressed: widget.onLogout,
            icon: const Icon(Icons.logout),
            tooltip: 'Đăng xuất',
          ),
        ],
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: _onSearchSubmitted,
              decoration: InputDecoration(
                hintText: 'Tìm kiếm sản phẩm...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: _searchController.text.isEmpty
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchController.clear();
                          _onSearchSubmitted('');
                        },
                      ),
                border: const OutlineInputBorder(),
                isDense: true,
              ),
              onChanged: (_) => setState(() {}),
            ),
          ),
          SizedBox(
            height: 46,
            child: _isLoadingCategories
                ? const Center(child: LinearProgressIndicator())
                : ListView.builder(
                    scrollDirection: Axis.horizontal,
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    itemCount: _categories.length + 1,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return Padding(
                          padding: const EdgeInsets.only(right: 8),
                          child: ChoiceChip(
                            label: const Text('Tất cả'),
                            selected: _selectedCategoryId == null,
                            onSelected: (_) => _onSelectCategory(null),
                          ),
                        );
                      }
                      final cat = _categories[index - 1];
                      return Padding(
                        padding: const EdgeInsets.only(right: 8),
                        child: ChoiceChip(
                          label: Text(cat.tenDanhMuc),
                          selected: _selectedCategoryId == cat.id,
                          onSelected: (_) => _onSelectCategory(cat.id),
                        ),
                      );
                    },
                  ),
          ),
          const Divider(height: 1),
          Expanded(child: _buildProductBody()),
        ],
      ),
    );
  }

  Widget _buildProductBody() {
    if (_isLoadingProducts) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null && _products.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(
                onPressed: () => _loadProducts(loadMore: false),
                child: const Text('Thử lại'),
              ),
            ],
          ),
        ),
      );
    }

    if (_products.isEmpty) {
      return RefreshIndicator(
        onRefresh: () => _loadProducts(loadMore: false),
        child: ListView(
          children: const [
            SizedBox(height: 120),
            Center(child: Text('Không có sản phẩm phù hợp.')),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: () => _loadProducts(loadMore: false),
      child: ListView.separated(
        controller: _scrollController,
        padding: const EdgeInsets.all(12),
        itemCount: _products.length + (_isLoadingMore ? 1 : 0),
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (context, index) {
          if (index >= _products.length) {
            return const Padding(
              padding: EdgeInsets.symmetric(vertical: 12),
              child: Center(child: CircularProgressIndicator()),
            );
          }

          final product = _products[index];
          final subtitleParts = <String>[
            if (product.tenDanhMuc != null && product.tenDanhMuc!.isNotEmpty)
              product.tenDanhMuc!,
            product.donViTinh,
            stockStatusLabel(product.tinhTrangTon),
          ];

          return Card(
            child: ListTile(
              onTap: () => _openProductDetail(product),
              leading: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: ProductNetworkImage(
                  imageUrl: product.hinhAnhUrl,
                  height: 52,
                  width: 52,
                ),
              ),
              title: Text(
                product.tenSanPham,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
              ),
              subtitle: Text(subtitleParts.join(' · ')),
              trailing: Text(
                _formatPrice(product.giaBan),
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: Theme.of(context).colorScheme.primary,
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
