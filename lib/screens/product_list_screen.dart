import 'dart:math';

import 'package:flutter/material.dart';

import '../models/pharmacy.dart';
import '../models/pharmacy_availability.dart';
import '../models/product.dart';
import '../services/availability_repository.dart';
import '../services/pharmacy_repository.dart';
import '../services/product_repository.dart';
import '../services/role_service.dart';
import '../widgets/demo_banner.dart';
import '../widgets/theme_toggle_button.dart';
import 'role_gate.dart';

class ProductListScreen extends StatefulWidget {
  const ProductListScreen({super.key});

  @override
  State<ProductListScreen> createState() => _ProductListScreenState();
}

class _ProductListScreenState extends State<ProductListScreen> {
  final TextEditingController _searchController = TextEditingController();
    final AvailabilityRepository _availabilityRepository =
      AvailabilityRepository();
  final ProductRepository _productRepository = ProductRepository();
  final PharmacyRepository _pharmacyRepository = PharmacyRepository();
  final ScrollController _scrollController = ScrollController();
  String _query = '';
  List<Product> _products = [];
  List<Pharmacy> _pharmacies = [];
  Map<String, ProductAvailabilitySummary> _summaryByProduct = {};
  Map<String, List<PharmacyAvailability>> _entriesByProduct = {};
  Map<String, double> _nearestDistanceByProduct = {};
  Map<String, String> _nearestLabelByProduct = {};
  Map<String, DateTime> _lastUpdatedByProduct = {};
  SortOption _sortOption = SortOption.nearest;
  String _selectedCity = 'Tunis';
  final Set<String> _activeFilters = {};
  bool _loading = true;

  Future<void> _changeRole() async {
    await RoleService().clearRole();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RoleGate()),
      (route) => false,
    );
  }

  @override
  void initState() {
    super.initState();
    _loadData();
    _searchController.addListener(() {
      // Update the query as the user types for real-time filtering.
      setState(() => _query = _searchController.text);
    });
  }

  Future<void> _loadData() async {
    await Future.delayed(const Duration(milliseconds: 350));
    final products = await _productRepository.fetchProducts();
    final pharmacies = await _pharmacyRepository.fetchAll();
    final entries = await _availabilityRepository.fetchAll();
    final summaries =
        await _availabilityRepository.getProductSummaries(entries);
    if (!mounted) return;
    final entriesByProduct = <String, List<PharmacyAvailability>>{};
    final lastUpdated = <String, DateTime>{};

    for (final entry in entries) {
      entriesByProduct
          .putIfAbsent(entry.productName, () => [])
          .add(entry);
      final previous = lastUpdated[entry.productName];
      if (previous == null || entry.lastUpdated.isAfter(previous)) {
        lastUpdated[entry.productName] = entry.lastUpdated;
      }
    }

    setState(() {
      _products = products;
      _pharmacies = pharmacies;
      _summaryByProduct = summaries;
      _entriesByProduct = entriesByProduct;
      _lastUpdatedByProduct = lastUpdated;
      _loading = false;
    });
    _recalculateNearest();
  }

  void _recalculateNearest() {
    if (_products.isEmpty) {
      if (!mounted) return;
      setState(() {
        _nearestDistanceByProduct = {};
        _nearestLabelByProduct = {};
      });
      return;
    }

    final origin = _cityCoordinates[_selectedCity] ??
        _cityCoordinates.values.first;
    final Map<String, double> distances = {};
    final Map<String, String> labels = {};

    for (final product in _products) {
      final entries = _entriesByProduct[product.name] ?? [];
      double? bestDistance;
      Pharmacy? bestPharmacy;

      for (final entry in entries) {
        final pharmacy = _pharmacies.firstWhere(
          (p) => p.name == entry.pharmacyName,
          orElse: () => const Pharmacy(
            name: '—',
            city: '',
            address: '',
            latitude: 0,
            longitude: 0,
          ),
        );
        final distance = _distanceKm(
          origin.latitude,
          origin.longitude,
          pharmacy.latitude,
          pharmacy.longitude,
        );
        if (bestDistance == null || distance < bestDistance) {
          bestDistance = distance;
          bestPharmacy = pharmacy;
        }
      }

      if (bestDistance != null && bestPharmacy != null) {
        distances[product.name] = bestDistance;
        labels[product.name] =
            '${bestDistance.toStringAsFixed(1)} km · ${bestPharmacy.city}';
      }
    }

    if (!mounted) return;
    setState(() {
      _nearestDistanceByProduct = distances;
      _nearestLabelByProduct = labels;
    });
  }

  Future<void> _openFiltersSheet() async {
    if (!mounted) return;
    await showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: StatefulBuilder(
            builder: (context, setModalState) {
              return ListView(
                shrinkWrap: true,
                children: [
                  Text(
                    'Filtres & tri',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    initialValue: _selectedCity,
                    items: _cityCoordinates.keys
                        .map(
                          (city) => DropdownMenuItem(
                            value: city,
                            child: Text(city),
                          ),
                        )
                        .toList(),
                    onChanged: (value) {
                      if (value == null) return;
                      setModalState(() => _selectedCity = value);
                      setState(() => _selectedCity = value);
                      _recalculateNearest();
                    },
                    decoration: InputDecoration(
                      labelText: 'Votre ville',
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<SortOption>(
                    initialValue: _sortOption,
                    onChanged: (value) {
                      if (value == null) return;
                      setModalState(() => _sortOption = value);
                      setState(() => _sortOption = value);
                    },
                    items: SortOption.values
                        .map(
                          (option) => DropdownMenuItem(
                            value: option,
                            child: Text(_sortLabels[option]!),
                          ),
                        )
                        .toList(),
                    decoration: InputDecoration(
                      labelText: 'Tri',
                      filled: true,
                      fillColor: theme.colorScheme.surfaceContainerHighest,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Filtres rapides',
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.onSurfaceVariant,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: _quickFilters.map((label) {
                      final selected = _activeFilters.contains(label);
                      return FilterChip(
                        label: Text(label),
                        selected: selected,
                        onSelected: (value) {
                          setModalState(() {
                            if (value) {
                              _activeFilters.add(label);
                            } else {
                              _activeFilters.remove(label);
                            }
                          });
                          setState(() {
                            if (value) {
                              _activeFilters.add(label);
                            } else {
                              _activeFilters.remove(label);
                            }
                          });
                        },
                      );
                    }).toList(),
                  ),
                ],
              );
            },
          ),
        );
      },
    );
  }

  Future<void> _showProductSheet(Product product) async {
    final productId = product.id;
    final entries = productId == null
        ? (_entriesByProduct[product.name] ?? [])
        : await _availabilityRepository.fetchForProduct(productId);
    final summary = _summaryByProduct[product.name];
    final priceStats = summary?.priceStats;
    final minPrice = priceStats?.min;
    final sorted = List<PharmacyAvailability>.from(entries)
      ..sort((a, b) {
        final priceA = a.price ?? double.infinity;
        final priceB = b.price ?? double.infinity;
        final priceCompare = priceA.compareTo(priceB);
        if (priceCompare != 0) return priceCompare;
        return b.lastUpdated.compareTo(a.lastUpdated);
      });

    if (!mounted) return;

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (context) {
        final theme = Theme.of(context);
        final hasRange = priceStats != null;

        return SafeArea(
          child: DraggableScrollableSheet(
            expand: false,
            minChildSize: 0.4,
            initialChildSize: 0.75,
            maxChildSize: 0.95,
            builder: (context, scrollController) {
              return Padding(
                padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
                child: ListView(
                  controller: scrollController,
                  children: [
                    Text(
                      product.name,
                      style: theme.textTheme.titleLarge?.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      product.category,
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 12),
                    if (hasRange)
                      Text(
                        'Min–Max price: ${priceStats.min.toStringAsFixed(1)} – ${priceStats.max.toStringAsFixed(1)} TND',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      )
                    else
                      Text(
                        'No pharmacy reported this product yet.',
                        style: theme.textTheme.bodyMedium?.copyWith(
                          color: theme.colorScheme.onSurfaceVariant,
                        ),
                      ),
                    if (sorted.isNotEmpty) ...[
                      const SizedBox(height: 12),
                      Text(
                        'Pharmacies',
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                      ListView.builder(
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemCount: sorted.length,
                        itemBuilder: (context, index) {
                          final entry = sorted[index];
                          final pharmacy = _pharmacies.firstWhere(
                            (p) => p.name == entry.pharmacyName,
                            orElse: () => const Pharmacy(
                              name: '—',
                              city: '',
                              address: '',
                              latitude: 0,
                              longitude: 0,
                            ),
                          );
                          final distance = _distanceKm(
                            (_cityCoordinates[_selectedCity] ??
                                    _cityCoordinates.values.first)
                                .latitude,
                            (_cityCoordinates[_selectedCity] ??
                                    _cityCoordinates.values.first)
                                .longitude,
                            pharmacy.latitude,
                            pharmacy.longitude,
                          );
                          final isBest =
                              minPrice != null && entry.price == minPrice;
                          final isOverpriced = minPrice != null &&
                              entry.price != null &&
                              entry.price! > minPrice * 1.2;

                          final priceColor = isBest
                              ? Colors.green.shade700
                              : isOverpriced
                                  ? theme.colorScheme.onSurfaceVariant
                                  : theme.colorScheme.onSurface;

                          return Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        '${pharmacy.name} — ${pharmacy.city}',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                        ),
                                        maxLines: 2,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    if (entry.price != null)
                                      Text(
                                        '${entry.price!.toStringAsFixed(1)} TND',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          fontWeight: FontWeight.w600,
                                          color: priceColor,
                                        ),
                                      )
                                    else
                                      Text(
                                        '—',
                                        style: theme.textTheme.bodyMedium
                                            ?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                  ],
                                ),
                                const SizedBox(height: 6),
                                Padding(
                                  padding: const EdgeInsets.only(left: 12),
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        '${distance.toStringAsFixed(1)} km · ${pharmacy.city}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 2),
                                      Text(
                                        'Dernière mise à jour: ${_formatRelative(entry.lastUpdated)}',
                                        style: theme.textTheme.bodySmall
                                            ?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(height: 10),
                                Divider(
                                  height: 1,
                                  color: theme.colorScheme.outlineVariant,
                                ),
                              ],
                            ),
                          );
                        },
                      ),
                    ],
                  ],
                ),
              );
            },
          ),
        );
      },
    );
  }

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  List<Product> get _filteredProducts {
    final q = _query.trim().toLowerCase();
    if (q.isEmpty) return _products;

    return _products.where((product) {
      final name = product.name.toLowerCase();
      final brand = product.brand.toLowerCase();
      final category = product.category.toLowerCase();
      return name.contains(q) || brand.contains(q) || category.contains(q);
    }).toList();
  }

  List<Product> get _filteredAndSortedProducts {
    final filtered = _applyQuickFilters(_filteredProducts);
    final sorted = List<Product>.from(filtered);

    sorted.sort((a, b) {
      switch (_sortOption) {
        case SortOption.nearest:
          final aDist = _nearestDistanceByProduct[a.name];
          final bDist = _nearestDistanceByProduct[b.name];
          return _compareNullable(aDist, bDist);
        case SortOption.lowestPrice:
          final aMin = _summaryByProduct[a.name]?.priceStats?.min;
          final bMin = _summaryByProduct[b.name]?.priceStats?.min;
          return _compareNullable(aMin, bMin);
        case SortOption.highestPrice:
          final aMax = _summaryByProduct[a.name]?.priceStats?.max;
          final bMax = _summaryByProduct[b.name]?.priceStats?.max;
          return _compareNullable(bMax, aMax);
        case SortOption.name:
          return a.name.compareTo(b.name);
        case SortOption.lastUpdated:
          final aUpdated = _lastUpdatedByProduct[a.name];
          final bUpdated = _lastUpdatedByProduct[b.name];
          return _compareNullable(bUpdated, aUpdated);
        case SortOption.pharmacyCount:
          final aCount = _summaryByProduct[a.name]?.pharmacyCount;
          final bCount = _summaryByProduct[b.name]?.pharmacyCount;
          return _compareNullable(bCount, aCount);
      }
    });

    return sorted;
  }

  List<Product> _applyQuickFilters(List<Product> products) {
    if (_activeFilters.isEmpty) return products;

    return products.where((product) {
      final matchesVitamins = product.category.contains('Vitamines');
      final matchesMinerals = product.category.contains('Minéraux');
      final matchesPara = product.category.contains('Dermocosmétique');
      final matchesPopular = _popularProducts.contains(product.name);

      return (_activeFilters.contains('Vitamines') && matchesVitamins) ||
          (_activeFilters.contains('Minéraux') && matchesMinerals) ||
          (_activeFilters.contains('Parapharmacie') && matchesPara) ||
          (_activeFilters.contains('Populaires') && matchesPopular);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLargeText =
      MediaQuery.textScalerOf(context).scale(1.0) >= 1.3;

    return Scaffold(
      appBar: AppBar(
        title: const Text('MedFinder'),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: ThemeToggleButton(),
          ),
          IconButton(
            onPressed: _changeRole,
            icon: const Icon(Icons.manage_accounts_outlined),
            tooltip: 'Changer de rôle',
          ),
        ],
      ),
      body: DemoBanner(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 900;
            final horizontalPadding = isDesktop ? 32.0 : 16.0;
            final cardPadding = isDesktop ? 20.0 : 14.0;
            final titleStyle = isDesktop
                ? theme.textTheme.titleLarge
                : theme.textTheme.titleMedium;

            final products = _filteredAndSortedProducts;
            final showEmpty = !_loading && products.isEmpty;
            final loadingCount = 3;
            final totalCount = 1 +
                (_loading
                    ? loadingCount
                    : products.length + (showEmpty ? 1 : 0));

            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  child: ListView.builder(
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      16,
                      horizontalPadding,
                      24,
                    ),
                    itemCount: totalCount,
                    itemBuilder: (context, index) {
                      if (index == 0) {
                        return _HeaderSection(
                          searchController: _searchController,
                          selectedCity: _selectedCity,
                          onCityChanged: (value) {
                            setState(() => _selectedCity = value);
                            _recalculateNearest();
                          },
                          sortOption: _sortOption,
                          onSortChanged: (value) {
                            setState(() => _sortOption = value);
                          },
                          activeFilters: _activeFilters,
                          onFilterToggled: (label, value) {
                            setState(() {
                              if (value) {
                                _activeFilters.add(label);
                              } else {
                                _activeFilters.remove(label);
                              }
                            });
                          },
                          onOpenFilters: _openFiltersSheet,
                        );
                      }

                      if (_loading) {
                        return Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _LoadingCard(padding: cardPadding),
                        );
                      }

                      final productIndex = index - 1;
                      if (productIndex < products.length) {
                        final product = products[productIndex];
                        final summary = _summaryByProduct[product.name];
                        final priceStats = summary?.priceStats;
                        final avgPrice =
                            priceStats?.average ?? product.avgPrice;
                        final minPrice = priceStats?.min;
                        final maxPrice = priceStats?.max;
                        final bestLabel = null;
                        final nearestLabel =
                            _nearestLabelByProduct[product.name];
                        final isLast = productIndex == products.length - 1;

                        return Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.only(bottom: 6),
                              child: _ProductCard(
                                product: product,
                                titleStyle: titleStyle,
                                summary: summary,
                                avgPrice: avgPrice,
                                minPrice: minPrice,
                                maxPrice: maxPrice,
                                bestLabel: bestLabel,
                                nearestLabel: nearestLabel,
                                cardPadding: cardPadding,
                                isLargeText: isLargeText,
                                onTap: () => _showProductSheet(product),
                              ),
                            ),
                            if (!isLast)
                              Divider(
                                height: 12,
                                color: theme.colorScheme.outlineVariant,
                              ),
                          ],
                        );
                      }

                      return Padding(
                        padding: const EdgeInsets.only(top: 24),
                        child: Text(
                          'Aucun produit trouvé. Encouragez les pharmacies à signaler leurs disponibilités.',
                          textAlign: TextAlign.center,
                          style: theme.textTheme.bodyMedium?.copyWith(
                            color: theme.colorScheme.onSurfaceVariant,
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

enum SortOption {
  nearest,
  lowestPrice,
  highestPrice,
  name,
  lastUpdated,
  pharmacyCount,
}

const Map<SortOption, String> _sortLabels = {
  SortOption.nearest: 'Nearest pharmacy',
  SortOption.lowestPrice: 'Lowest price',
  SortOption.highestPrice: 'Highest price',
  SortOption.name: 'Product name (A–Z)',
  SortOption.lastUpdated: 'Last updated',
  SortOption.pharmacyCount: 'Pharmacy count',
};

const List<String> _quickFilters = [
  'Vitamines',
  'Minéraux',
  'Parapharmacie',
  'Populaires',
];

const Set<String> _popularProducts = {
  'Vitamine D3 2000 UI',
  'Omega 3 – Huile de Poisson',
  'Doliprane 1000 mg',
  'Crème Hydratante Visage',
};

final Map<String, _CityCoordinate> _cityCoordinates = {
  'Tunis': const _CityCoordinate(36.8445, 10.2513),
  'Ariana': const _CityCoordinate(36.8625, 10.1942),
  'Sousse': const _CityCoordinate(35.8265, 10.6369),
  'Sfax': const _CityCoordinate(34.7406, 10.7603),
  'Nabeul': const _CityCoordinate(36.4561, 10.7364),
};

class _CityCoordinate {
  const _CityCoordinate(this.latitude, this.longitude);

  final double latitude;
  final double longitude;
}

double _distanceKm(
  double lat1,
  double lon1,
  double lat2,
  double lon2,
) {
  const earthRadius = 6371.0;
  final dLat = _degToRad(lat2 - lat1);
  final dLon = _degToRad(lon2 - lon1);
  final a =
      sin(dLat / 2) * sin(dLat / 2) +
          cos(_degToRad(lat1)) *
              cos(_degToRad(lat2)) *
              sin(dLon / 2) *
              sin(dLon / 2);
  final c = 2 * atan2(sqrt(a), sqrt(1 - a));
  return earthRadius * c;
}

double _degToRad(double value) => value * (pi / 180);

int _compareNullable<T extends Comparable<T>>(T? a, T? b) {
  if (a == null && b == null) return 0;
  if (a == null) return 1;
  if (b == null) return -1;
  return a.compareTo(b);
}

String _formatRelative(DateTime date) {
  final diff = DateTime.now().difference(date);
  if (diff.inMinutes < 60) {
    final minutes = diff.inMinutes.clamp(1, 59);
    return 'il y a $minutes min';
  }
  if (diff.inHours < 24) {
    final hours = diff.inHours.clamp(1, 23);
    return 'il y a $hours h';
  }
  final days = diff.inDays.clamp(1, 7);
  return 'il y a $days j';
}

class _LoadingCard extends StatelessWidget {
  const _LoadingCard({required this.padding});

  final double padding;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Card(
      elevation: 0,
      color: theme.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(
          color: theme.colorScheme.outlineVariant,
        ),
      ),
      child: Padding(
        padding: EdgeInsets.all(padding),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              height: 16,
              width: 220,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            const SizedBox(height: 8),
            Container(
              height: 12,
              width: 140,
              decoration: BoxDecoration(
                color: theme.colorScheme.surfaceContainerHighest,
                borderRadius: BorderRadius.circular(8),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeaderSection extends StatelessWidget {
  const _HeaderSection({
    required this.searchController,
    required this.selectedCity,
    required this.onCityChanged,
    required this.sortOption,
    required this.onSortChanged,
    required this.activeFilters,
    required this.onFilterToggled,
    required this.onOpenFilters,
  });

  final TextEditingController searchController;
  final String selectedCity;
  final ValueChanged<String> onCityChanged;
  final SortOption sortOption;
  final ValueChanged<SortOption> onSortChanged;
  final Set<String> activeFilters;
  final void Function(String label, bool value) onFilterToggled;
  final VoidCallback onOpenFilters;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return LayoutBuilder(
      builder: (context, constraints) {
        final isNarrow = constraints.maxWidth < 520;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: searchController,
              decoration: InputDecoration(
                hintText: 'Rechercher par nom, marque ou catégorie',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: theme.colorScheme.surfaceContainerHighest,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Comparez prix & disponibilité.',
              style: theme.textTheme.bodySmall?.copyWith(
                color: theme.colorScheme.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: 8),
            if (isNarrow) ...[
              Row(
                children: [
                  Expanded(
                    child: Text(
                      '$selectedCity · ${_sortLabels[sortOption]}',
                      style: theme.textTheme.bodySmall?.copyWith(
                        color: theme.colorScheme.onSurfaceVariant,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton(
                    onPressed: onOpenFilters,
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.tune, size: 18),
                        SizedBox(width: 6),
                        Text('Filtres'),
                      ],
                    ),
                  ),
                ],
              ),
            ] else
              Row(
                children: [
                  Expanded(
                    child: DropdownButtonFormField<String>(
                      initialValue: selectedCity,
                      items: _cityCoordinates.keys
                          .map(
                            (city) => DropdownMenuItem(
                              value: city,
                              child: Text(
                                city,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      onChanged: (value) {
                        if (value == null) return;
                        onCityChanged(value);
                      },
                      decoration: InputDecoration(
                        labelText: 'Votre ville',
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: DropdownButtonFormField<SortOption>(
                      initialValue: sortOption,
                      onChanged: (value) {
                        if (value == null) return;
                        onSortChanged(value);
                      },
                      items: SortOption.values
                          .map(
                            (option) => DropdownMenuItem(
                              value: option,
                              child: Text(
                                _sortLabels[option]!,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          )
                          .toList(),
                      decoration: InputDecoration(
                        labelText: 'Tri',
                        filled: true,
                        fillColor: theme.colorScheme.surfaceContainerHighest,
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide.none,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            const SizedBox(height: 12),
            SizedBox(
              height: 40,
              child: ListView.builder(
                scrollDirection: Axis.horizontal,
                itemCount: _quickFilters.length + 1,
                itemBuilder: (context, index) {
                  if (index == _quickFilters.length) {
                    return Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: ActionChip(
                        label: const Text('Plus'),
                        onPressed: onOpenFilters,
                      ),
                    );
                  }
                  final label = _quickFilters[index];
                  final selected = activeFilters.contains(label);
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(label),
                      selected: selected,
                      onSelected: (value) => onFilterToggled(label, value),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: 16),
          ],
        );
      },
    );
  }
}

class _ProductCard extends StatelessWidget {
  const _ProductCard({
    required this.product,
    required this.titleStyle,
    required this.summary,
    required this.avgPrice,
    required this.minPrice,
    required this.maxPrice,
    required this.bestLabel,
    required this.nearestLabel,
    required this.cardPadding,
    required this.isLargeText,
    required this.onTap,
  });

  final Product product;
  final TextStyle? titleStyle;
  final ProductAvailabilitySummary? summary;
  final double avgPrice;
  final double? minPrice;
  final double? maxPrice;
  final String? bestLabel;
  final String? nearestLabel;
  final double cardPadding;
  final bool isLargeText;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final secondaryColor =
      theme.colorScheme.onSurfaceVariant.withValues(alpha: 0.9);

    return Material(
      color: theme.colorScheme.surfaceContainerLow,
      borderRadius: BorderRadius.circular(12),
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.all(cardPadding),
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Price box widget - centered text, clearer min/max labels
              final priceBox = Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                decoration: BoxDecoration(
                  color: theme.colorScheme.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Text(
                      '${avgPrice.toStringAsFixed(1)} TND',
                      style: theme.textTheme.titleSmall?.copyWith(
                        fontWeight: FontWeight.w700,
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Prix moyen',
                      style: theme.textTheme.labelSmall?.copyWith(
                        color: theme.colorScheme.onPrimaryContainer,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    if (minPrice != null && maxPrice != null) ...[
                      const SizedBox(height: 6),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Min ',
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                          Text(
                            minPrice!.toStringAsFixed(1),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.green.shade600,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Text(
                            'Max ',
                            style: theme.textTheme.labelSmall?.copyWith(
                                color: theme.colorScheme.onPrimaryContainer
                                  .withValues(alpha: 0.7),
                            ),
                          ),
                          Text(
                            maxPrice!.toStringAsFixed(1),
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: Colors.red.shade400,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ],
                ),
              );

              final detailsColumn = Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    product.name,
                    style: titleStyle?.copyWith(
                      fontWeight: FontWeight.w600,
                    ),
                    maxLines: isLargeText ? 4 : 2,
                    overflow:
                        isLargeText ? TextOverflow.visible : TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Text(
                    product.brand,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: secondaryColor,
                    ),
                    maxLines: isLargeText ? 3 : 1,
                    overflow:
                        isLargeText ? TextOverflow.visible : TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 4),
                  Text(
                    product.category,
                    style: theme.textTheme.labelSmall?.copyWith(
                      color: secondaryColor,
                    ),
                    maxLines: isLargeText ? 3 : 1,
                    overflow:
                        isLargeText ? TextOverflow.visible : TextOverflow.ellipsis,
                  ),
                  const SizedBox(height: 6),
                  Wrap(
                    spacing: 6,
                    runSpacing: 4,
                    children: [
                      if ((summary?.pharmacyCount ?? 0) > 0)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(Icons.local_pharmacy, size: 14),
                              const SizedBox(width: 4),
                              Text(
                                '${summary!.pharmacyCount} pharmacies',
                                style: theme.textTheme.labelSmall?.copyWith(
                                  color: secondaryColor,
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        Text(
                          'Aucune disponibilité signalée',
                          style: theme.textTheme.labelSmall?.copyWith(
                            color: secondaryColor,
                          ),
                        ),
                      if (nearestLabel != null)
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: theme.colorScheme.surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            nearestLabel!,
                            style: theme.textTheme.labelSmall?.copyWith(
                              color: secondaryColor,
                            ),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                  ),
                ],
              );

              // Use intrinsic width to check if row layout fits
              // Narrow threshold: not enough space for details + price side by side
              final isNarrow = constraints.maxWidth < 340;
              final useColumnLayout = isNarrow || isLargeText;

              if (useColumnLayout) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    detailsColumn,
                    const SizedBox(height: 10),
                    Center(child: priceBox),
                  ],
                );
              }

              // Wide layout: details on left, price on right (vertically centered)
              return Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  Expanded(child: detailsColumn),
                  const SizedBox(width: 12),
                  priceBox,
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}
