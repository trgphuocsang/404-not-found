import 'package:flutter/material.dart';
import '../screens/order_review_screen.dart';

class OrderReviewActionButton extends StatefulWidget {
  final Map<String, dynamic> order;
  final List<dynamic> reviews;
  final Future<void> Function(Map<String, dynamic> payload)? onSubmitReview;
  final void Function(Map<String, dynamic> savedReview)? onReviewSaved;
  final bool compact;

  const OrderReviewActionButton({
    super.key,
    required this.order,
    this.reviews = const [],
    this.onSubmitReview,
    this.onReviewSaved,
    this.compact = false,
  });

  @override
  State<OrderReviewActionButton> createState() =>
      _OrderReviewActionButtonState();
}

class _OrderReviewActionButtonState extends State<OrderReviewActionButton> {
  bool _opening = false;

  String _orderKey(Map<String, dynamic> map) {
    for (final key in const [
      'id',
      'orderId',
      'order_id',
      'code',
      'orderCode',
      'order_code',
    ]) {
      final value = map[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  bool get _isDelivered {
    final rawStatus = (widget.order['status'] ??
            widget.order['orderStatus'] ??
            widget.order['order_status'] ??
            '')
        .toString()
        .toLowerCase()
        .trim();
    return rawStatus == 'delivered' ||
        rawStatus == 'completed' ||
        rawStatus.contains('đã giao') ||
        rawStatus.contains('hoàn thành');
  }

  Map<String, dynamic>? get _existingReview {
    final orderId = _orderKey(widget.order);
    if (orderId.isEmpty) return null;

    for (final raw in widget.reviews) {
      if (raw is! Map) continue;
      final review = Map<String, dynamic>.from(raw);
      final reviewOrderId = (review['orderId'] ??
              review['order_id'] ??
              review['code'] ??
              '')
          .toString()
          .trim();
      if (reviewOrderId == orderId) {
        return review;
      }
    }
    return null;
  }

  bool get _hasReviewed {
    return widget.order['isReviewed'] == true ||
        widget.order['hasReview'] == true ||
        _existingReview != null;
  }

  Future<void> _openReviewScreen() async {
    if (_opening) return;
    setState(() => _opening = true);

    try {
      final result = await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => OrderReviewScreen(
            order: widget.order,
            initialReview: _existingReview,
            onSubmitReview: widget.onSubmitReview,
          ),
        ),
      );

      if (!mounted || result is! Map) return;

      final savedReview = Map<String, dynamic>.from(result);
      widget.order['isReviewed'] = true;
      widget.order['hasReview'] = true;
      widget.onReviewSaved?.call(savedReview);
      setState(() {});
    } finally {
      if (mounted) {
        setState(() => _opening = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_isDelivered) return const SizedBox.shrink();

    final reviewed = _hasReviewed;
    final label = reviewed ? 'Đã đánh giá' : 'Đánh giá';
    final icon =
        reviewed ? Icons.rate_review_outlined : Icons.star_rate_rounded;
    final onPressed = _opening ? null : _openReviewScreen;

    if (widget.compact) {
      return TextButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
    }

    if (reviewed) {
      return OutlinedButton.icon(
        onPressed: onPressed,
        icon: Icon(icon, size: 18),
        label: Text(label),
      );
    }

    return FilledButton.icon(
      onPressed: onPressed,
      icon: Icon(icon, size: 18),
      label: Text(label),
    );
  }
}