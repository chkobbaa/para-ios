import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../models/pharmacy.dart';
import '../models/pharmacy_availability.dart';
import '../models/product.dart';
import '../services/availability_repository.dart';
import '../services/pharmacy_repository.dart';
import '../services/product_repository.dart';
import '../services/role_service.dart';
import '../utils/time_format.dart';
import '../widgets/demo_banner.dart';
import '../widgets/theme_toggle_button.dart';
import 'role_gate.dart';

class PharmacyAvailabilityScreen extends StatefulWidget {
  const PharmacyAvailabilityScreen({super.key});

  @override
  State<PharmacyAvailabilityScreen> createState() =>
      _PharmacyAvailabilityScreenState();
}

class _PharmacyAvailabilityScreenState
    extends State<PharmacyAvailabilityScreen> {
  final AvailabilityRepository _availabilityRepository =
      AvailabilityRepository();
  final ProductRepository _productRepository = ProductRepository();
  final PharmacyRepository _pharmacyRepository = PharmacyRepository();
  final ScrollController _scrollController = ScrollController();
  List<Product> _products = [];
  Pharmacy? _currentPharmacy;
  final Map<String, TextEditingController> _priceControllers = {};
  final Map<String, PharmacyAvailability> _availabilityByProduct = {};
  final TextEditingController _searchController = TextEditingController();
  bool _loading = true;
  String _selectedPharmacy = '';
  String _query = '';
  String? _errorMessage;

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
      setState(() => _query = _searchController.text);
    });
  }

  @override
  void dispose() {
    for (final controller in _priceControllers.values) {
      controller.dispose();
    }
    _scrollController.dispose();
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    await Future.delayed(const Duration(milliseconds: 350));
    final user = Supabase.instance.client.auth.currentUser;
    if (user == null) {
      if (!mounted) return;
      setState(() {
        _errorMessage = 'Veuillez vous connecter.';
        _loading = false;
      });
      return;
    }

    final products = await _productRepository.fetchProducts();
    final current = await _pharmacyRepository.fetchForUser(user.id);
    if (!mounted) return;

    if (current == null) {
      setState(() {
        _errorMessage = 'Aucun profil pharmacie associé à ce compte.';
        _loading = false;
      });
      return;
    }

    final pharmacyId = current.id;
    if (pharmacyId == null) {
      setState(() {
        _errorMessage = 'Profil pharmacie incomplet (id manquant).';
        _loading = false;
      });
      return;
    }

    final entries = await _availabilityRepository.fetchForPharmacy(pharmacyId);
    if (!mounted) return;
    setState(() {
      _products = products;
      _currentPharmacy = current;
      _selectedPharmacy = current.name;
      _errorMessage = null;
      _availabilityByProduct
        ..clear()
        ..addEntries(entries.map((entry) =>
            MapEntry(entry.productName, entry)));
      _loading = false;
    });
  }

  TextEditingController _priceControllerFor(Product product) {
    final existing = _availabilityByProduct[product.name]?.price;
    return _priceControllers.putIfAbsent(
      product.name,
      () => TextEditingController(
        text: existing == null ? '' : existing.toStringAsFixed(1),
      ),
    );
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

  Future<void> _signOut() async {
    await Supabase.instance.client.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RoleGate()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isLargeText =
      MediaQuery.textScalerOf(context).scale(1.0) >= 1.3;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _changeRole,
          tooltip: 'Retour',
        ),
        title: const Text('Disponibilité'),
        actions: [
          const Padding(
            padding: EdgeInsets.only(right: 8),
            child: ThemeToggleButton(),
          ),
          PopupMenuButton<String>(
            onSelected: (value) {
              if (value == 'logout') {
                _signOut();
              }
            },
            itemBuilder: (context) => const [
              PopupMenuItem(
                value: 'logout',
                child: Text('Se déconnecter'),
              ),
            ],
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

            return Align(
              alignment: Alignment.topCenter,
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 980),
                child: _loading
                    ? ListView.builder(
                        controller: _scrollController,
                        padding: EdgeInsets.fromLTRB(
                          horizontalPadding,
                          16,
                          horizontalPadding,
                          24,
                        ),
                        itemCount: 3,
                        itemBuilder: (context, index) => Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: _LoadingCard(padding: cardPadding),
                        ),
                      )
                    : _errorMessage != null
                        ? Center(
                            child: Padding(
                              padding: const EdgeInsets.all(24),
                              child: Text(
                                _errorMessage!,
                                style: theme.textTheme.bodyMedium?.copyWith(
                                  color: theme.colorScheme.error,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          )
                        : Scrollbar(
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
                              itemCount: _filteredProducts.length + 1,
                              itemBuilder: (context, index) {
                                if (index == 0) {
                                  return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.stretch,
                                    children: [
                                      Text(
                                        'Mettez à jour la disponibilité pour renforcer la visibilité.',
                                        style:
                                            theme.textTheme.bodySmall?.copyWith(
                                          color: theme
                                              .colorScheme.onSurfaceVariant,
                                        ),
                                      ),
                                      const SizedBox(height: 12),
                                      if (_currentPharmacy != null)
                                        Text(
                                          '${_currentPharmacy!.name} — ${_currentPharmacy!.city}',
                                          style: titleStyle?.copyWith(
                                            fontWeight: FontWeight.w600,
                                          ),
                                          maxLines: isLargeText ? 3 : 1,
                                          overflow: isLargeText
                                              ? TextOverflow.visible
                                              : TextOverflow.ellipsis,
                                        ),
                                      const SizedBox(height: 12),
                                      TextField(
                                        controller: _searchController,
                                        decoration: InputDecoration(
                                            hintText:
                                              'Rechercher par nom, marque ou catégorie',
                                          prefixIcon: const Icon(Icons.search),
                                          filled: true,
                                          fillColor: theme.colorScheme
                                              .surfaceContainerHighest,
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(12),
                                            borderSide: BorderSide.none,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(height: 16),
                                    ],
                                  );
                                }

                                final product =
                                    _filteredProducts[index - 1];
                                final entry =
                                    _availabilityByProduct[product.name];
                                final isAvailable =
                                    entry?.inStock ?? false;
                                final lastUpdated = entry?.lastUpdated;

                                return Padding(
                                  padding:
                                      const EdgeInsets.only(bottom: 12),
                                  child: Card(
                                    elevation: 0,
                                    color: theme.colorScheme.surface,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12),
                                      side: BorderSide(
                                        color: theme
                                            .colorScheme.outlineVariant,
                                      ),
                                    ),
                                    child: Padding(
                                      padding: EdgeInsets.all(cardPadding),
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            product.name,
                                            style: titleStyle?.copyWith(
                                              fontWeight: FontWeight.w600,
                                            ),
                                            maxLines: isLargeText ? 4 : 2,
                                            overflow: isLargeText
                                                ? TextOverflow.visible
                                                : TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            '${product.brand} • ${product.category}',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                            maxLines: isLargeText ? 3 : 1,
                                            overflow: isLargeText
                                                ? TextOverflow.visible
                                                : TextOverflow.ellipsis,
                                          ),
                                          const SizedBox(height: 12),
                                          Wrap(
                                            spacing: 12,
                                            runSpacing: 8,
                                            crossAxisAlignment:
                                                WrapCrossAlignment.center,
                                            children: [
                                              Text(
                                                isAvailable
                                                    ? 'En stock'
                                                    : 'Hors stock',
                                                style: theme
                                                    .textTheme.bodyMedium
                                                    ?.copyWith(
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                              Switch(
                                                value: isAvailable,
                                                onChanged: _selectedPharmacy
                                                        .isEmpty
                                                    ? null
                                                    : (value) async {
                                                    final pharmacyId =
                                                      _currentPharmacy
                                                        ?.id;
                                                    final productId =
                                                      product.id;
                                                    if (pharmacyId ==
                                                        null ||
                                                      productId ==
                                                        null) {
                                                      return;
                                                    }
                                                    await _availabilityRepository
                                                      .upsertAvailability(
                                                      pharmacyId:
                                                        pharmacyId,
                                                      productId:
                                                        productId,
                                                      inStock: value,
                                                      price: entry?.price,
                                                      stockQuantity:
                                                        entry
                                                            ?.stockQuantity ??
                                                          0,
                                                    );
                                                        setState(() {
                                                          _availabilityByProduct[
                                                              product.name] =
                                                              PharmacyAvailability(
                                                      productId:
                                                        productId,
                                                      pharmacyId:
                                                        pharmacyId,
                                                            productName:
                                                                product.name,
                                                            pharmacyName:
                                                                _selectedPharmacy,
                                                            inStock: value,
                                                            price: entry?.price,
                                                            lastUpdated:
                                                                DateTime.now(),
                                                          );
                                                        });
                                                      },
                                              ),
                                            ],
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            lastUpdated == null
                                                ? 'Dernière mise à jour: —'
                                                : 'Dernière mise à jour: ${formatRelativeTime(lastUpdated)}',
                                            style: theme.textTheme.bodySmall
                                                ?.copyWith(
                                              color: theme
                                                  .colorScheme.onSurfaceVariant,
                                            ),
                                          ),
                                          const SizedBox(height: 10),
                                          TextField(
                                            controller:
                                                _priceControllerFor(product),
                                            keyboardType: const TextInputType
                                                .numberWithOptions(
                                              decimal: true,
                                            ),
                                            onChanged: (value) async {
                                              final parsed = double.tryParse(
                                                value.replaceAll(',', '.'),
                                              );
                                              final pharmacyId =
                                                  _currentPharmacy?.id;
                                              final productId = product.id;
                                              if (pharmacyId == null ||
                                                  productId == null) {
                                                return;
                                              }
                                              await _availabilityRepository
                                                  .upsertAvailability(
                                                pharmacyId: pharmacyId,
                                                productId: productId,
                                                inStock: isAvailable,
                                                price: parsed,
                                                stockQuantity:
                                                    entry?.stockQuantity ?? 0,
                                              );
                                              setState(() {
                                                _availabilityByProduct[
                                                    product.name] =
                                                    PharmacyAvailability(
                                                  productId: productId,
                                                  pharmacyId: pharmacyId,
                                                  productName: product.name,
                                                  pharmacyName:
                                                      _selectedPharmacy,
                                                  inStock: isAvailable,
                                                  price: parsed,
                                                  lastUpdated: DateTime.now(),
                                                );
                                              });
                                            },
                                            decoration: InputDecoration(
                                              labelText:
                                                  'Prix (TND) — optionnel',
                                              prefixText: 'TND ',
                                              filled: true,
                                              fillColor: theme.colorScheme
                                                  .surfaceContainerHighest,
                                              border: OutlineInputBorder(
                                                borderRadius:
                                                    BorderRadius.circular(12),
                                                borderSide: BorderSide.none,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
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
              width: 160,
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
