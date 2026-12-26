import 'dart:convert';
import 'package:shared_preferences/shared_preferences.dart';

typedef ReviewEntry = Map<String, dynamic>;

class ReviewStorageService {
  String _storageKey(int userId) => 'bach_hoa_reviews_$userId';

  Future<List<ReviewEntry>> getReviews(int userId) async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey(userId));
    if (raw == null || raw.isEmpty) return <ReviewEntry>[];

    final decoded = jsonDecode(raw);
    if (decoded is! List) {
      throw const FormatException('Du lieu danh gia khong hop le.');
    }

    final items = <ReviewEntry>[];
    for (final item in decoded) {
      if (item is Map) {
        items.add(ReviewEntry.from(item));
      }
    }
    return items;
  }

  Future<void> saveReview(int userId, ReviewEntry review) async {
    final reviews = List<ReviewEntry>.from(await getReviews(userId));
    final reviewKey = review['reviewKey']?.toString();
    if (reviewKey == null || reviewKey.isEmpty) {
      throw ArgumentError.value(reviewKey, 'reviewKey', 'Khong duoc de trong.');
    }

    final entry = ReviewEntry.from(review);
    final idx = reviews.indexWhere(
      (item) => item['reviewKey']?.toString() == reviewKey,
    );
    if (idx < 0) {
      reviews.add(entry);
    } else {
      reviews[idx] = entry;
    }

    final prefs = await SharedPreferences.getInstance();
    final ok = await prefs.setString(_storageKey(userId), jsonEncode(reviews));
    if (!ok) {
      throw StateError('Khong luu duoc danh gia.');
    }
  }
}