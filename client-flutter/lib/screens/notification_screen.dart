import 'package:flutter/material.dart';

import '../services/api_client.dart';
import '../services/frequent_notification_service.dart';

class NotificationScreen extends StatefulWidget {
  final NotificationService? notificationService;
  final VoidCallback? onUnreadChanged;

  const NotificationScreen({
    super.key,
    this.notificationService,
    this.onUnreadChanged,
  });

  @override
  State<NotificationScreen> createState() => _NotificationScreenState();
}

class _NotificationScreenState extends State<NotificationScreen> {
  late final NotificationService _service;
  List<Map<String, dynamic>> _items = const [];
  int _unreadCount = 0;
  bool _isLoading = true;
  bool _isMarkingAll = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _service = widget.notificationService ?? NotificationService();
    _loadNotifications();
  }

  Future<void> _loadNotifications() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final listData = await _service.getNotifications(limit: 50, offset: 0);
      final unreadData = await _service.getUnreadCount();
      if (!mounted) return;

      dynamic rawList = listData;
      if (listData is Map<String, dynamic>) {
        rawList =
            listData['data'] ??
            listData['items'] ??
            listData['thongBao'] ??
            listData['thong_bao'] ??
            const [];
      }
      final parsed = rawList is List
          ? rawList.whereType<Map<String, dynamic>>().toList()
          : <Map<String, dynamic>>[];

      int unread = 0;
      if (unreadData is Map<String, dynamic>) {
        final rawCount =
            unreadData['count'] ??
            unreadData['chuaDoc'] ??
            unreadData['chua_doc'] ??
            unreadData['data'];
        if (rawCount is int) {
          unread = rawCount;
        } else if (rawCount is Map<String, dynamic>) {
          final inner = rawCount['count'] ?? rawCount['chua_doc'] ?? 0;
          unread = inner is int ? inner : int.tryParse(inner.toString()) ?? 0;
        } else {
          unread = int.tryParse(rawCount?.toString() ?? '') ?? 0;
        }
      }

      setState(() {
        _items = parsed;
        _unreadCount = unread;
        _isLoading = false;
      });
      widget.onUnreadChanged?.call();
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _errorMessage = e.message;
        _isLoading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Không tải được danh sách thông báo.';
        _isLoading = false;
      });
    }
  }

  bool _isRead(Map<String, dynamic> item) {
    final val = item['da_doc'] ?? item['daDoc'] ?? item['isRead'] ?? false;
    return val == true || val.toString() == '1';
  }

  int _itemId(Map<String, dynamic> item) {
    final raw = item['id'];
    return raw is int ? raw : int.tryParse(raw?.toString() ?? '') ?? 0;
  }

  String _typeLabel(String type) {
    switch (type.toUpperCase()) {
      case 'KHUYEN_MAI':
        return 'Khuyến mãi';
      case 'DON_HANG':
        return 'Đơn hàng';
      case 'CANH_BAO_KHO':
        return 'Cảnh báo kho';
      case 'HE_THONG':
        return 'Hệ thống';
      default:
        return type.isEmpty ? 'Thông báo' : type;
    }
  }

  Future<void> _markOneRead(Map<String, dynamic> item) async {
    if (_isRead(item)) return;
    final id = _itemId(item);
    if (id <= 0) return;

    try {
      await _service.markAsRead(id);
      if (!mounted) return;
      await _loadNotifications();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    }
  }

  Future<void> _markAllRead() async {
    if (_isMarkingAll || _unreadCount == 0) return;
    setState(() => _isMarkingAll = true);
    try {
      await _service.markAllAsRead();
      if (!mounted) return;
      await _loadNotifications();
    } on ApiException catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(e.message)));
    } finally {
      if (mounted) {
        setState(() => _isMarkingAll = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text('Thông báo ($_unreadCount chưa đọc)'),
        actions: [
          TextButton(
            onPressed: (_isMarkingAll || _unreadCount == 0)
                ? null
                : _markAllRead,
            child: const Text('Đọc tất cả'),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMessage != null && _items.isEmpty
          ? Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(_errorMessage!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(
                    onPressed: _loadNotifications,
                    child: const Text('Thử lại'),
                  ),
                ],
              ),
            )
          : _items.isEmpty
          ? RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView(
                children: const [
                  SizedBox(height: 140),
                  Center(child: Text('Chưa có thông báo nào.')),
                ],
              ),
            )
          : RefreshIndicator(
              onRefresh: _loadNotifications,
              child: ListView.separated(
                padding: const EdgeInsets.all(12),
                itemCount: _items.length,
                separatorBuilder: (_, _) => const SizedBox(height: 8),
                itemBuilder: (context, index) {
                  final item = _items[index];
                  final read = _isRead(item);
                  final title =
                      (item['tieu_de'] ?? item['tieuDe'] ?? 'Thông báo')
                          .toString();
                  final content = (item['noi_dung'] ?? item['noiDung'] ?? '')
                      .toString();
                  final type = (item['loai'] ?? item['loai_thong_bao'] ?? '')
                      .toString();

                  return Card(
                    color: read
                        ? null
                        : Theme.of(context).colorScheme.primaryContainer
                              .withValues(alpha: 0.35),
                    child: ListTile(
                      onTap: () => _markOneRead(item),
                      title: Text(
                        title,
                        style: TextStyle(
                          fontWeight: read
                              ? FontWeight.normal
                              : FontWeight.bold,
                        ),
                      ),
                      subtitle: Text(
                        content.isNotEmpty
                            ? '${_typeLabel(type)} · $content'
                            : _typeLabel(type),
                      ),
                      trailing: read
                          ? null
                          : const Icon(Icons.mark_email_unread_outlined),
                    ),
                  );
                },
              ),
            ),
    );
  }
}
