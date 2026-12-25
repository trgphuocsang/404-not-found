import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/auth_service.dart';
import '../utils/role_guard.dart';

class LoginScreen extends StatefulWidget {
  final AuthService authService;
  final VoidCallback onLoginSuccess;
  final VoidCallback? onOpenRegister;

  const LoginScreen({
    super.key,
    required this.authService,
    required this.onLoginSuccess,
    this.onOpenRegister,
  });

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  static const Color _brandGreen = Color(0xFF2E7D32);
  static const Color _brandDarkGreen = Color(0xFF1B5E20);
  static const Color _promoBgStart = Color(0xFFF5EFE0);
  static const Color _promoBgEnd = Color(0xFFE7DEC4);
  static const Color _promoBorder = Color(0xFFD6C8A4);
  static const Color _accentOrange = Color(0xFFD84315);

  final _formKey = GlobalKey<FormState>();
  final _phoneController = TextEditingController();
  final _passwordController = TextEditingController();

  bool _isSubmitting = false;
  bool _obscurePassword = true;
  String? _errorMessage;

  @override
  void dispose() {
    _phoneController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final form = _formKey.currentState;
    if (form == null || !form.validate()) return;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      await widget.authService.login(
        soDienThoai: _phoneController.text.trim(),
        matKhau: _passwordController.text,
      );
      if (!mounted) return;
      widget.onLoginSuccess();
    } on StaffAccountNotAllowedException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(content: Text(e.message)));
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = e.message);
    } catch (_) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Đăng nhập thất bại. Vui lòng thử lại.');
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFFAF9F5),
      appBar: AppBar(
        backgroundColor: const Color(0xFFFAF9F5),
        elevation: 0,
        scrolledUnderElevation: 0,
        title: const Text(
          'Đăng nhập khách hàng',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 20),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeroBrandCard(),
                const SizedBox(height: 12),
                _buildPromoCard(),
                const SizedBox(height: 16),
                const Text(
                  'Số điện thoại',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600),
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _phoneController,
                  keyboardType: TextInputType.phone,
                  textInputAction: TextInputAction.next,
                  decoration: InputDecoration(
                    hintText: 'Nhập số điện thoại',
                    prefixIcon: const Icon(Icons.phone_outlined),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD6DDD6)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD6DDD6)),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.trim().isEmpty) {
                      return 'Vui lòng nhập số điện thoại.';
                    }
                    return null;
                  },
                ),
                const SizedBox(height: 12),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: const [
                    Expanded(
                      child: Text(
                        'Mật khẩu',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    Text(
                      'Quên mật khẩu?',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.5,
                        color: _brandGreen,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 6),
                TextFormField(
                  controller: _passwordController,
                  obscureText: _obscurePassword,
                  textInputAction: TextInputAction.done,
                  onFieldSubmitted: (_) => _isSubmitting ? null : _submit(),
                  decoration: InputDecoration(
                    hintText: 'Nhập mật khẩu',
                    prefixIcon: const Icon(Icons.lock_outline),
                    suffixIcon: IconButton(
                      onPressed: () =>
                          setState(() => _obscurePassword = !_obscurePassword),
                      icon: Icon(
                        _obscurePassword
                            ? Icons.visibility_off_outlined
                            : Icons.visibility_outlined,
                      ),
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 14,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD6DDD6)),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(color: Color(0xFFD6DDD6)),
                    ),
                  ),
                  validator: (value) {
                    if (value == null || value.isEmpty) {
                      return 'Vui lòng nhập mật khẩu.';
                    }
                    return null;
                  },
                ),
                if (_errorMessage != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _errorMessage!,
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.error,
                      fontSize: 13,
                    ),
                  ),
                ],
                const SizedBox(height: 18),
                SizedBox(
                  height: 50,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                        colors: [_brandGreen, _brandDarkGreen],
                        begin: Alignment.centerLeft,
                        end: Alignment.centerRight,
                      ),
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: const [
                        BoxShadow(
                          color: Color(0x241B5E20),
                          blurRadius: 8,
                          offset: Offset(0, 4),
                        ),
                      ],
                    ),
                    child: ElevatedButton(
                      onPressed: _isSubmitting ? null : _submit,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.transparent,
                        shadowColor: Colors.transparent,
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: _isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              mainAxisSize: MainAxisSize.min,
                              children: const [
                                Text(
                                  'ĐĂNG NHẬP',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w800,
                                    letterSpacing: 0.6,
                                  ),
                                ),
                                SizedBox(width: 8),
                                Icon(Icons.chevron_right_rounded, size: 20),
                              ],
                            ),
                    ),
                  ),
                ),
                if (widget.onOpenRegister != null) ...[
                  const SizedBox(height: 14),
                  Wrap(
                    alignment: WrapAlignment.center,
                    crossAxisAlignment: WrapCrossAlignment.center,
                    spacing: 4,
                    children: [
                      const Text(
                        'Chưa có tài khoản?',
                        style: TextStyle(fontSize: 13.5),
                      ),
                      InkWell(
                        onTap: widget.onOpenRegister,
                        child: const Text(
                          'Đăng ký ngay',
                          style: TextStyle(
                            fontSize: 13.5,
                            color: _accentOrange,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeroBrandCard() {
    return Container(
      height: 176,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE3EAE3)),
        gradient: const LinearGradient(
          colors: [Color(0xFFF3F8F1), Color(0xFFFFFFFF)],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Stack(
        children: [
          const Positioned(
            top: 10,
            left: 12,
            child: _MiniDecorBadge(
              icon: Icons.eco_outlined,
              color: Color(0xFF558B2F),
            ),
          ),
          const Positioned(
            top: 10,
            right: 12,
            child: _MiniDecorBadge(
              icon: Icons.delivery_dining_outlined,
              color: Color(0xFF2E7D32),
            ),
          ),
          Positioned.fill(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 66,
                    height: 66,
                    decoration: BoxDecoration(
                      color: const Color(0xFFE8F5E9),
                      borderRadius: BorderRadius.circular(18),
                      border: Border.all(color: _brandGreen, width: 1.6),
                    ),
                    child: const Icon(
                      Icons.storefront_rounded,
                      size: 36,
                      color: _brandDarkGreen,
                    ),
                  ),
                  const SizedBox(height: 10),
                  const Text(
                    'BÁCH HÓA 404',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 20,
                      fontWeight: FontWeight.w900,
                      color: _brandDarkGreen,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 2),
                  const Text(
                    'Thực phẩm tươi ngon · Giao hàng mỗi ngày',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 12,
                      color: Color(0xFF546E5A),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPromoCard() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [_promoBgStart, _promoBgEnd],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _promoBorder),
        boxShadow: const [
          BoxShadow(
            color: Color(0x144A3B1C),
            blurRadius: 8,
            offset: Offset(0, 3),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 2,
                  ),
                  decoration: BoxDecoration(
                    color: _brandDarkGreen,
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: const Text(
                    'ƯU ĐÃI TÂN BINH',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.w800,
                      letterSpacing: 0.5,
                      color: Color(0xFFF6F4EE),
                    ),
                  ),
                ),
                const SizedBox(height: 5),
                const Text(
                  'GIẢM ĐẾN 10%',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 17,
                    height: 1.1,
                    fontWeight: FontWeight.w900,
                    color: Color(0xFF233024),
                  ),
                ),
                const SizedBox(height: 2),
                const Text(
                  'CHO ĐƠN ĐẦU TIÊN',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11.5,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFF4F5D52),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Container(
            width: 114,
            height: 64,
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: const Color(0xFFFAF7F0),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: const Color(0xFFE0D4B6)),
            ),
            child: CustomPaint(painter: _PromoBasketArtwork()),
          ),
        ],
      ),
    );
  }
}

class _PromoBasketArtwork extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final ink = Paint()
      ..color = const Color(0xFF3F3528)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.55
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;

    // Bóng đổ mềm dưới giỏ
    canvas.drawOval(
      Rect.fromLTWH(size.width * 0.14, size.height * 0.80, size.width * 0.72, 9),
      Paint()..color = const Color(0x245C4B2E),
    );

    // Hộp sữa bên trái
    final milk = RRect.fromRectAndRadius(
      const Rect.fromLTWH(8, 15, 22, 35),
      const Radius.circular(4),
    );
    canvas.drawRRect(milk, Paint()..color = const Color(0xFFEAF2F7));
    canvas.drawRRect(milk, ink);
    canvas.drawLine(const Offset(8, 24), const Offset(30, 24), ink);

    // Lá & cà chua bên phải
    canvas.drawCircle(
      const Offset(85, 24),
      8.5,
      Paint()..color = const Color(0xFFE06D3B),
    );
    canvas.drawCircle(const Offset(85, 24), 8.5, ink);
    canvas.drawLine(
      const Offset(85, 15.5),
      const Offset(88, 10),
      Paint()
        ..color = const Color(0xFF2E7D32)
        ..strokeWidth = 2
        ..strokeCap = StrokeCap.round,
    );

    // Rau xanh sau giỏ
    canvas.drawCircle(
      const Offset(62, 20),
      10.5,
      Paint()..color = const Color(0xFF7CB368),
    );
    canvas.drawCircle(const Offset(62, 20), 10.5, ink);

    // Quai giỏ mây
    final handle = Path()
      ..moveTo(34, 31)
      ..quadraticBezierTo(57, 14, 80, 31);
    canvas.drawPath(handle, ink);

    // Thân giỏ tạp hóa
    final basket = Path()
      ..moveTo(22, 31)
      ..lineTo(92, 31)
      ..lineTo(84, 54)
      ..lineTo(30, 54)
      ..close();
    canvas.drawPath(basket, Paint()..color = const Color(0xFFD9B079));
    canvas.drawPath(basket, ink);

    // Nan đan trên giỏ
    canvas.drawLine(const Offset(25, 39), const Offset(89, 39), ink);
    canvas.drawLine(const Offset(28, 47), const Offset(86, 47), ink);
    canvas.drawLine(const Offset(44, 31), const Offset(47, 54), ink);
    canvas.drawLine(const Offset(57, 31), const Offset(57, 54), ink);
    canvas.drawLine(const Offset(70, 31), const Offset(68, 54), ink);
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

class _MiniDecorBadge extends StatelessWidget {
  final IconData icon;
  final Color color;

  const _MiniDecorBadge({
    required this.icon,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.10),
        shape: BoxShape.circle,
      ),
      child: Icon(icon, size: 16, color: color),
    );
  }
}