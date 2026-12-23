import 'package:flutter/material.dart';

import 'models/user.dart';
import 'screens/biometric_lock_gate.dart';
import 'screens/login_screen.dart';
import 'screens/main_shell_screen.dart';
import 'services/api_client.dart';
import 'services/auth_service.dart';
import 'services/catalog_service.dart';

void main() {
  runApp(const Tv3ClientApp());
}

class Tv3ClientApp extends StatelessWidget {
  const Tv3ClientApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Bách Hóa 404 - TV3',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF167A45),
          brightness: Brightness.light,
        ),
        scaffoldBackgroundColor: const Color(0xFFF6F8F5),
        appBarTheme: const AppBarTheme(
          backgroundColor: Colors.white,
          foregroundColor: Color(0xFF173B2A),
          surfaceTintColor: Colors.transparent,
          elevation: 0,
        ),
        useMaterial3: true,
      ),
      home: const SessionGateScreen(),
    );
  }
}

class SessionGateScreen extends StatefulWidget {
  const SessionGateScreen({super.key});

  @override
  State<SessionGateScreen> createState() => _SessionGateScreenState();
}

class _SessionGateScreenState extends State<SessionGateScreen> {
  final ApiClient _apiClient = ApiClient();
  late final AuthService _authService = AuthService(apiClient: _apiClient);
  late final CatalogService _catalogService = CatalogService(
    apiClient: _apiClient,
  );

  bool _isChecking = true;
  UserModel? _currentUser;
  String? _restoreError;

  @override
  void initState() {
    super.initState();
    _checkSession();
  }

  Future<void> _checkSession() async {
    setState(() {
      _isChecking = true;
      _restoreError = null;
    });
    try {
      final user = await _authService.tryRestoreSession();
      if (!mounted) return;
      setState(() {
        _currentUser = user;
        _isChecking = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _restoreError = e.message;
        _isChecking = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _restoreError = 'Không kiểm tra được phiên đăng nhập.';
        _isChecking = false;
      });
    }
  }

  Future<void> _logout() async {
    await _authService.logout();
    if (!mounted) return;
    setState(() => _currentUser = null);
  }

  @override
  Widget build(BuildContext context) {
    if (_isChecking) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    if (_restoreError != null) {
      return Scaffold(
        appBar: AppBar(title: const Text('Bách Hóa 404 - TV3')),
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(_restoreError!, textAlign: TextAlign.center),
                const SizedBox(height: 12),
                FilledButton(
                  onPressed: _checkSession,
                  child: const Text('Thử lại'),
                ),
              ],
            ),
          ),
        ),
      );
    }

    final user = _currentUser;
    if (user == null) {
      return LoginScreen(
        authService: _authService,
        onLoginSuccess: (loggedInUser) {
          setState(() => _currentUser = loggedInUser);
        },
      );
    }

    return BiometricLockGate(
      onLogout: _logout,
      child: MainShellScreen(
        user: user,
        catalogService: _catalogService,
        authService: _authService,
        onLogout: _logout,
      ),
    );
  }
}
