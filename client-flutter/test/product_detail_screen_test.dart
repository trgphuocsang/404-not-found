import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:tv3_client/models/product.dart';
import 'package:tv3_client/screens/product_detail_screen.dart';
import 'package:tv3_client/services/cart_controller.dart';

void main() {
  testWidgets('quantity and frequent-save actions fit narrow screens', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(320, 800));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final cart = CartController();
    addTearDown(cart.dispose);

    await tester.pumpWidget(
      MaterialApp(
        home: ProductDetailScreen(
          initialProduct: const ProductModel(
            id: 0,
            tenSanPham: 'Nước khoáng LaVie',
            donViTinh: 'chai',
            giaBan: 6000,
          ),
          cartController: cart,
          userId: '1',
        ),
      ),
    );
    await tester.pump();

    expect(tester.takeException(), isNull);
    expect(find.text('Lưu mua thường xuyên'), findsOneWidget);
  });
}
