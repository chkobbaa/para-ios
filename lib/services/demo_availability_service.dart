import 'dart:convert';
import 'dart:math';

import 'package:shared_preferences/shared_preferences.dart';

import '../config/demo_config.dart';
import '../data/fake_pharmacies.dart';
import '../models/pharmacy.dart';
import '../models/pharmacy_availability.dart';
import '../models/product.dart';

class PriceStats {
  final double average;
  final double min;
  final double max;

  const PriceStats({
    required this.average,
    required this.min,
    required this.max,
  });

  factory PriceStats.fromPrices(List<double> prices) {
    final sorted = List<double>.from(prices)..sort();
    final total = prices.fold<double>(0, (sum, value) => sum + value);
    return PriceStats(
      average: total / prices.length,
      min: sorted.first,
      max: sorted.last,
    );
  }
}

class ProductAvailabilitySummary {
  final int pharmacyCount;
  final PriceStats? priceStats;

  const ProductAvailabilitySummary({
    required this.pharmacyCount,
    required this.priceStats,
  });
}

class DemoAvailabilityService {
  static const _storageKey = 'demo_availability_v1';

  Future<void> resetDemoData() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_storageKey);
  }

  Future<List<PharmacyAvailability>> getAll({
    List<Product>? products,
    List<Pharmacy>? pharmacies,
  }) async {
    if (!isDemoMode) return [];
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw == null || raw.isEmpty) {
      if (products == null || products.isEmpty) return [];
      final seeded = _seedAvailability(
        products: products,
        pharmacies: pharmacies,
      );
      await prefs.setString(
        _storageKey,
        jsonEncode(seeded.map((e) => e.toJson()).toList()),
      );
      return seeded;
    }

    final decoded = jsonDecode(raw) as List<dynamic>;
    return decoded
      .map((item) => PharmacyAvailability.fromJson(item as Map<String, dynamic>))
      .toList();
  }

  Future<Map<String, ProductAvailabilitySummary>> getProductSummaries({
    List<Product>? products,
    List<Pharmacy>? pharmacies,
  }) async {
    final entries = await getAll(
      products: products,
      pharmacies: pharmacies,
    );
    final Map<String, List<PharmacyAvailability>> grouped = {};

    for (final entry in entries) {
      grouped.putIfAbsent(entry.productName, () => []).add(entry);
    }

    return grouped.map((productName, list) {
      final prices = list
          .where((entry) => entry.price != null)
          .map((entry) => entry.price!)
          .toList();

      return MapEntry(
        productName,
        ProductAvailabilitySummary(
          pharmacyCount: list.length,
          priceStats: prices.isEmpty ? null : PriceStats.fromPrices(prices),
        ),
      );
    });
  }

  Future<List<PharmacyAvailability>> getForProduct(
    String productName, {
    List<Product>? products,
    List<Pharmacy>? pharmacies,
  }) async {
    final all = await getAll(
      products: products,
      pharmacies: pharmacies,
    );
    return all.where((entry) => entry.productName == productName).toList();
  }

  Future<List<PharmacyAvailability>> getForPharmacy(
    String pharmacyName, {
    List<Product>? products,
    List<Pharmacy>? pharmacies,
  }) async {
    final all = await getAll(
      products: products,
      pharmacies: pharmacies,
    );
    return all.where((entry) => entry.pharmacyName == pharmacyName).toList();
  }

  Future<PharmacyAvailability?> getEntry(
    String pharmacyName,
    String productName, {
    List<Product>? products,
    List<Pharmacy>? pharmacies,
  }) async {
    final all = await getAll(
      products: products,
      pharmacies: pharmacies,
    );
    for (final entry in all) {
      if (entry.pharmacyName == pharmacyName &&
          entry.productName == productName) {
        return entry;
      }
    }
    return null;
  }

  Future<void> upsertAvailability({
    required String pharmacyName,
    required String productName,
    required bool inStock,
    required double? price,
    int stockQuantity = 0,
  }) async {
    final all = await getAll();
    final index = all.indexWhere(
      (entry) =>
          entry.pharmacyName == pharmacyName &&
          entry.productName == productName,
    );

    final updated = PharmacyAvailability(
      productName: productName,
      pharmacyName: pharmacyName,
      inStock: inStock,
      price: price,
      lastUpdated: DateTime.now(),
      stockQuantity: stockQuantity,
    );

    if (index >= 0) {
      all[index] = updated;
    } else {
      all.add(updated);
    }

    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(all.map((e) => e.toJson()).toList()),
    );
  }

  List<PharmacyAvailability> _seedAvailability({
    required List<Product> products,
    List<Pharmacy>? pharmacies,
  }) {
    final rng = Random();
    final List<PharmacyAvailability> entries = [];
    final seedPharmacies =
        (pharmacies == null || pharmacies.isEmpty) ? fakePharmacies : pharmacies;

    for (final product in products) {
      // 95% of products are included (was 85%)
      final shouldInclude = rng.nextDouble() > 0.05;
      if (!shouldInclude) continue;

      for (final pharmacy in seedPharmacies) {
        // 75% chance a pharmacy has this product (was 55%)
        if (rng.nextDouble() > 0.75) continue;

        // 85% chance it's in stock (was 70%)
        final inStock = rng.nextDouble() > 0.15;
        final price = inStock
            ? _randomizePrice(product.avgPrice, rng)
            : null;
        final hoursAgo = rng.nextInt(7 * 24) + 1;
        // Stock quantity between 1-50 if in stock
        final stockQty = inStock ? rng.nextInt(50) + 1 : 0;

        entries.add(
          PharmacyAvailability(
            productName: product.name,
            pharmacyName: pharmacy.name,
            inStock: inStock,
            price: price,
            lastUpdated: DateTime.now().subtract(
              Duration(hours: hoursAgo),
            ),
            stockQuantity: stockQty,
          ),
        );
      }
    }

    return entries;
  }

  double _randomizePrice(double base, Random rng) {
    final factor = 0.85 + rng.nextDouble() * 0.5;
    final value = base * factor;
    return (value * 2).roundToDouble() / 2;
  }
}
