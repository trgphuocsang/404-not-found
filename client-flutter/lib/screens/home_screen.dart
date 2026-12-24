import 'package:flutter/material.dart';

import '../models/category.dart';
import '../models/product.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../services/cart_controller.dart';
import '../services/catalog_service.dart';
import '../widgets/product_image.dart';
import 'product_detail_screen.dart';

class _PromoBannerData {
  final String badge;
  final String title;
  final String subtitle;
  final String ctaLabel;
  final double discountPercent;
  final List<String> keywords;
  final List<String> categoryHints;
  final IconData fallbackIcon;
  final Color gradientStart;
  final Color gradientEnd;
  final Color badgeBg;
  final Color badgeIconColor;

  const _PromoBannerData({
    required this.badge,
    required this.title,
    required this.subtitle,
    required this.ctaLabel,
    required this.discountPercent,
    required this.keywords,
    required this.categoryHints,
    required this.fallbackIcon,
    required this.gradientStart,
    required this.gradientEnd,
    required this.badgeBg,
    required this.badgeIconColor,
  });
}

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
  static const Color _promoMidGreen = Color(0xFF2E7D32);

  static const List<_PromoBannerData> _promoBanners = [
    _PromoBannerData(
      badge: 'TƯƠI NGON MỖI NGÀY',
      title: 'ƯU ĐÃI SỮA & CHẾ PHẨM SỮA',
      subtitle: 'Sữa tươi Vinamilk & TH true MILK',
      ctaLabel: 'Xem sữa',
      discountPercent: 0.15,
      keywords: ['lốc', 'sữa', 'vinamilk', 'th true', 'milo', 'sữa chua'],
      categoryHints: ['sữa', 'chế phẩm từ sữa'],
      fallbackIcon: Icons.local_drink_rounded,
      gradientStart: Color(0xFF1B5E20),
      gradientEnd: Color(0xFF43A047),
      badgeBg: Color(0xFFE8F5E9),
      badgeIconColor: Color(0xFF1B5E20),
    ),
    _PromoBannerData(
      badge: 'GIẢI KHÁT MÁT LẠNH',
      title: 'ƯU ĐÃI ĐỒ UỐNG',
      subtitle: 'LaVie, Aquafina, nước ngọt',
      ctaLabel: 'Xem đồ uống',
      discountPercent: 0.25,
      keywords: ['lavie', 'aquafina', 'coca', 'pepsi', 'trà', 'nước', 'lon', 'chai'],
      categoryHints: ['đồ uống', 'giải khát', 'nước'],
      fallbackIcon: Icons.local_bar_rounded,
      gradientStart: Color(0xFF00695C),
      gradientEnd: Color(0xFF26A69A),
      badgeBg: Color(0xFFE0F2F1),
      badgeIconColor: Color(0xFF00695C),
    ),
    _PromoBannerData(
      badge: 'GIỜ VỀ ĂN VẶT',
      title: 'BÁNH KẸO & ĐỒ ĂN VẶT',
      subtitle: 'Oreo, Cosy, Solite, snack',
      ctaLabel: 'Xem ăn vặt',
      discountPercent: 0.20,
      keywords: ['gói', 'oreo', 'cosy', 'solite', 'chocopie', 'bánh', 'kẹo', 'snack'],
      categoryHints: ['bánh', 'kẹo', 'ăn vặt'],
      fallbackIcon: Icons.shopping_bag_rounded,
      gradientStart: Color(0xFFD84315),
      gradientEnd: Color(0xFFFF7043),
      badgeBg: Color(0xFFFFF3E0),
      badgeIconColor: Color(0xFFD84315),
    ),
    _PromoBannerData(
      badge: 'TIẾT KIỆM BẾP NHÀ',
      title: 'GIA VỊ & DẦU ĂN',
      subtitle: 'Neptune Light, Simply, nước mắm',
      ctaLabel: 'Xem gia vị',
      discountPercent: 0.20,
      keywords: ['bình', 'dầu', 'neptune', 'simply', 'tường an', 'nước mắm', 'gia vị'],
      categoryHints: ['gia vị', 'dầu ăn'],
      fallbackIcon: Icons.soup_kitchen_rounded,
      gradientStart: Color(0xFF827717),
      gradientEnd: Color(0xFFAFB42B),
      badgeBg: Color(0xFFFFFDE7),
      badgeIconColor: Color(0xFF827717),
    ),
  ];

  final _searchController = TextEditingController();
  final _scrollController = ScrollController();
  final _promoPageController = PageController(viewportFraction: 0.90);

  late final CartController _cartController;
  late final bool _ownsCartController;

  List<CategoryModel> _categories = const [];
  int? _selectedCategoryId;
  String _searchQuery = '';
  int _activePromoIndex = 0;

  List<ProductModel> _products = const [];
  final Map<int, ProductModel> _promoFeaturedProducts = {};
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
    _promoPageController.dispose();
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
    await _preloadPromoProducts();
  }

  Future<void> _preloadPromoProducts() async {
    final usedIds = <int>{};
    for (int i = 0; i < 2 && i < _promoBanners.length; i++) {
      final current = _findFeaturedProductForPromo(
        _promoBanners[i],
        excludedIds: usedIds,
      );
      if (current != null) usedIds.add(current.id);
    }

    // Chỉ nạp ngầm mặc định cho 2 banner cuối (Bánh kẹo & Gia vị/Dầu ăn).
    for (int i = 2; i < _promoBanners.length; i++) {
      final promo = _promoBanners[i];
      final existing = _findFeaturedProductForPromo(promo, excludedIds: usedIds);
      if (existing != null) {
        _promoFeaturedProducts[i] = existing;
        usedIds.add(existing.id);
        continue;
      }

      String? catFilter;
      for (final hint in promo.categoryHints) {
        for (final cat in _categories) {
          if (cat.tenDanhMuc.toLowerCase().contains(hint)) {
            final code = cat.maDanhMuc?.trim() ?? '';
            catFilter = code.isNotEmpty ? code : cat.id.toString();
            break;
          }
        }
        if (catFilter != null) break;
      }

      if (catFilter == null) continue;

      try {
        final items = await widget.catalogService.getProducts(
          danhMuc: catFilter,
          limit: 10,
          offset: 0,
        );
        if (items.isEmpty) continue;

        ProductModel? picked;
        for (final kw in promo.keywords) {
          for (final p in items) {
            if (!usedIds.contains(p.id) &&
                p.tenSanPham.toLowerCase().contains(kw)) {
              picked = p;
              break;
            }
          }
          if (picked != null) break;
        }

        picked ??= items.firstWhere(
          (p) => !usedIds.contains(p.id),
          orElse: () => items.first,
        );

        _promoFeaturedProducts[i] = picked;
        usedIds.add(picked.id);
      } catch (_) {
        // Bỏ qua nếu lỗi mạng tạm thời; sẽ dùng fallbackIcon.
      }
    }

    if (mounted) {
      setState(() {});
    }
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

  bool _matchesPromoCategory(ProductModel p, _PromoBannerData promo) {
    final catName = (p.tenDanhMuc ?? '').toLowerCase();
    for (final hint in promo.categoryHints) {
      if (catName.contains(hint)) return true;
    }
    return false;
  }

  ProductModel? _findFeaturedProductForPromo(
    _PromoBannerData promo, {
    Set<int> excludedIds = const {},
  }) {
    if (_products.isEmpty) return null;

    // 1. Ưu tiên từ khóa đặc trưng (ví dụ "bình", "dầu") & chưa trùng với banner trước.
    for (final kw in promo.keywords) {
      for (final p in _products) {
        if (!excludedIds.contains(p.id) &&
            p.tenSanPham.toLowerCase().contains(kw)) {
          return p;
        }
      }
    }

    // 2. Sau đó khớp danh mục & chưa trùng.
    for (final p in _products) {
      if (!excludedIds.contains(p.id) && _matchesPromoCategory(p, promo)) {
        return p;
      }
    }

    // 3. Nếu đã dùng hết ở banner trước, vẫn cho phép khớp đúng ngành.
    for (final kw in promo.keywords) {
      for (final p in _products) {
        if (p.tenSanPham.toLowerCase().contains(kw)) return p;
      }
    }
    for (final p in _products) {
      if (_matchesPromoCategory(p, promo)) return p;
    }

    // 4. Không khớp ngành hàng -> trả về null (không lấy nhầm sản phẩm khác ngành).
    return null;
  }

  ProductModel? _resolveBannerProduct(
    int index, {
    Set<int> excludedIds = const {},
  }) {
    final promo = _promoBanners[index];
    final fromCatalog = _findFeaturedProductForPromo(
      promo,
      excludedIds: excludedIds,
    );
    if (index >= 2) {
      return _promoFeaturedProducts[index] ?? fromCatalog;
    }
    return fromCatalog;
  }

  Set<int> _collectExcludedIdsUpTo(int targetIndex) {
    final excluded = <int>{};
    for (int i = 0; i < targetIndex && i < _promoBanners.length; i++) {
      final prev = _resolveBannerProduct(i, excludedIds: excluded);
      if (prev != null) excluded.add(prev.id);
    }
    return excluded;
  }

  void _onPromoTap(_PromoBannerData promo, int index) {
    final excluded = _collectExcludedIdsUpTo(index);
    final featured = _resolveBannerProduct(index, excludedIds: excluded);
    if (featured != null) {
      _openProductDetail(featured);
      return;
    }

    for (final hint in promo.categoryHints) {
      for (final cat in _categories) {
        if (cat.tenDanhMuc.toLowerCase().contains(hint)) {
          _onSelectCategory(cat.id);
          return;
        }
      }
    }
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

  String _formatUnit(String rawUnit) {
    final key = rawUnit.trim().toLowerCase();
    const unitMap = <String, String>{
      'loc': 'lốc',
      'hop': 'hộp',
      'goi': 'gói',
      'chai': 'chai',
      'lon': 'lon',
      'binh': 'bình',
      'hu': 'hũ',
      'tui': 'túi',
      'vi': 'vỉ',
      'cai': 'cái',
    };
    return unitMap[key] ?? rawUnit.trim();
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
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 8),
            child: TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: _onSearchSubmitted,
              decoration: InputDecoration(
                hintText: 'Tìm kiếm sản phẩm, đồ ăn, thức...',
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
          _buildPromoCarousel(),
          const SizedBox(height: 8),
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

  Widget _buildPromoCarousel() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        SizedBox(
          height: 156,
          child: PageView.builder(
            controller: _promoPageController,
            itemCount: _promoBanners.length,
            onPageChanged: (index) => setState(() => _activePromoIndex = index),
            itemBuilder: (context, index) {
              final promo = _promoBanners[index];
              final excluded = _collectExcludedIdsUpTo(index);
              final featuredProduct = _resolveBannerProduct(
                index,
                excludedIds: excluded,
              );
              final discountPercentText =
                  '-${(promo.discountPercent * 100).round()}%';

              return Padding(
                padding: const EdgeInsets.only(right: 10),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(16),
                  child: Material(
                    color: Colors.transparent,
                    child: Ink(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [promo.gradientStart, promo.gradientEnd],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                      ),
                      child: InkWell(
                        onTap: () => _onPromoTap(promo, index),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 14,
                            vertical: 11,
                          ),
                          child: Row(
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 8,
                                        vertical: 2,
                                      ),
                                      decoration: BoxDecoration(
                                        color: const Color(0x2EFFFFFF),
                                        borderRadius: BorderRadius.circular(20),
                                      ),
                                      child: Text(
                                        '${promo.badge} • $discountPercentText',
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: Colors.white,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.w800,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text(
                                      promo.title,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Colors.white,
                                        fontSize: 15,
                                        fontWeight: FontWeight.w900,
                                        letterSpacing: -0.2,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      promo.subtitle,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        color: Color(0xD9FFFFFF),
                                        fontSize: 11,
                                      ),
                                    ),
                                    const SizedBox(height: 7),
                                    Container(
                                      height: 27,
                                      padding: const EdgeInsets.symmetric(
                                        horizontal: 11,
                                      ),
                                      decoration: BoxDecoration(
                                        color: Colors.white,
                                        borderRadius: BorderRadius.circular(14),
                                      ),
                                      child: Row(
                                        mainAxisSize: MainAxisSize.min,
                                        children: [
                                          Text(
                                            promo.ctaLabel,
                                            maxLines: 1,
                                            overflow: TextOverflow.ellipsis,
                                            style: TextStyle(
                                              color: promo.gradientStart,
                                              fontSize: 10.5,
                                              fontWeight: FontWeight.w800,
                                            ),
                                          ),
                                          const SizedBox(width: 3),
                                          Icon(
                                            Icons.chevron_right_rounded,
                                            size: 14,
                                            color: promo.gradientStart,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Container(
                                width: 84,
                                height: 84,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(16),
                                  boxShadow: const [
                                    BoxShadow(
                                      color: Color(0x1F000000),
                                      blurRadius: 6,
                                      offset: Offset(0, 3),
                                    ),
                                  ],
                                ),
                                child: Stack(
                                  alignment: Alignment.center,
                                  children: [
                                    if (featuredProduct != null)
                                      Padding(
                                        padding: const EdgeInsets.all(6),
                                        child: ProductNetworkImage(
                                          imageUrl: featuredProduct.hinhAnhUrl,
                                          width: 72,
                                          height: 72,
                                        ),
                                      )
                                    else
                                      Container(
                                        width: 84,
                                        height: 84,
                                        decoration: BoxDecoration(
                                          color: promo.badgeBg,
                                          borderRadius:
                                              BorderRadius.circular(16),
                                        ),
                                        child: Icon(
                                          promo.fallbackIcon,
                                          size: 38,
                                          color: promo.badgeIconColor,
                                        ),
                                      ),
                                    Positioned(
                                      bottom: 4,
                                      right: 4,
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 5,
                                          vertical: 2,
                                        ),
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFD32F2F),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          discountPercentText,
                                          style: const TextStyle(
                                            color: Colors.white,
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        const SizedBox(height: 6),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: List.generate(_promoBanners.length, (i) {
            final selected = i == _activePromoIndex;
            return AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: selected ? 16 : 6,
              height: 6,
              decoration: BoxDecoration(
                color: selected ? _promoMidGreen : Colors.black26,
                borderRadius: BorderRadius.circular(3),
              ),
            );
          }),
        ),
      ],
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
          final formattedUnit = _formatUnit(product.donViTinh);
          final subtitleParts = <String>[
            if (product.tenDanhMuc != null && product.tenDanhMuc!.isNotEmpty)
              product.tenDanhMuc!,
            if (formattedUnit.isNotEmpty) formattedUnit,
            stockStatusLabel(product.tinhTrangTon),
          ];

          return Card(
            child: InkWell(
              borderRadius: BorderRadius.circular(12),
              onTap: () => _openProductDetail(product),
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(8),
                      child: ProductNetworkImage(
                        imageUrl: product.hinhAnhUrl,
                        height: 60,
                        width: 60,
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            product.tenSanPham,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            subtitleParts.join(' · '),
                            style: TextStyle(
                              fontSize: 12.5,
                              color: Theme.of(context)
                                  .colorScheme
                                  .onSurfaceVariant,
                            ),
                          ),
                          const SizedBox(height: 6),
                          Text(
                            _formatPrice(product.giaBan),
                            style: TextStyle(
                              fontSize: 14.5,
                              fontWeight: FontWeight.bold,
                              color: Theme.of(context).colorScheme.primary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}