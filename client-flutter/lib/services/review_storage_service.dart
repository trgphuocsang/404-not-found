import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class ReviewStorageService {
  String _storageKey(int userId) => 'bach_hoa_reviews_$userId';

  Future<List<Map<String, dynamic>>> getReviews(int userId) async {
    final preferences = await SharedPreferences.getInstance();
    final encoded = preferences.getString(_storageKey(userId));
    if (encoded == null || encoded.isEmpty) return const [];

    final decoded = jsonDecode(encoded);
    if (decoded is! List) {
      throw const FormatException('Dữ liệu đánh giá đã lưu không hợp lệ.');
    }
    return decoded
        .whereType<Map>()
        .map((entry) => Map<String, dynamic>.from(entry))
        .toList();
  }

  Future<void> saveReview(
    int userId,
    Map<String, dynamic> review,
  ) async {
    final reviews = await getReviews(userId);
    final reviewKey = review['reviewKey']?.toString();
    if (reviewKey == null || reviewKey.isEmpty) {
      throw ArgumentError.value(reviewKey, 'reviewKey', 'Không được để trống.');
    }

    final existingIndex = reviews.indexWhere(
      (entry) => entry['reviewKey']?.toString() == reviewKey,
    );
    if (existingIndex < 0) {
      reviews.add(review);
    } else {
      reviews[existingIndex] = review;
    }

    final preferences = await SharedPreferences.getInstance();
    final saved = await preferences.setString(
      _storageKey(userId),
      jsonEncode(reviews),
    );
    if (!saved) {
      throw StateError('Không lưu được đánh giá trên thiết bị.');
    }
  }
}
