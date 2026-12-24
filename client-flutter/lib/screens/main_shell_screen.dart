import 'package:flutter/material.dart';

import '../models/user.dart';
import '../services/auth_service.dart';
import '../services/cart_controller.dart';
import '../services/catalog_service.dart';
import '../services/frequent_notification_service.dart';
import 'cart_screen.dart';
import 'home_screen.dart';
import 'order_list_screen.dart';
import 'profile_screen.dart';

class MainShellScreen extends StatefulWidget {
  final UserModel user;
  final CatalogService catalogService;
  final AuthService? authService;
  final VoidCallback onLogout;

  const MainShellScreen({
    super.key,
    required this.user,
    required this.catalogService,
    required this.onLogout,
    this.authService,
  });

  @override
  State<MainShellScreen> createState() => _MainShellScreenState();
}

class _MainShellScreenState extends State<MainShellScreen> {
  final CartController _cartController = CartController();
  final NotificationService _notificationService = NotificationService();

  int _currentIndex = 0;
  int _unreadNotifications = 0;
  int _cartRefreshKey = 0;
  int _profileRefreshKey = 0;
  int _ordersRefreshKey = 0;
  String _orderFilter = 'all';

  void _navigateToCart() {
    setState(() {
      _currentIndex = 1;
      _cartRefreshKey++;
    });
  }

  void _navigateToProfile() {
    setState(() {
      _currentIndex = 3;
      _profileRefreshKey++;
    });
  }

  void _navigateToOrders(String filter) {
    setState(() {
      _currentIndex = 2;
      _orderFilter = filter;
      _ordersRefreshKey++;
    });
  }

  @override
  void initState() {
    super.initState();
    _refreshUnreadCount();
  }

  @override
  void dispose() {
    _cartController.dispose();
    super.dispose();
  }

  Future<void> _refreshUnreadCount() async {
    try {
      final data = await _notificationService.getUnreadCount();
      if (!mounted) return;
      int count = 0;
      if (data is Map<String, dynamic>) {
        final raw = data['count'] ?? data['chuaDoc'] ?? data['chua_doc'] ?? 0;
        count = raw is int ? raw : int.tryParse(raw.toString()) ?? 0;
      }
      setState(() => _unreadNotifications = count);
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final pages = [
      HomeScreen(
        user: widget.user,
        catalogService: widget.catalogService,
        onLogout: widget.onLogout,
        cartController: _cartController,
        onOpenCart: _navigateToCart,
        onOpenProfile: _navigateToProfile,
      ),
      Scaffold(
        appBar: AppBar(title: const Text('Giỏ hàng & Thanh toán')),
        body: CartScreen(
          cartController: _cartController,
          userId: widget.user.id.toString(),
          refreshKey: _cartRefreshKey,
          onOrderSuccess: () => _navigateToOrders('all'),
        ),
      ),
      Scaffold(
        appBar: AppBar(title: const Text('Đơn đã mua')),
        body: OrderListScreen(
          userId: widget.user.id,
          cartController: _cartController,
          catalogService: widget.catalogService,
          onGoToCart: _navigateToCart,
          initialFilter: _orderFilter,
          refreshKey: _ordersRefreshKey,
        ),
      ),
      ProfileScreen(
        initialUser: widget.user,
        cartController: _cartController,
        catalogService: widget.catalogService,
        authService: widget.authService,
        onLogout: widget.onLogout,
        onGoToCart: _navigateToCart,
        onGoToOrders: _navigateToOrders,
        onUnreadChanged: _refreshUnreadCount,
        refreshKey: _profileRefreshKey,
      ),
    ];

    return Scaffold(
      body: IndexedStack(index: _currentIndex, children: pages),
      bottomNavigationBar: AnimatedBuilder(
        animation: _cartController,
        builder: (context, _) {
          final cartQty = _cartController.totalQuantity;
          return NavigationBar(
            selectedIndex: _currentIndex,
            onDestinationSelected: (index) {
              setState(() {
                _currentIndex = index;
                if (index == 3) _profileRefreshKey++;
                if (index == 2) _ordersRefreshKey++;
                if (index == 1) _cartRefreshKey++;
              });
              if (index == 3) _refreshUnreadCount();
            },
            destinations: [
              const NavigationDestination(
                icon: Icon(Icons.storefront_outlined),
                selectedIcon: Icon(Icons.storefront),
                label: 'Trang chủ',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: cartQty > 0,
                  label: Text('$cartQty'),
                  child: const Icon(Icons.shopping_cart_outlined),
                ),
                label: 'Giỏ hàng',
              ),
              const NavigationDestination(
                icon: Icon(Icons.receipt_long_outlined),
                selectedIcon: Icon(Icons.receipt_long),
                label: 'Đơn hàng',
              ),
              NavigationDestination(
                icon: Badge(
                  isLabelVisible: _unreadNotifications > 0,
                  label: Text('$_unreadNotifications'),
                  child: const Icon(Icons.person_outline),
                ),
                label: 'Tài khoản',
              ),
            ],
          );
        },
      ),
    );
  }
}
