import 'dart:async';

import 'package:flutter/material.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';

class BiometricLockGate extends StatefulWidget {
  final Widget child;
  final VoidCallback onLogout;

  const BiometricLockGate({
    super.key,
    required this.child,
    required this.onLogout,
  });

  @override
  State<BiometricLockGate> createState() => _BiometricLockGateState();
}

class _BiometricLockGateState extends State<BiometricLockGate>
    with WidgetsBindingObserver {
  static const _lockKey = 'biometric_lock_enabled';
  static const _accent = Color(0xFF00897B);

  final LocalAuthentication _localAuthentication = LocalAuthentication();
  bool _isLocked = true;
  bool _isAuthenticating = false;
  bool _wasBackgrounded = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_checkLockAndAuthenticate());
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      _wasBackgrounded = true;
    } else if (state == AppLifecycleState.resumed && _wasBackgrounded) {
      _wasBackgrounded = false;
      unawaited(_checkLockAndAuthenticate());
    }
  }

  Future<void> _checkLockAndAuthenticate() async {
    if (!mounted || _isAuthenticating) return;
    setState(() {
      _isAuthenticating = true;
      _isLocked = true;
      _errorMessage = null;
    });

    try {
      final preferences = await SharedPreferences.getInstance();
      final enabled = preferences.getBool(_lockKey) ?? false;
      if (!enabled) {
        if (mounted) setState(() => _isLocked = false);
        return;
      }

      final canCheckBiometrics =
          await _localAuthentication.canCheckBiometrics;
      final availableBiometrics =
          await _localAuthentication.getAvailableBiometrics();
      if (!canCheckBiometrics || availableBiometrics.isEmpty) {
        throw StateError(
          'Thiết bị chưa thiết lập sinh trắc học. Hãy đăng xuất để tiếp tục.',
        );
      }

      final authenticated = await _localAuthentication.authenticate(
        localizedReason: 'Xác thực để mở Bách Hóa 404',
        biometricOnly: true,
        persistAcrossBackgrounding: true,
      );
      if (!mounted) return;
      setState(() {
        _isLocked = !authenticated;
        _errorMessage = authenticated
            ? null
            : 'Xác thực bị hủy hoặc không thành công. Hãy thử lại.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _isLocked = true;
        _errorMessage = 'Không thể xác thực sinh trắc học: $error';
      });
    } finally {
      if (mounted) setState(() => _isAuthenticating = false);
    }
  }

  Widget _buildLockScreen() {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: Padding(
              padding: const EdgeInsets.all(28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircleAvatar(
                    radius: 42,
                    backgroundColor: _accent,
                    child: Icon(
                      Icons.storefront,
                      size: 44,
                      color: Colors.white,
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    'Bách Hóa 404',
                    style: TextStyle(
                      color: _accent,
                      fontSize: 24,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    _errorMessage ??
                        'Xác thực sinh trắc học để tiếp tục sử dụng ứng dụng.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _errorMessage == null
                          ? Colors.black54
                          : Colors.red.shade700,
                    ),
                  ),
                  if (_isAuthenticating) ...[
                    const SizedBox(height: 20),
                    const CircularProgressIndicator(color: _accent),
                  ],
                  const SizedBox(height: 24),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton.icon(
                      style: FilledButton.styleFrom(
                        backgroundColor: _accent,
                      ),
                      onPressed: _isAuthenticating
                          ? null
                          : _checkLockAndAuthenticate,
                      icon: const Icon(Icons.fingerprint),
                      label: const Text('Thử xác thực lại'),
                    ),
                  ),
                  const SizedBox(height: 8),
                  TextButton.icon(
                    onPressed: _isAuthenticating ? null : widget.onLogout,
                    icon: const Icon(Icons.logout),
                    label: const Text('Đăng xuất'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_isLocked,
      child: Stack(
        fit: StackFit.expand,
        children: [
          IgnorePointer(
            ignoring: _isLocked,
            child: ExcludeSemantics(
              excluding: _isLocked,
              child: widget.child,
            ),
          ),
          if (_isLocked) Positioned.fill(child: _buildLockScreen()),
        ],
      ),
    );
  }
}
