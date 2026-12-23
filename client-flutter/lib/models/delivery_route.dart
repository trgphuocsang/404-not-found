enum DeliveryRouteType { innerCity, interprovincial }

class DeliveryRouteEstimate {
  final DeliveryRouteType type;
  final DateTime earliestDelivery;
  final DateTime estimatedDelivery;

  const DeliveryRouteEstimate({
    required this.type,
    required this.earliestDelivery,
    required this.estimatedDelivery,
  });

  String get code => switch (type) {
    DeliveryRouteType.innerCity => 'NOI_THANH',
    DeliveryRouteType.interprovincial => 'LIEN_TINH',
  };

  String get label => switch (type) {
    DeliveryRouteType.innerCity => 'Nội thành ~4 giờ',
    DeliveryRouteType.interprovincial => 'Giao liên tỉnh 2–3 ngày',
  };

  String get windowLabel => switch (type) {
    DeliveryRouteType.innerCity =>
      'Giao trong ~4 giờ (dự kiến ${_formatTime(estimatedDelivery)})',
    DeliveryRouteType.interprovincial => 'Giao xa ~2–3 ngày',
  };

  String get displayLabel => switch (type) {
    DeliveryRouteType.innerCity =>
      '${_formatDate(estimatedDelivery)} · $windowLabel',
    DeliveryRouteType.interprovincial =>
      '${_formatDate(earliestDelivery)} - ${_formatDate(estimatedDelivery)} · $windowLabel',
  };
}

DeliveryRouteType classifyDeliveryRoute(String address) {
  final normalized = address
      .toLowerCase()
      .replaceAll('.', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();
  const innerCityTerms = [
    'hồ chí minh',
    'ho chi minh',
    'tp hcm',
    'tphcm',
    'sài gòn',
    'sai gon',
    'thủ đức',
    'thu duc',
    'bình thạnh',
    'binh thanh',
    'phú nhuận',
    'phu nhuan',
    'tân bình',
    'tan binh',
    'tân phú',
    'tan phu',
    'gò vấp',
    'go vap',
    'bình tân',
    'binh tan',
    'nhà bè',
    'nha be',
    'hóc môn',
    'hoc mon',
    'củ chi',
    'cu chi',
    'cần giờ',
    'can gio',
  ];
  if (innerCityTerms.any(normalized.contains)) {
    return DeliveryRouteType.innerCity;
  }

  const outOfCityTerms = [
    'hà nội',
    'ha noi',
    'đà nẵng',
    'da nang',
    'cần thơ',
    'can tho',
    'hải phòng',
    'hai phong',
    'thừa thiên huế',
    'thua thien hue',
    'thành phố huế',
    'thanh pho hue',
    'thành phố ',
    'thanh pho ',
    'nha trang',
    'khánh hòa',
    'khanh hoa',
    'biên hòa',
    'bien hoa',
    'đồng nai',
    'dong nai',
    'bình dương',
    'binh duong',
    'thủ dầu một',
    'thu dau mot',
    'vũng tàu',
    'vung tau',
    'long an',
    'tiền giang',
    'tien giang',
    'đà lạt',
    'da lat',
    'buôn ma thuột',
    'buon ma thuot',
    'quy nhơn',
    'quy nhon',
    'phan thiết',
    'phan thiet',
    'tỉnh ',
    'province ',
  ];
  if (outOfCityTerms.any(normalized.contains)) {
    return DeliveryRouteType.interprovincial;
  }

  final districtMatch = RegExp(
    r'(^|[^a-z0-9])q\s*(1[0-2]|[1-9])([^0-9]|$)',
  ).hasMatch(normalized);
  final districtNameMatch = RegExp(r'(^|[^a-z])quận([^a-z]|$)')
      .hasMatch(normalized) ||
      RegExp(r'(^|[^a-z])quan([^a-z]|$)').hasMatch(normalized);
  return districtMatch || districtNameMatch
      ? DeliveryRouteType.innerCity
      : DeliveryRouteType.interprovincial;
}

DeliveryRouteEstimate estimateDeliveryRoute(
  String address, {
  DateTime? now,
}) {
  final base = now ?? DateTime.now();
  final type = classifyDeliveryRoute(address);
  return _estimateForType(type, base);
}

DeliveryRouteEstimate estimateDeliveryRouteForOrder({
  required String address,
  DateTime? createdAt,
  String? savedRouteCode,
  DateTime? savedEarliestDelivery,
  DateTime? savedEstimatedDelivery,
  DateTime? fallbackNow,
}) {
  final type = switch (savedRouteCode?.trim().toUpperCase()) {
    'NOI_THANH' || 'INNER_CITY' => DeliveryRouteType.innerCity,
    'LIEN_TINH' || 'INTERPROVINCIAL' => DeliveryRouteType.interprovincial,
    _ => classifyDeliveryRoute(address),
  };
  final estimate = _estimateForType(
    type,
    createdAt ?? fallbackNow ?? DateTime.now(),
  );
  return DeliveryRouteEstimate(
    type: type,
    earliestDelivery: savedEarliestDelivery ?? estimate.earliestDelivery,
    estimatedDelivery: savedEstimatedDelivery ?? estimate.estimatedDelivery,
  );
}

DeliveryRouteEstimate _estimateForType(DeliveryRouteType type, DateTime base) {
  switch (type) {
    case DeliveryRouteType.innerCity:
      final arrival = base.add(const Duration(hours: 4));
      return DeliveryRouteEstimate(
        type: type,
        earliestDelivery: arrival,
        estimatedDelivery: arrival,
      );
    case DeliveryRouteType.interprovincial:
      return DeliveryRouteEstimate(
        type: type,
        earliestDelivery: base.add(const Duration(days: 2)),
        estimatedDelivery: base.add(const Duration(days: 3)),
      );
  }
}

String _formatDate(DateTime date) =>
    '${date.day.toString().padLeft(2, '0')}/'
    '${date.month.toString().padLeft(2, '0')}/'
    '${date.year.toString().padLeft(4, '0')}';

String _formatTime(DateTime date) =>
    '${date.hour.toString().padLeft(2, '0')}:'
    '${date.minute.toString().padLeft(2, '0')}';
