String formatOrderDateTime(String? raw) {
  if (raw == null || raw.trim().isEmpty) return '';
  final value = raw.trim();

  final parsed = DateTime.tryParse(value);
  if (parsed != null) {
    final vn = parsed.toUtc().add(const Duration(hours: 7));
    String two(int n) => n.toString().padLeft(2, '0');
    return '${two(vn.day)}/${two(vn.month)}/${vn.year} ${two(vn.hour)}:${two(vn.minute)}';
  }

  final match = RegExp(
    r'^(\d{4})-(\d{2})-(\d{2})[T ](\d{2}):(\d{2})',
  ).firstMatch(value);
  if (match != null) {
    return '${match.group(3)}/${match.group(2)}/${match.group(1)} ${match.group(4)}:${match.group(5)}';
  }

  return value.split('T').first;
}