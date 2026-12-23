class AddressSuggestion {
  final String street;
  final String ward;
  final String district;
  final String city;

  const AddressSuggestion({
    required this.street,
    required this.ward,
    required this.district,
    required this.city,
  });

  String get label => '$street, $ward, $district, $city';

  String formatAddress(String typedAddress) {
    final match = RegExp(
      r'^\s*(\d+(?:\/\d+)?[A-Za-z]?)\s+(.+)$',
    ).firstMatch(typedAddress);
    final houseNumber = match?.group(1);
    final typedStreet = match?.group(2);
    if (houseNumber == null || typedStreet == null) {
      return label;
    }
    final numberedStreet = RegExp(r'^\d+\s+(.+)$')
        .firstMatch(_normalizeVietnamese(street))
        ?.group(1);
    if (numberedStreet != null &&
        numberedStreet.startsWith(_normalizeVietnamese(typedStreet))) {
      return label;
    }
    return '$houseNumber $label';
  }
}

const vietnameseAddressSuggestions = <AddressSuggestion>[
  AddressSuggestion(
    street: 'Lò Gốm',
    ward: 'Phường 8',
    district: 'Quận 6',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Hậu Giang',
    ward: 'Phường 11',
    district: 'Quận 6',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Nguyễn Trãi',
    ward: 'Phường 7',
    district: 'Quận 5',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Lý Thường Kiệt',
    ward: 'Phường 14',
    district: 'Quận 10',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Cách Mạng Tháng 8',
    ward: 'Phường 10',
    district: 'Quận 3',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Cách Mạng Tháng 8',
    ward: 'Phường 12',
    district: 'Quận 10',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Lê Văn Sỹ',
    ward: 'Phường 13',
    district: 'Quận 3',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Lê Văn Sỹ',
    ward: 'Phường 1',
    district: 'Quận Tân Bình',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Võ Văn Ngân',
    ward: 'Phường Linh Chiểu',
    district: 'TP. Thủ Đức',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Phan Xích Long',
    ward: 'Phường 2',
    district: 'Quận Phú Nhuận',
    city: 'TP. Hồ Chí Minh',
  ),
  AddressSuggestion(
    street: 'Trần Duy Hưng',
    ward: 'Phường Trung Hòa',
    district: 'Quận Cầu Giấy',
    city: 'TP. Hà Nội',
  ),
  AddressSuggestion(
    street: 'Nguyễn Trãi',
    ward: 'Phường Thượng Đình',
    district: 'Quận Thanh Xuân',
    city: 'TP. Hà Nội',
  ),
  AddressSuggestion(
    street: 'Trần Phú',
    ward: 'Phường Hải Châu 1',
    district: 'Quận Hải Châu',
    city: 'TP. Đà Nẵng',
  ),
  AddressSuggestion(
    street: '30 Tháng 4',
    ward: 'Phường Xuân Khánh',
    district: 'Quận Ninh Kiều',
    city: 'TP. Cần Thơ',
  ),
  AddressSuggestion(
    street: 'Đại lộ Bình Dương',
    ward: 'Phường Phú Hòa',
    district: 'TP. Thủ Dầu Một',
    city: 'Tỉnh Bình Dương',
  ),
  AddressSuggestion(
    street: 'Phạm Văn Thuận',
    ward: 'Phường Tân Tiến',
    district: 'TP. Biên Hòa',
    city: 'Tỉnh Đồng Nai',
  ),
];

List<AddressSuggestion> suggestVietnameseAddresses(
  String query, {
  int limit = 5,
}) {
  if (limit <= 0) return const [];

  final trimmedQuery = query.trim();
  final houseNumberMatch = RegExp(
    r'^\d+(?:\/\d+)?[A-Za-z]?\s+(.+)$',
  ).firstMatch(trimmedQuery);
  final textQuery = houseNumberMatch?.group(1) ?? trimmedQuery;
  if (textQuery.length < 2) return const [];

  final normalizedQuery = _expandAddressAbbreviations(
    _normalizeVietnamese(textQuery),
  );
  final tokens = normalizedQuery
      .split(RegExp(r'\s+'))
      .where((token) => token.isNotEmpty)
      .toList();
  if (tokens.isEmpty) return const [];

  return vietnameseAddressSuggestions
      .where((suggestion) {
        final searchableText = _normalizeVietnamese(suggestion.label);
        return tokens.every(searchableText.contains);
      })
      .take(limit > 5 ? 5 : limit)
      .toList(growable: false);
}

String _expandAddressAbbreviations(String value) {
  return value
      .replaceAllMapped(
        RegExp(r'\b(?:tp\s*)?hcm\b'),
        (_) => 'ho chi minh',
      )
      .replaceAllMapped(RegExp(r'\bq\s*(\d{1,2})\b'), (match) {
        return 'quan ${match.group(1)}';
      })
      .replaceAllMapped(RegExp(r'\bp\s*(\d{1,2})\b'), (match) {
        return 'phuong ${match.group(1)}';
      });
}

String _normalizeVietnamese(String value) {
  return value
      .toLowerCase()
      .replaceAll(RegExp(r'[àáạảãâầấậẩẫăằắặẳẵ]'), 'a')
      .replaceAll(RegExp(r'[èéẹẻẽêềếệểễ]'), 'e')
      .replaceAll(RegExp(r'[ìíịỉĩ]'), 'i')
      .replaceAll(RegExp(r'[òóọỏõôồốộổỗơờớợởỡ]'), 'o')
      .replaceAll(RegExp(r'[ùúụủũưừứựửữ]'), 'u')
      .replaceAll(RegExp(r'[ỳýỵỷỹ]'), 'y')
      .replaceAll('đ', 'd')
      .replaceAll(RegExp(r'[^a-z0-9]+'), ' ')
      .trim();
}
