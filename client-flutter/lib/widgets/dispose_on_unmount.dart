import 'package:flutter/material.dart';

/// Hủy các [ChangeNotifier] (ví dụ [TextEditingController]) khi widget được gỡ
/// khỏi cây giao diện — tức là sau khi BottomSheet / Dialog đã chạy xong hiệu
/// ứng đóng, tránh lỗi "used after being disposed" và "_dependents.isEmpty".
class DisposeOnUnmount extends StatefulWidget {
  final List<ChangeNotifier> notifiers;
  final Widget child;

  const DisposeOnUnmount({
    super.key,
    required this.notifiers,
    required this.child,
  });

  @override
  State<DisposeOnUnmount> createState() => _DisposeOnUnmountState();
}

class _DisposeOnUnmountState extends State<DisposeOnUnmount> {
  @override
  void dispose() {
    for (final notifier in widget.notifiers) {
      notifier.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
