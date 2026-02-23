import 'package:flutter/material.dart';

import '../models/pharmacy_availability.dart';
import '../models/pharmacy.dart';
import '../models/product.dart';
import '../services/availability_repository.dart';
import '../services/pharmacy_repository.dart';
import '../utils/time_format.dart';
import '../widgets/demo_banner.dart';
import '../widgets/theme_toggle_button.dart';

class ProductDetailScreen extends StatefulWidget {
  const ProductDetailScreen({
    super.key,
    required this.product,
  });

  final Product product;

  @override
  State<ProductDetailScreen> createState() => _ProductDetailScreenState();
}

class _ProductDetailScreenState extends State<ProductDetailScreen> {
  final AvailabilityRepository _availabilityRepository =
      AvailabilityRepository();
  final PharmacyRepository _pharmacyRepository = PharmacyRepository();
  final ScrollController _scrollController = ScrollController();
  List<PharmacyAvailability> _entries = [];
  List<Pharmacy> _pharmacies = [];
  ProductAvailabilitySummary? _summary;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadAvailability();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadAvailability() async {
    await Future.delayed(const Duration(milliseconds: 300));
    final pharmacies = await _pharmacyRepository.fetchAll();
    final productId = widget.product.id;
    if (productId == null) {
      if (!mounted) return;
      setState(() {
        _entries = [];
        _pharmacies = pharmacies;
        _summary = null;
        _loading = false;
      });
      return;
    }
    final entries =
        await _availabilityRepository.fetchForProduct(productId);
    final summaries =
        await _availabilityRepository.getProductSummaries(entries);
    if (!mounted) return;
    setState(() {
      _entries = entries;
      _pharmacies = pharmacies;
      _summary = summaries[widget.product.name];
      _loading = false;
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLargeText =
      MediaQuery.textScalerOf(context).scale(1.0) >= 1.3;
    final avgPrice =
        _summary?.priceStats?.average ?? widget.product.avgPrice;
    final priceStats = _summary?.priceStats;
    final hasWideRange = priceStats != null &&
        (priceStats.max - priceStats.min) / priceStats.average >= 0.25;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Détails du produit'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: ThemeToggleButton(),
          ),
        ],
      ),
      body: DemoBanner(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final isDesktop = constraints.maxWidth >= 900;
            final horizontalPadding = isDesktop ? 48.0 : 20.0;
            final titleStyle = isDesktop
                ? theme.textTheme.headlineMedium
                : theme.textTheme.headlineSmall;

            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 900),
                child: Scrollbar(
                  controller: _scrollController,
                  thumbVisibility: true,
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    padding: EdgeInsets.fromLTRB(
                      horizontalPadding,
                      24,
                      horizontalPadding,
                      32,
                    ),
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 800),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                        Text(
                          widget.product.name,
                          style: titleStyle?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                          maxLines: isLargeText ? 4 : 2,
                          overflow: isLargeText
                              ? TextOverflow.visible
                              : TextOverflow.ellipsis,
                        ),
                        const SizedBox(height: 16),
                        _DetailRow(
                          label: 'Marque',
                          value: widget.product.brand,
                        ),
                        const SizedBox(height: 12),
                        _DetailRow(
                          label: 'Catégorie',
                          value: widget.product.category,
                        ),
                        const SizedBox(height: 12),
                        _DetailRow(
                          label: 'Prix moyen',
                          value: '${avgPrice.toStringAsFixed(1)} TND',
                        ),
                        if (hasWideRange) ...[
                          const SizedBox(height: 8),
                          _DetailRow(
                            label: 'Plage de prix',
                            value:
                                '${priceStats.min.toStringAsFixed(1)} – ${priceStats.max.toStringAsFixed(1)} TND',
                          ),
                        ],
                        const SizedBox(height: 20),
                        Text(
                          'Disponibilité par pharmacie',
                          style: theme.textTheme.titleMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (_loading)
                          const Center(child: CircularProgressIndicator())
                        else if (_entries.isEmpty)
                          Text(
                            'No availability reported yet.',
                            style: theme.textTheme.bodyMedium?.copyWith(
                              color: theme.colorScheme.onSurfaceVariant,
                            ),
                          )
                        else
                          ListView.builder(
                            shrinkWrap: true,
                            physics: const NeverScrollableScrollPhysics(),
                            itemCount: _entries.length,
                            itemBuilder: (context, index) {
                              final entry = _entries[index];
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
                              return Padding(
                                padding: const EdgeInsets.only(bottom: 12),
                                child: Card(
                                  elevation: 0,
                                  color: theme.colorScheme.surface,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12),
                                    side: BorderSide(
                                      color: theme.colorScheme.outlineVariant,
                                    ),
                                  ),
                                  child: Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${pharmacy.name} — ${pharmacy.city}',
                                          style: theme.textTheme.titleSmall
                                              ?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: isLargeText ? 4 : 2,
                                          overflow: isLargeText
                                              ? TextOverflow.visible
                                              : TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 6),
                                        Wrap(
                                          spacing: 12,
                                          runSpacing: 6,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          children: [
                                            Text(
                                              entry.inStock
                                                  ? 'Disponible'
                                                  : 'Indisponible',
                                              style: theme.textTheme.bodyMedium
                                                  ?.copyWith(
                                                color: entry.inStock
                                                    ? theme.colorScheme.primary
                                                    : theme.colorScheme
                                                        .onSurfaceVariant,
                                              ),
                                            ),
                                            if (entry.price != null)
                                              Text(
                                                '${entry.price!.toStringAsFixed(1)} TND',
                                                style: theme.textTheme.bodyMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                          ],
                                        ),
                                        const SizedBox(height: 6),
                                        Text(
                                          'Dernière mise à jour: ${formatRelativeTime(entry.lastUpdated)}',
                                          style: theme.textTheme.bodySmall
                                              ?.copyWith(
                                            color: theme
                                                .colorScheme.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ),
                              );
                            },
                          ),
                        ],
                      ),
                    ),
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

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);

    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 120,
          child: Text(
            label,
            style: theme.textTheme.bodyMedium?.copyWith(
              color: theme.colorScheme.onSurfaceVariant,
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: theme.textTheme.titleSmall?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ],
    );
  }
}
