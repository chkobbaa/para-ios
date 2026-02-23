import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/product.dart';

class ProductRepository {
  ProductRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<Product>> fetchProducts() async {
    final response = await _client.from(supabaseProductsTable).select();
    final rows = response as List<dynamic>;
    return rows
        .map((row) => Product.fromSupabase(row as Map<String, dynamic>))
        .toList();
  }
}

Map<String, List<Product>> groupProductsByBrand(List<Product> products) {
  final map = <String, List<Product>>{};
  for (final product in products) {
    map.putIfAbsent(product.brand, () => []).add(product);
  }
  return map;
}

List<String> extractBrands(List<Product> products) {
  final brands = groupProductsByBrand(products).keys.toList();
  brands.sort();
  return brands;
}
