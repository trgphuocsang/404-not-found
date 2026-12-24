import 'package:flutter/material.dart';

class OrderReviewScreen extends StatefulWidget {
  final Map<String, dynamic> order;
  final Map<String, dynamic>? initialReview;
  final Future<void> Function(Map<String, dynamic> payload)? onSubmitReview;

  const OrderReviewScreen({
    super.key,
    required this.order,
    this.initialReview,
    this.onSubmitReview,
  });

  @override
  State<OrderReviewScreen> createState() => _OrderReviewScreenState();
}

class _OrderReviewScreenState extends State<OrderReviewScreen> {
  late int _rating;
  late final TextEditingController _commentController;
  late final Set<String> _selectedTags;
  bool _submitting = false;

  static const List<String> _quickTags = [
    'Giao đúng hẹn',
    'Đóng gói kỹ',
    'Đúng mô tả',
    'Tươi ngon / chất lượng',
    'Nhân viên thân thiện',
  ];

  @override
  void initState() {
    super.initState();
    final initial = widget.initialReview;
    final rawRating = initial?['rating'];
    _rating = rawRating is int
        ? rawRating.clamp(1, 5)
        : int.tryParse(rawRating?.toString() ?? '')?.clamp(1, 5) ?? 5;

    _commentController = TextEditingController(
      text: (initial?['comment'] ?? '').toString(),
    );

    final rawTags = initial?['tags'];
    if (rawTags is List) {
      _selectedTags = rawTags.map((e) => e.toString()).toSet();
    } else {
      _selectedTags = <String>{'Giao đúng hẹn', 'Đóng gói kỹ'};
    }
  }

  @override
  void dispose() {
    _commentController.dispose();
    super.dispose();
  }

  String _resolveOrderId() {
    for (final key in const [
      'id',
      'orderId',
      'order_id',
      'code',
      'orderCode',
      'order_code',
    ]) {
      final value = widget.order[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return '';
  }

  String _resolveOrderCode() {
    for (final key in const [
      'code',
      'orderCode',
      'order_code',
      'id',
      'orderId',
      'order_id',
    ]) {
      final value = widget.order[key];
      if (value != null && value.toString().trim().isNotEmpty) {
        return value.toString().trim();
      }
    }
    return 'Đơn hàng';
  }

  List<String> _extractItemNames() {
    final rawItems = widget.order['items'] ??
        widget.order['orderItems'] ??
        widget.order['details'];
    if (rawItems is! List) return const [];

    return rawItems
        .whereType()
        .map((item) {
          final name =
              (item['name'] ?? item['productName'] ?? item['title'] ?? '')
                  .toString()
                  .trim();
          final qty = item['quantity'] ?? item['qty'];
          if (name.isEmpty) return '';
          return qty != null ? '$name (x$qty)' : name;
        })
        .where((entry) => entry.isNotEmpty)
        .toList();
  }

  Future<void> _submit() async {
    if (_submitting) return;
    setState(() => _submitting = true);

    final orderId = _resolveOrderId();
    final orderCode = _resolveOrderCode();

    final payload = <String, dynamic>{
      'orderId': orderId,
      'order_id': orderId,
      'orderCode': orderCode,
      'rating': _rating,
      'tags': _selectedTags.toList(),
      'comment': _commentController.text.trim(),
      'createdAt': DateTime.now().toIso8601String(),
    };

    try {
      if (widget.onSubmitReview != null) {
        await widget.onSubmitReview!(payload);
      } else {
        await Future<void>.delayed(const Duration(milliseconds: 250));
      }

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Đã gửi đánh giá cho $orderCode')),
      );
      Navigator.of(context).pop(payload);
    } catch (error) {
      if (!mounted) return;
      setState(() => _submitting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Gửi đánh giá thất bại: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final orderCode = _resolveOrderCode();
    final itemNames = _extractItemNames();
    final ratingLabel = switch (_rating) {
      5 => 'Tuyệt vời',
      4 => 'Hài lòng',
      3 => 'Bình thường',
      2 => 'Chưa tốt',
      _ => 'Tệ',
    };

    return Scaffold(
      appBar: AppBar(
        title: Text('Đánh giá $orderCode'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          if (itemNames.isNotEmpty) ...[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Sản phẩm trong đơn',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      itemNames.join(', '),
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
          ],
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Chất lượng đơn hàng',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Text(
                        '$_rating/5 · $ratingLabel',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Theme.of(context).colorScheme.primary,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: List.generate(5, (index) {
                      final star = index + 1;
                      final active = star <= _rating;
                      return IconButton(
                        onPressed: _submitting
                            ? null
                            : () => setState(() => _rating = star),
                        icon: Icon(
                          active
                              ? Icons.star_rounded
                              : Icons.star_outline_rounded,
                          color: Colors.amber,
                          size: 36,
                        ),
                      );
                    }),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Text(
            'Điểm nổi bật',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _quickTags.map((tag) {
              final selected = _selectedTags.contains(tag);
              return FilterChip(
                label: Text(tag),
                selected: selected,
                onSelected: _submitting
                    ? null
                    : (value) {
                        setState(() {
                          if (value) {
                            _selectedTags.add(tag);
                          } else {
                            _selectedTags.remove(tag);
                          }
                        });
                      },
              );
            }).toList(),
          ),
          const SizedBox(height: 16),
          TextField(
            controller: _commentController,
            enabled: !_submitting,
            maxLines: 4,
            maxLength: 500,
            decoration: const InputDecoration(
              labelText: 'Nhận xét thêm (không bắt buộc)',
              hintText: 'Chia sẻ trải nghiệm giao hàng, sản phẩm...',
              border: OutlineInputBorder(),
            ),
          ),
          const SizedBox(height: 20),
          SizedBox(
            height: 48,
            child: FilledButton(
              onPressed: _submitting ? null : _submit,
              child: _submitting
                  ? const SizedBox(
                      width: 22,
                      height: 22,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : Text(
                      widget.initialReview == null
                          ? 'Gửi đánh giá'
                          : 'Cập nhật đánh giá',
                    ),
            ),
          ),
        ],
      ),
    );
  }
}