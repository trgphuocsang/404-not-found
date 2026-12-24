import 'package:flutter/material.dart';

String stockStatusLabel(String? tinhTrangTon) {
  switch ((tinhTrangTon ?? '').toUpperCase()) {
    case 'CON_HANG':
      return 'Còn hàng';
    case 'SAP_HET':
      return 'Sắp hết';
    case 'HET_HANG':
      return 'Hết hàng';
    default:
      return 'Đang cập nhật';
  }
}

class ProductNetworkImage extends StatelessWidget {
  final String? imageUrl;
  final double height;
  final double? width;
  final BoxFit fit;

  const ProductNetworkImage({
    super.key,
    required this.imageUrl,
    this.height = 160,
    this.width,
    this.fit = BoxFit.cover,
  });

  @override
  Widget build(BuildContext context) {
    final cleanUrl = imageUrl?.trim() ?? '';
    final placeholder = Container(
      height: height,
      width: width,
      color: Colors.black12,
      alignment: Alignment.center,
      child: const Icon(Icons.inventory_2_outlined, size: 40),
    );

    if (!cleanUrl.startsWith('http')) {
      return placeholder;
    }

    return Image.network(
      cleanUrl,
      height: height,
      width: width,
      fit: fit,
      loadingBuilder: (context, child, loadingProgress) {
        if (loadingProgress == null) return child;
        return Container(
          height: height,
          width: width,
          color: Colors.black12,
          alignment: Alignment.center,
          child: const CircularProgressIndicator(strokeWidth: 2),
        );
      },
      errorBuilder: (_, _, _) => placeholder,
    );
  }
}