import 'package:flutter_test/flutter_test.dart';
import 'package:tv3_client/main.dart';

void main() {
  testWidgets('App builds without crashing', (WidgetTester tester) async {
    await tester.pumpWidget(const Tv3ClientApp());
    expect(find.byType(Tv3ClientApp), findsOneWidget);
  });
}