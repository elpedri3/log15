import 'dart:convert';
import 'package:http/http.dart' as http;

class OnlineProductInfo {
  final String name;
  final String category;

  const OnlineProductInfo({
    required this.name,
    this.category = '',
  });
}

class OnlineBarcodeLookup {
  /// Looks up a barcode on OpenBeautyFacts and OpenFoodFacts (free, no key).
  /// Returns null gracefully if offline or not found.
  static Future<OnlineProductInfo?> lookup(String barcode) async {
    final clean = barcode.trim();
    if (clean.isEmpty) return null;

    final endpoints = [
      'https://world.openbeautyfacts.org/api/v0/product/$clean.json',
      'https://world.openfoodfacts.org/api/v0/product/$clean.json',
    ];

    for (final url in endpoints) {
      try {
        final res = await http
            .get(Uri.parse(url))
            .timeout(const Duration(seconds: 4));
        if (res.statusCode == 200) {
          final jsonMap = jsonDecode(res.body) as Map<String, dynamic>;
          if (jsonMap['status'] == 1 && jsonMap['product'] is Map) {
            final prod = jsonMap['product'] as Map<String, dynamic>;
            final name = (prod['product_name_ar'] as String?) ??
                (prod['product_name_fr'] as String?) ??
                (prod['product_name'] as String?) ??
                '';
            final brand = (prod['brands'] as String?) ?? '';
            final fullName = brand.isNotEmpty && !name.contains(brand)
                ? '$brand - $name'.trim()
                : name.trim();
            if (fullName.isNotEmpty) {
              return OnlineProductInfo(
                name: fullName,
                category: (prod['categories'] as String?)?.split(',').first.trim() ?? '',
              );
            }
          }
        }
      } catch (_) {
        // Offline or timeout — fall back cleanly
      }
    }
    return null;
  }
}
