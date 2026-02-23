import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/pharmacy_availability.dart';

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

class AvailabilityRepository {
  AvailabilityRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<PharmacyAvailability>> fetchAll() async {
    final response = await _client
        .from(supabaseAvailabilityTable)
        .select(
          'id, product_id, pharmacy_id, in_stock, price, stock_quantity, last_updated, '
          'products:product_id (id, produit), '
          'pharmacies:pharmacy_id (id, name)'
        )
        .order(supabaseAvailabilityLastUpdatedColumn, ascending: false);
    final rows = response as List<dynamic>;
    return rows
        .map((row) =>
            PharmacyAvailability.fromSupabase(row as Map<String, dynamic>))
        .toList();
  }

  Future<List<PharmacyAvailability>> fetchForProduct(String productId) async {
    final response = await _client
        .from(supabaseAvailabilityTable)
        .select(
          'id, product_id, pharmacy_id, in_stock, price, stock_quantity, last_updated, '
          'products:product_id (id, produit), '
          'pharmacies:pharmacy_id (id, name)'
        )
        .eq(supabaseAvailabilityProductIdColumn, productId)
        .order(supabaseAvailabilityLastUpdatedColumn, ascending: false);
    final rows = response as List<dynamic>;
    return rows
        .map((row) =>
            PharmacyAvailability.fromSupabase(row as Map<String, dynamic>))
        .toList();
  }

  Future<List<PharmacyAvailability>> fetchForPharmacy(String pharmacyId) async {
    final response = await _client
        .from(supabaseAvailabilityTable)
        .select(
          'id, product_id, pharmacy_id, in_stock, price, stock_quantity, last_updated, '
          'products:product_id (id, produit), '
          'pharmacies:pharmacy_id (id, name)'
        )
        .eq(supabaseAvailabilityPharmacyIdColumn, pharmacyId)
        .order(supabaseAvailabilityLastUpdatedColumn, ascending: false);
    final rows = response as List<dynamic>;
    return rows
        .map((row) =>
            PharmacyAvailability.fromSupabase(row as Map<String, dynamic>))
        .toList();
  }

  Future<Map<String, ProductAvailabilitySummary>> getProductSummaries(
    List<PharmacyAvailability> entries,
  ) async {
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

  Future<void> upsertAvailability({
    required String pharmacyId,
    required String productId,
    required bool inStock,
    required double? price,
    required int stockQuantity,
  }) async {
    await _client.from(supabaseAvailabilityTable).upsert(
      {
        supabaseAvailabilityPharmacyIdColumn: pharmacyId,
        supabaseAvailabilityProductIdColumn: productId,
        supabaseAvailabilityInStockColumn: inStock,
        supabaseAvailabilityPriceColumn: price,
        supabaseAvailabilityStockQuantityColumn: stockQuantity,
        supabaseAvailabilityLastUpdatedColumn:
            DateTime.now().toIso8601String(),
      },
      onConflict:
          '$supabaseAvailabilityPharmacyIdColumn,$supabaseAvailabilityProductIdColumn',
    );
  }
}
