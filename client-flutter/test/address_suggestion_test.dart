import 'package:flutter_test/flutter_test.dart';
import 'package:tv3_client/models/address_suggestion.dart';

void main() {
  group('Vietnamese address suggestions', () {
    test('matches Vietnamese street names with or without accents', () {
      final withoutAccents = suggestVietnameseAddresses('lo gom');
      final withAccents = suggestVietnameseAddresses('Lò Gốm');

      expect(withoutAccents, isNotEmpty);
      expect(withoutAccents.first.street, 'Lò Gốm');
      expect(withAccents.first.label, withoutAccents.first.label);
    });

    test('preserves the house number entered before a matching street', () {
      final suggestion = suggestVietnameseAddresses('987/3 Lò Gốm').first;

      expect(
        suggestion.formatAddress('987/3 Lò Gốm'),
        '987/3 Lò Gốm, Phường 8, Quận 6, TP. Hồ Chí Minh',
      );
    });

    test('does not duplicate a street name that starts with a number', () {
      final suggestion = suggestVietnameseAddresses('30 Tháng 4').first;

      expect(
        suggestion.formatAddress('30 Tháng 4'),
        '30 Tháng 4, Phường Xuân Khánh, Quận Ninh Kiều, TP. Cần Thơ',
      );
    });

    test('limits suggestions to five even when a larger limit is requested', () {
      expect(
        suggestVietnameseAddresses('phường', limit: 20),
        hasLength(5),
      );
    });

    test('supports common district abbreviations', () {
      final suggestions = suggestVietnameseAddresses('p8 q6');

      expect(suggestions, isNotEmpty);
      expect(suggestions.first.street, 'Lò Gốm');
    });
  });
}
