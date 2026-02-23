import 'dart:convert';

import 'package:shared_preferences/shared_preferences.dart';

class LocalPricingStore {
  static const _pricesKey = 'product_prices';

  Future<void> setPrice(String productName, double? price) async {
    final data = await _loadPrices();

    if (price == null) {
      data.remove(productName);
    } else {
      data[productName] = [price];
    }

    await _savePrices(data);
  }

  Future<double?> getAveragePrice(String productName) async {
    final data = await _loadPrices();
    final prices = data[productName];
    if (prices == null || prices.isEmpty) return null;

    final total = prices.fold<double>(0, (sum, value) => sum + value);
    return total / prices.length;
  }

  Future<Map<String, double>> getAveragePrices() async {
    final data = await _loadPrices();

    return data.map((name, prices) {
      if (prices.isEmpty) return MapEntry(name, 0);
      final total = prices.fold<double>(0, (sum, value) => sum + value);
      return MapEntry(name, total / prices.length);
    });
  }

  Future<Map<String, List<double>>> _loadPrices() async {
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_pricesKey);
    if (raw == null || raw.isEmpty) return {};

    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    return decoded.map(
      (name, values) => MapEntry(
        name,
        (values as List).map((e) => (e as num).toDouble()).toList(),
      ),
    );
  }

  Future<void> _savePrices(Map<String, List<double>> data) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_pricesKey, jsonEncode(data));
  }
}
