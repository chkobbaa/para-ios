import 'package:flutter/material.dart';

import '../models/product.dart';
import '../services/product_repository.dart';
import '../services/role_service.dart';
import 'drug_detail_screen.dart';
import 'role_gate.dart';

class ProductListScreenNew extends StatefulWidget {
  const ProductListScreenNew({super.key});

  @override
  State<ProductListScreenNew> createState() => _ProductListScreenNewState();
}

class _ProductListScreenNewState extends State<ProductListScreenNew> {
  final TextEditingController _searchController = TextEditingController();
  final ProductRepository _productRepository = ProductRepository();
  final ScrollController _scrollController = ScrollController();
  List<Product> _products = [];
  Map<String, List<Product>> _productsByBrand = {};
  List<String> _brands = [];
  String _query = '';
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadProducts();
    _searchController.addListener(() {
      setState(() => _query = _searchController.text);
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadProducts() async {
    setState(() => _loading = true);
    final products = await _productRepository.fetchProducts();
    if (!mounted) return;
    setState(() {
      _products = products;
      _productsByBrand = groupProductsByBrand(products);
      _brands = extractBrands(products);
      _loading = false;
    });
  }

  Future<void> _changeRole() async {
    await RoleService().clearRole();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RoleGate()),
      (route) => false,
    );
  }

  List<String> get _filteredBrands {
    final q = _query.trim().toLowerCase();
    final brands = _brands;

    if (q.isEmpty) return brands;

    return brands.where((brand) {
      final brandLower = brand.toLowerCase();
      if (brandLower.contains(q)) return true;

      // Also search in product names under this brand
      final products = _productsByBrand[brand] ?? [];
      return products.any((p) =>
          p.name.toLowerCase().contains(q) ||
          p.category.toLowerCase().contains(q) ||
          (p.manufacturer?.toLowerCase().contains(q) ?? false));
    }).toList();
  }

  void _openDrugDetail(String brand) {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => DrugDetailScreen(
          brandName: brand,
          allBrands: _brands,
          allProducts: _products,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final teal = theme.colorScheme.primary;
    final isLargeText =
      MediaQuery.textScalerOf(context).scale(1.0) >= 1.3;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A1628) : theme.colorScheme.surface,
      body: SafeArea(
        child: Column(
          children: [
            // App Bar / Header
            Container(
              color: teal,
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(
                children: [
                  // Top row with logo and actions
                  Row(
                    children: [
                      // Back button
                      IconButton(
                        icon: const Icon(Icons.arrow_back, color: Colors.white),
                        onPressed: _changeRole,
                        tooltip: 'Retour',
                      ),
                      // Logo
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            '💊',
                            style: TextStyle(fontSize: 20),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      // Search bar
                      Expanded(
                        child: Container(
                          height: 44,
                          decoration: BoxDecoration(
                            color: Colors.white.withValues(alpha: 0.15),
                            borderRadius: BorderRadius.circular(22),
                          ),
                          child: TextField(
                            controller: _searchController,
                            style: const TextStyle(color: Colors.white),
                            decoration: InputDecoration(
                              hintText: 'Rechercher un médicament...',
                              hintStyle: TextStyle(
                                color: Colors.white.withValues(alpha: 0.7),
                                fontSize: 14,
                              ),
                              prefixIcon: Icon(
                                Icons.search,
                                color: Colors.white.withValues(alpha: 0.7),
                              ),
                              suffixIcon: _query.isNotEmpty
                                  ? IconButton(
                                      icon: const Icon(
                                        Icons.close,
                                        color: Colors.white70,
                                        size: 20,
                                      ),
                                      onPressed: () {
                                        _searchController.clear();
                                      },
                                    )
                                  : null,
                              border: InputBorder.none,
                              contentPadding: const EdgeInsets.symmetric(
                                horizontal: 16,
                                vertical: 12,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),

            // Content
            Expanded(
              child: _loading
                  ? const Center(child: CircularProgressIndicator())
                  : _filteredBrands.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.search_off,
                                size: 64,
                                color: isDark
                                    ? Colors.white24
                                    : theme.colorScheme.outline,
                              ),
                              const SizedBox(height: 16),
                              Text(
                                'Aucun résultat pour "$_query"',
                                style: TextStyle(
                                  color: isDark
                                      ? Colors.white54
                                      : theme.colorScheme.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ),
                        )
                      : Scrollbar(
                          controller: _scrollController,
                          thumbVisibility: true,
                          child: ListView.builder(
                            controller: _scrollController,
                            padding:
                                const EdgeInsets.symmetric(vertical: 8),
                            itemCount: _filteredBrands.length,
                            itemBuilder: (context, index) {
                              final brand = _filteredBrands[index];
                              final products =
                                  _productsByBrand[brand] ?? [];
                              final productCount = products.length;
                              final categories = products
                                  .map((p) => p.category)
                                  .toSet()
                                  .join(', ');
                              final minPrice = products
                                  .map((p) => p.avgPrice)
                                  .reduce((a, b) => a < b ? a : b);
                              final maxPrice = products
                                  .map((p) => p.avgPrice)
                                  .reduce((a, b) => a > b ? a : b);

                              return _DrugListItem(
                                brand: brand,
                                productCount: productCount,
                                categories: categories,
                                minPrice: minPrice,
                                maxPrice: maxPrice,
                                isLargeText: isLargeText,
                                onTap: () => _openDrugDetail(brand),
                              );
                            },
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _DrugListItem extends StatelessWidget {
  final String brand;
  final int productCount;
  final String categories;
  final double minPrice;
  final double maxPrice;
  final bool isLargeText;
  final VoidCallback onTap;

  const _DrugListItem({
    required this.brand,
    required this.productCount,
    required this.categories,
    required this.minPrice,
    required this.maxPrice,
    required this.isLargeText,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final teal = theme.colorScheme.primary;
    final pink = theme.colorScheme.secondary;

    return InkWell(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF152238) : theme.colorScheme.surfaceContainerLow,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: isDark ? const Color(0xFF2A3A50) : theme.colorScheme.outlineVariant,
          ),
        ),
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 10,
                height: 10,
                margin: const EdgeInsets.only(right: 12, top: 6),
                decoration: BoxDecoration(
                  color: teal,
                  shape: BoxShape.circle,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      brand,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: teal,
                      ),
                      maxLines: isLargeText ? 3 : 1,
                      overflow:
                          isLargeText ? TextOverflow.visible : TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      categories,
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark
                            ? Colors.white60
                            : theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: isLargeText ? 3 : 1,
                      overflow:
                          isLargeText ? TextOverflow.visible : TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        Container(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF253550)
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '$productCount produits',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? Colors.white70
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                        Container(
                          padding:
                              const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: isDark
                                ? const Color(0xFF253550)
                                : theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            '${minPrice.toStringAsFixed(2)} - ${maxPrice.toStringAsFixed(2)} TND',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w500,
                              color: isDark
                                  ? Colors.white70
                                  : theme.colorScheme.onSurface,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.chevron_right,
                color: pink,
                size: 28,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
