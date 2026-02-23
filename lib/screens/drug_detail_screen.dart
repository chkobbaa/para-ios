import 'dart:math';

import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:url_launcher/url_launcher.dart';

import '../models/pharmacy.dart';
import '../models/pharmacy_availability.dart';
import '../models/product.dart';
import '../services/availability_repository.dart';
import '../services/pharmacy_repository.dart';
import '../services/product_repository.dart';

class DrugDetailScreen extends StatefulWidget {
  final String brandName;
  final List<String> allBrands;
  final List<Product> allProducts;
  final double userLat;
  final double userLon;

  const DrugDetailScreen({
    super.key,
    required this.brandName,
    required this.allBrands,
    required this.allProducts,
    this.userLat = 36.8065,
    this.userLon = 10.1815,
  });

  @override
  State<DrugDetailScreen> createState() => _DrugDetailScreenState();
}

class _DrugDetailScreenState extends State<DrugDetailScreen> {
  late String _currentBrand;
  late Map<String, List<Product>> _productsByBrand;
  final PharmacyRepository _pharmacyRepository = PharmacyRepository();
  final ScrollController _scrollController = ScrollController();
  final Set<int> _expandedRows = {};
  bool _sortAscending = true;
  bool _showAdvanced = false;
  bool _loadingAvailability = true;
  Map<String, List<PharmacyAvailability>> _availabilityByProduct = {};
  List<Pharmacy> _pharmacies = [];
  final AvailabilityRepository _availabilityRepository =
      AvailabilityRepository();
  
  // User location
  double _userLat = 36.8065; // Default Tunis
  double _userLon = 10.1815;

  @override
  void initState() {
    super.initState();
    _currentBrand = widget.brandName;
    _productsByBrand = groupProductsByBrand(widget.allProducts);
    _userLat = widget.userLat;
    _userLon = widget.userLon;
    _loadAvailability();
    _requestLocationPermission();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _requestLocationPermission() async {
    try {
      // Check if location services are enabled
      bool serviceEnabled = await Geolocator.isLocationServiceEnabled();
      if (!serviceEnabled) {
        // Location services are disabled, use default
        return;
      }

      // Check permission
      LocationPermission permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
        if (permission == LocationPermission.denied) {
          // Permissions denied, use default
          return;
        }
      }

      if (permission == LocationPermission.deniedForever) {
        // Permissions permanently denied, use default
        return;
      }

      // Get position
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.medium,
      );

      if (mounted) {
        setState(() {
          _userLat = position.latitude;
          _userLon = position.longitude;
        });
      }
    } catch (e) {
      // Error getting location, use default
      debugPrint('Location error: $e');
    }
  }

  Future<void> _loadAvailability() async {
    setState(() => _loadingAvailability = true);
    final pharmacies = await _pharmacyRepository.fetchAll();
    final entries = await _availabilityRepository.fetchAll();
    if (!mounted) return;
    
    final byProduct = <String, List<PharmacyAvailability>>{};
    for (final entry in entries) {
      byProduct.putIfAbsent(entry.productName, () => []).add(entry);
    }
    
    setState(() {
      _availabilityByProduct = byProduct;
      _pharmacies = pharmacies;
      _loadingAvailability = false;
    });
  }

  List<Product> get _products {
    final products = _productsByBrand[_currentBrand] ?? [];
    return List.from(products)
      ..sort((a, b) => _sortAscending
          ? a.avgPrice.compareTo(b.avgPrice)
          : b.avgPrice.compareTo(a.avgPrice));
  }

  Map<String, List<Product>> get _productsByDosage {
    final map = <String, List<Product>>{};
    for (final product in _products) {
      final dosage = product.dosage ?? 'Autre';
      map.putIfAbsent(dosage, () => []).add(product);
    }
    final sortedKeys = map.keys.toList()
      ..sort((a, b) {
        final aNum = _extractNumber(a);
        final bNum = _extractNumber(b);
        return aNum.compareTo(bNum);
      });
    return {for (final key in sortedKeys) key: map[key]!};
  }

  double _extractNumber(String s) {
    final match = RegExp(r'(\d+\.?\d*)').firstMatch(s);
    return match != null ? double.tryParse(match.group(1)!) ?? 0 : 0;
  }

  void _navigateToBrand(int direction) {
    final currentIndex = widget.allBrands.indexOf(_currentBrand);
    final newIndex = currentIndex + direction;
    if (newIndex >= 0 && newIndex < widget.allBrands.length) {
      setState(() {
        _currentBrand = widget.allBrands[newIndex];
        _expandedRows.clear();
      });
    }
  }

  int get _currentIndex => widget.allBrands.indexOf(_currentBrand);
  bool get _hasPrevious => _currentIndex > 0;
  bool get _hasNext => _currentIndex < widget.allBrands.length - 1;
  String? get _previousBrand => _hasPrevious ? widget.allBrands[_currentIndex - 1] : null;
  String? get _nextBrand => _hasNext ? widget.allBrands[_currentIndex + 1] : null;
  Product? get _firstProduct => _products.isNotEmpty ? _products.first : null;

  Future<void> _openMaps(Pharmacy pharmacy) async {
    // Try geo: URI first (works better on Android)
    final geoUrl = Uri.parse(
      'geo:${pharmacy.latitude},${pharmacy.longitude}?q=${pharmacy.latitude},${pharmacy.longitude}(${Uri.encodeComponent(pharmacy.name)})',
    );
    
    if (await canLaunchUrl(geoUrl)) {
      await launchUrl(geoUrl);
      return;
    }
    
    // Fallback to Google Maps URL
    final googleMapsUrl = Uri.parse(
      'https://www.google.com/maps/search/?api=1&query=${pharmacy.latitude},${pharmacy.longitude}',
    );
    if (await canLaunchUrl(googleMapsUrl)) {
      await launchUrl(googleMapsUrl, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _callPharmacy(String phone) async {
    final url = Uri.parse('tel:$phone');
    if (await canLaunchUrl(url)) {
      await launchUrl(url);
    }
  }

  void _showPharmacyDetails(Product product) {
    final availabilities = _availabilityByProduct[product.name] ?? [];
    
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _PharmacyBottomSheet(
        product: product,
        availabilities: availabilities,
        allPharmacies: _pharmacies,
        userLat: _userLat,
        userLon: _userLon,
        showAdvanced: _showAdvanced,
        onOpenMaps: _openMaps,
        onCall: _callPharmacy,
        onAdvancedChanged: (value) {
          setState(() => _showAdvanced = value);
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final teal = theme.colorScheme.primary;
    final pink = theme.colorScheme.secondary;
    final isDark = theme.brightness == Brightness.dark;
    final isLargeText =
      MediaQuery.textScalerOf(context).scale(1.0) >= 1.3;

    return Scaffold(
      backgroundColor: isDark ? const Color(0xFF0A1628) : theme.colorScheme.surface,
      endDrawer: _buildDrawer(context),
      appBar: AppBar(
        backgroundColor: teal,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: const Text('MedFinder'),
        actions: [
          Builder(
            builder: (context) => IconButton(
              icon: const Icon(Icons.tune),
              tooltip: 'Paramètres',
              onPressed: () => Scaffold.of(context).openEndDrawer(),
            ),
          ),
        ],
      ),
      body: Column(
        children: [
          // Navigation header
          Container(
            color: isDark ? const Color(0xFF152238) : theme.colorScheme.surfaceContainerLow,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    if (_hasPrevious)
                      _NavButton(
                        label: _previousBrand!,
                        icon: Icons.chevron_left,
                        onTap: () => _navigateToBrand(-1),
                        iconFirst: true,
                      )
                    else
                      const SizedBox.shrink(),
                    if (_hasNext)
                      _NavButton(
                        label: _nextBrand!,
                        icon: Icons.chevron_right,
                        onTap: () => _navigateToBrand(1),
                        iconFirst: false,
                      )
                    else
                      const SizedBox.shrink(),
                  ],
                ),
                const SizedBox(height: 16),
                Text(
                  _currentBrand,
                  style: TextStyle(fontSize: 28, fontWeight: FontWeight.bold, color: teal),
                  maxLines: isLargeText ? 3 : 1,
                  overflow:
                      isLargeText ? TextOverflow.visible : TextOverflow.ellipsis,
                ),
                const SizedBox(height: 8),
                if (_firstProduct != null) ...[
                  Row(
                    children: [
                      Text(
                        _firstProduct!.category,
                        style: TextStyle(
                          color: isDark ? Colors.white70 : theme.colorScheme.onSurface,
                          fontSize: 14,
                        ),
                        maxLines: isLargeText ? 2 : 1,
                        overflow: isLargeText
                            ? TextOverflow.visible
                            : TextOverflow.ellipsis,
                      ),
                      if (_showAdvanced && _firstProduct!.subcategory != null) ...[
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 8),
                          child: Icon(Icons.chevron_right, size: 16,
                            color: isDark ? Colors.white38 : theme.colorScheme.outline),
                        ),
                        Expanded(
                          child: Text(
                            _firstProduct!.subcategory!,
                            style: TextStyle(
                              color: isDark ? Colors.white54 : theme.colorScheme.onSurfaceVariant,
                              fontSize: 13,
                            ),
                            maxLines: isLargeText ? 3 : 1,
                            overflow: isLargeText
                                ? TextOverflow.visible
                                : TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                    ],
                  ),
                ],
              ],
            ),
          ),
          // Table header
          Container(
            color: isDark ? const Color(0xFF1A2A40) : theme.colorScheme.surfaceContainerHighest,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            child: Row(
              children: [
                const Expanded(
                  flex: 3,
                  child: Text('PRODUIT',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 0.5)),
                ),
                const Expanded(
                  flex: 2,
                  child: Text('FORME',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 0.5)),
                ),
                const Expanded(
                  flex: 2,
                  child: Text('FORMAT',
                    style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 0.5)),
                ),
                Expanded(
                  flex: 2,
                  child: GestureDetector(
                    onTap: () => setState(() => _sortAscending = !_sortAscending),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        const Text('PRIX',
                          style: TextStyle(fontWeight: FontWeight.w600, fontSize: 12, letterSpacing: 0.5)),
                        const SizedBox(width: 4),
                        Icon(_sortAscending ? Icons.keyboard_arrow_down : Icons.keyboard_arrow_up,
                          color: pink, size: 20),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Products list
          Expanded(
            child: _loadingAvailability
                ? const Center(child: CircularProgressIndicator())
                : Scrollbar(
                    controller: _scrollController,
                    thumbVisibility: true,
                    child: ListView.builder(
                      controller: _scrollController,
                      itemCount: _buildListItems().length,
                      itemBuilder: (context, index) {
                        final item = _buildListItems()[index];
                        if (item is String) {
                          return Container(
                            color: teal,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 16,
                              vertical: 10,
                            ),
                            child: Text(
                              item,
                              style: const TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                                fontSize: 14,
                              ),
                              textAlign: TextAlign.center,
                            ),
                          );
                        } else if (item is _ProductRowData) {
                          final availability =
                              _availabilityByProduct[item.product.name] ?? [];
                          return _ProductRow(
                            product: item.product,
                            globalIndex: item.globalIndex,
                            isExpanded: _expandedRows.contains(item.globalIndex),
                            showAdvanced: _showAdvanced,
                            pharmacyCount: availability.length,
                            onToggle: () {
                              setState(() {
                                if (_expandedRows.contains(item.globalIndex)) {
                                  _expandedRows.remove(item.globalIndex);
                                } else {
                                  _expandedRows.add(item.globalIndex);
                                }
                              });
                            },
                            onShowPharmacies: () =>
                                _showPharmacyDetails(item.product),
                          );
                        }
                        return const SizedBox.shrink();
                      },
                    ),
                  ),
          ),
        ],
      ),
    );
  }

  Widget _buildDrawer(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final teal = theme.colorScheme.primary;

    return Drawer(
      backgroundColor: isDark ? const Color(0xFF152238) : theme.colorScheme.surface,
      child: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(20),
              color: teal,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Paramètres',
                    style: TextStyle(color: Colors.white, fontSize: 22, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 4),
                  Text('Options d\'affichage',
                    style: TextStyle(
                      color: Colors.white.withValues(alpha: 0.8),
                      fontSize: 14,
                    )),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: SwitchListTile(
                title: const Text('Mode avancé'),
                subtitle: const Text('Afficher plus de détails'),
                value: _showAdvanced,
                onChanged: (value) {
                  setState(() => _showAdvanced = value);
                  Navigator.of(context).pop();
                },
                activeThumbColor: teal,
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Mode avancé inclut:',
                    style: TextStyle(fontWeight: FontWeight.w600,
                      color: isDark ? Colors.white : theme.colorScheme.onSurface)),
                  const SizedBox(height: 8),
                  _DrawerInfoItem(icon: Icons.inventory, text: 'Quantité en stock'),
                  _DrawerInfoItem(icon: Icons.update, text: 'Dernière mise à jour'),
                  _DrawerInfoItem(icon: Icons.local_hospital, text: 'Taux remboursement CNAM'),
                  _DrawerInfoItem(icon: Icons.qr_code, text: 'Code ATC'),
                  _DrawerInfoItem(icon: Icons.receipt_long, text: 'Ordonnance requise'),
                  _DrawerInfoItem(icon: Icons.category, text: 'Sous-catégorie détaillée'),
                ],
              ),
            ),
            const Divider(),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: ListTile(
                leading: Icon(Icons.refresh, color: teal),
                title: const Text('Actualiser les données'),
                subtitle: const Text('Recharge les disponibilités'),
                onTap: () async {
                  final navigator = Navigator.of(context);
                  final messenger = ScaffoldMessenger.of(context);
                  await _loadAvailability();
                  if (!mounted) return;
                  navigator.pop();
                  messenger.showSnackBar(
                    const SnackBar(content: Text('Données actualisées')),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  List<dynamic> _buildListItems() {
    final items = <dynamic>[];
    int globalIndex = 0;
    for (final entry in _productsByDosage.entries) {
      items.add(entry.key);
      for (final product in entry.value) {
        items.add(_ProductRowData(product: product, globalIndex: globalIndex));
        globalIndex++;
      }
    }
    return items;
  }
}

class _DrawerInfoItem extends StatelessWidget {
  final IconData icon;
  final String text;
  const _DrawerInfoItem({required this.icon, required this.text});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Icon(icon, size: 18, color: theme.colorScheme.primary),
          const SizedBox(width: 12),
          Text(text, style: TextStyle(fontSize: 13,
            color: isDark ? Colors.white70 : theme.colorScheme.onSurfaceVariant)),
        ],
      ),
    );
  }
}

class _ProductRowData {
  final Product product;
  final int globalIndex;
  _ProductRowData({required this.product, required this.globalIndex});
}

class _NavButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final bool iconFirst;

  const _NavButton({required this.label, required this.icon, required this.onTap, required this.iconFirst});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(20),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        decoration: BoxDecoration(
          color: isDark ? const Color(0xFF253550) : theme.colorScheme.surfaceContainerHighest,
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (iconFirst) Icon(icon, size: 18),
            Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500,
              color: isDark ? Colors.white : theme.colorScheme.onSurface)),
            if (!iconFirst) Icon(icon, size: 18),
          ],
        ),
      ),
    );
  }
}

class _ProductRow extends StatelessWidget {
  final Product product;
  final int globalIndex;
  final bool isExpanded;
  final bool showAdvanced;
  final int pharmacyCount;
  final VoidCallback onToggle;
  final VoidCallback onShowPharmacies;

  const _ProductRow({
    required this.product, required this.globalIndex, required this.isExpanded,
    required this.showAdvanced, required this.pharmacyCount,
    required this.onToggle, required this.onShowPharmacies,
  });

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final pink = theme.colorScheme.secondary;
    final teal = theme.colorScheme.primary;
    final isDark = theme.brightness == Brightness.dark;
    final isLargeText =
      MediaQuery.textScalerOf(context).scale(1.0) >= 1.3;

    return Column(
      children: [
        InkWell(
          onTap: onShowPharmacies,
          onLongPress: onToggle,
          child: Container(
            color: isDark ? const Color(0xFF152238) : theme.colorScheme.surface,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 8, height: 8,
                  margin: const EdgeInsets.only(right: 8),
                  decoration: BoxDecoration(
                    color: pharmacyCount > 0 ? teal : Colors.grey,
                    shape: BoxShape.circle,
                  ),
                ),
                Expanded(
                  flex: 3,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(product.name,
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
                        maxLines: isLargeText ? 4 : 2,
                        overflow: isLargeText ? TextOverflow.visible : TextOverflow.ellipsis),
                      if (pharmacyCount > 0)
                        Text('$pharmacyCount pharmacie${pharmacyCount > 1 ? 's' : ''}',
                          style: TextStyle(fontSize: 11, color: teal)),
                    ],
                  ),
                ),
                Expanded(
                  flex: 2,
                  child: Text(product.form ?? '-',
                    style: TextStyle(fontSize: 13,
                      color: isDark ? Colors.white70 : theme.colorScheme.onSurfaceVariant),
                    maxLines: isLargeText ? 2 : 1,
                    overflow: isLargeText ? TextOverflow.visible : TextOverflow.ellipsis),
                ),
                Expanded(
                  flex: 2,
                  child: Text(product.format ?? '-',
                    style: TextStyle(fontSize: 13,
                      color: isDark ? Colors.white70 : theme.colorScheme.onSurfaceVariant),
                    maxLines: isLargeText ? 2 : 1,
                    overflow: isLargeText ? TextOverflow.visible : TextOverflow.ellipsis),
                ),
                Expanded(
                  flex: 2,
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      Text(product.avgPrice.toStringAsFixed(2),
                        style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                      const SizedBox(width: 4),
                      GestureDetector(
                        onTap: onToggle,
                        child: AnimatedRotation(
                          turns: isExpanded ? 0.5 : 0,
                          duration: const Duration(milliseconds: 200),
                          child: Icon(Icons.keyboard_arrow_down, color: pink, size: 24),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
        AnimatedCrossFade(
          firstChild: const SizedBox.shrink(),
          secondChild: Container(
            width: double.infinity,
            color: isDark ? const Color(0xFF1A2A40) : theme.colorScheme.surfaceContainerLow,
            padding: const EdgeInsets.fromLTRB(32, 12, 16, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (product.manufacturer != null)
                  _DetailRow(label: 'FABRICANT', value: product.manufacturer!),
                const SizedBox(height: 4),
                _DetailRow(label: 'DCI', value: product.brand),
                if (product.subcategory != null) ...[
                  const SizedBox(height: 4),
                  _DetailRow(label: 'CLASSE', value: product.subcategory!),
                ],
                if (showAdvanced) ...[
                  if (product.atcCode != null) ...[
                    const SizedBox(height: 4),
                    _DetailRow(label: 'CODE ATC', value: product.atcCode!),
                  ],
                  const SizedBox(height: 4),
                  _DetailRow(
                    label: 'REMB.',
                    value: product.isReimbursed
                        ? '${product.reimbursementRate ?? 0}% CNAM'
                        : 'Non remboursé',
                  ),
                  const SizedBox(height: 4),
                  _DetailRow(
                    label: 'ORDON.',
                    value: product.prescriptionRequired ? 'Obligatoire' : 'Non requise',
                  ),
                ],
              ],
            ),
          ),
          crossFadeState: isExpanded ? CrossFadeState.showSecond : CrossFadeState.showFirst,
          duration: const Duration(milliseconds: 200),
        ),
        Divider(height: 1, color: isDark ? const Color(0xFF2A3A50) : theme.dividerColor),
      ],
    );
  }
}

class _DetailRow extends StatelessWidget {
  final String label;
  final String value;
  const _DetailRow({required this.label, required this.value});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SizedBox(
          width: 80,
          child: Text(label,
            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w500,
              color: isDark ? Colors.white38 : theme.colorScheme.outline)),
        ),
        Expanded(
          child: Text(value,
            style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500,
              color: isDark ? Colors.white : theme.colorScheme.onSurface)),
        ),
      ],
    );
  }
}

// ============ PHARMACY BOTTOM SHEET ============

class _PharmacyBottomSheet extends StatefulWidget {
  final Product product;
  final List<PharmacyAvailability> availabilities;
  final List<Pharmacy> allPharmacies;
  final double userLat;
  final double userLon;
  final bool showAdvanced;
  final Future<void> Function(Pharmacy) onOpenMaps;
  final Future<void> Function(String) onCall;
  final void Function(bool) onAdvancedChanged;

  const _PharmacyBottomSheet({
    required this.product, required this.availabilities, required this.allPharmacies,
    required this.userLat, required this.userLon, required this.showAdvanced,
    required this.onOpenMaps, required this.onCall, required this.onAdvancedChanged,
  });

  @override
  State<_PharmacyBottomSheet> createState() => _PharmacyBottomSheetState();
}

class _PharmacyBottomSheetState extends State<_PharmacyBottomSheet> {
  late bool _showAdvanced;

  @override
  void initState() {
    super.initState();
    _showAdvanced = widget.showAdvanced;
  }

  double _calculateDistance(double lat1, double lon1, double lat2, double lon2) {
    const earthRadius = 6371.0;
    final dLat = (lat2 - lat1) * pi / 180;
    final dLon = (lon2 - lon1) * pi / 180;
    final a = sin(dLat / 2) * sin(dLat / 2) +
        cos(lat1 * pi / 180) * cos(lat2 * pi / 180) * sin(dLon / 2) * sin(dLon / 2);
    final c = 2 * atan2(sqrt(a), sqrt(1 - a));
    return earthRadius * c;
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final teal = theme.colorScheme.primary;
    final pink = theme.colorScheme.secondary;

    final pharmacyData = <_PharmacyCardData>[];
    for (final availability in widget.availabilities) {
      final pharmacy = widget.allPharmacies.firstWhere(
        (p) => p.name == availability.pharmacyName,
        orElse: () => const Pharmacy(
          name: '—',
          city: '',
          address: '',
          latitude: 0,
          longitude: 0,
        ),
      );
      final distance = _calculateDistance(widget.userLat, widget.userLon, pharmacy.latitude, pharmacy.longitude);
      pharmacyData.add(_PharmacyCardData(pharmacy: pharmacy, availability: availability, distance: distance));
    }
    pharmacyData.sort((a, b) => a.distance.compareTo(b.distance));

    double? minPrice;
    for (final d in pharmacyData) {
      if (d.availability.price != null && (minPrice == null || d.availability.price! < minPrice)) {
        minPrice = d.availability.price;
      }
    }

    return DraggableScrollableSheet(
      initialChildSize: 0.7,
      minChildSize: 0.4,
      maxChildSize: 0.95,
      builder: (context, scrollController) {
        return Container(
          decoration: BoxDecoration(
            color: isDark ? const Color(0xFF152238) : theme.colorScheme.surface,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
          ),
          child: Column(
            children: [
              Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40, height: 4,
                decoration: BoxDecoration(
                  color: isDark ? Colors.white24 : Colors.grey.shade300,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 12, 20),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(widget.product.name,
                            style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold, color: teal)),
                          const SizedBox(height: 4),
                          Wrap(
                            spacing: 8,
                            runSpacing: 4,
                            children: [
                              if (widget.product.dosage != null)
                                _InfoChip(label: widget.product.dosage!),
                              if (widget.product.form != null)
                                _InfoChip(label: widget.product.form!),
                              if (widget.product.format != null)
                                _InfoChip(label: widget.product.format!),
                            ],
                          ),
                          const SizedBox(height: 8),
                          if (widget.product.manufacturer != null)
                            Text('Fabricant: ${widget.product.manufacturer}',
                              style: TextStyle(fontSize: 13,
                                color: isDark ? Colors.white60 : theme.colorScheme.onSurfaceVariant)),
                          if (_showAdvanced) ...[
                            const SizedBox(height: 4),
                            Row(
                              children: [
                                if (widget.product.isReimbursed) ...[
                                  Icon(Icons.check_circle, size: 14, color: Colors.green.shade400),
                                  const SizedBox(width: 4),
                                  Text('Remb. ${widget.product.reimbursementRate ?? 0}%',
                                    style: TextStyle(fontSize: 12, color: Colors.green.shade400)),
                                  const SizedBox(width: 12),
                                ],
                                if (widget.product.prescriptionRequired) ...[
                                  Icon(Icons.description, size: 14, color: pink),
                                  const SizedBox(width: 4),
                                  Text('Ordonnance',
                                    style: TextStyle(fontSize: 12, color: pink)),
                                ],
                              ],
                            ),
                          ],
                        ],
                      ),
                    ),
                    // Avancé toggle button
                    InkWell(
                      onTap: () {
                        setState(() => _showAdvanced = !_showAdvanced);
                        widget.onAdvancedChanged(_showAdvanced);
                      },
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                        decoration: BoxDecoration(
                          color: _showAdvanced
                              ? teal.withValues(alpha: 0.2)
                              : (isDark ? const Color(0xFF253550) : theme.colorScheme.surfaceContainerHighest),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: _showAdvanced ? teal : Colors.transparent,
                            width: 1.5,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _showAdvanced ? Icons.visibility : Icons.visibility_off,
                              size: 16,
                              color: _showAdvanced ? teal : (isDark ? Colors.white54 : theme.colorScheme.outline),
                            ),
                            const SizedBox(width: 4),
                            Text(
                              'Avancé',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: _showAdvanced ? teal : (isDark ? Colors.white54 : theme.colorScheme.outline),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(color: isDark ? const Color(0xFF2A3A50) : theme.dividerColor, height: 1),
              Expanded(
                child: pharmacyData.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.local_pharmacy_outlined, size: 64,
                              color: isDark ? Colors.white24 : Colors.grey.shade300),
                            const SizedBox(height: 16),
                            Text('Aucune pharmacie disponible',
                              style: TextStyle(color: isDark ? Colors.white54 : theme.colorScheme.onSurfaceVariant)),
                            const SizedBox(height: 8),
                            Text('Ce produit n\'a pas été signalé',
                              style: TextStyle(fontSize: 13,
                                color: isDark ? Colors.white38 : theme.colorScheme.outline)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        controller: scrollController,
                        padding: EdgeInsets.only(
                          left: 16,
                          right: 16,
                          top: 12,
                          bottom: pharmacyData.length > 2 ? 32 : 12,
                        ),
                        itemCount: pharmacyData.length,
                        itemBuilder: (context, index) {
                          final data = pharmacyData[index];
                          final isBestPrice = minPrice != null && data.availability.price == minPrice;
                          return _PharmacyCard(
                            data: data, isBestPrice: isBestPrice, showAdvanced: _showAdvanced,
                            onOpenMaps: () => widget.onOpenMaps(data.pharmacy),
                            onCall: data.pharmacy.phone != null ? () => widget.onCall(data.pharmacy.phone!) : null,
                          );
                        },
                      ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _PharmacyCardData {
  final Pharmacy pharmacy;
  final PharmacyAvailability availability;
  final double distance;
  _PharmacyCardData({required this.pharmacy, required this.availability, required this.distance});
}

class _InfoChip extends StatelessWidget {
  final String label;
  const _InfoChip({required this.label});

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF253550) : theme.colorScheme.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(label,
        style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500,
          color: isDark ? Colors.white70 : theme.colorScheme.onSurface)),
    );
  }
}

class _PharmacyCard extends StatelessWidget {
  final _PharmacyCardData data;
  final bool isBestPrice;
  final bool showAdvanced;
  final VoidCallback onOpenMaps;
  final VoidCallback? onCall;

  const _PharmacyCard({
    required this.data, required this.isBestPrice, required this.showAdvanced,
    required this.onOpenMaps, this.onCall,
  });

  String _formatLastUpdated(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 60) {
      return 'il y a ${diff.inMinutes} min';
    } else if (diff.inHours < 24) {
      return 'il y a ${diff.inHours}h';
    } else if (diff.inDays == 1) {
      return 'hier';
    } else if (diff.inDays < 7) {
      return 'il y a ${diff.inDays} jours';
    } else {
      return '${date.day}/${date.month}/${date.year}';
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final teal = theme.colorScheme.primary;
    final pink = theme.colorScheme.secondary;

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: isDark ? const Color(0xFF1A2A40) : theme.colorScheme.surfaceContainerLow,
        borderRadius: BorderRadius.circular(16),
        border: isBestPrice
            ? Border.all(color: Colors.green.shade400, width: 2)
            : Border.all(color: isDark ? const Color(0xFF2A3A50) : theme.colorScheme.outlineVariant),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Container(
                                width: 10, height: 10,
                                margin: const EdgeInsets.only(right: 8),
                                decoration: BoxDecoration(color: teal, shape: BoxShape.circle),
                              ),
                              Expanded(
                                child: Text(data.pharmacy.name,
                                  style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 15),
                                  maxLines: 1, overflow: TextOverflow.ellipsis),
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Text(data.pharmacy.address,
                            style: TextStyle(fontSize: 13,
                              color: isDark ? Colors.white60 : theme.colorScheme.onSurfaceVariant),
                            maxLines: 2, overflow: TextOverflow.ellipsis),
                        ],
                      ),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        if (data.availability.price != null) ...[
                          Text('${data.availability.price!.toStringAsFixed(2)} TND',
                            style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold,
                              color: isBestPrice ? Colors.green.shade400 : (isDark ? Colors.white : theme.colorScheme.onSurface))),
                          if (isBestPrice)
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: Colors.green.shade400,
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: const Text('Meilleur prix',
                                style: TextStyle(fontSize: 10, fontWeight: FontWeight.bold, color: Colors.white)),
                            ),
                        ] else
                          Text('Prix non communiqué',
                            style: TextStyle(fontSize: 12, color: isDark ? Colors.white38 : theme.colorScheme.outline)),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.location_on, size: 16, color: pink),
                        const SizedBox(width: 4),
                        Text(data.pharmacy.city,
                          style: TextStyle(fontSize: 13, color: isDark ? Colors.white70 : theme.colorScheme.onSurface)),
                      ],
                    ),
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.directions, size: 16, color: teal),
                        const SizedBox(width: 4),
                        Text('${data.distance.toStringAsFixed(1)} km',
                          style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: teal)),
                      ],
                    ),
                    if (data.pharmacy.openingHours != null)
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.access_time, size: 16,
                            color: isDark ? Colors.white54 : theme.colorScheme.outline),
                          const SizedBox(width: 4),
                          Text(data.pharmacy.openingHours!,
                            style: TextStyle(fontSize: 12,
                              color: isDark ? Colors.white54 : theme.colorScheme.onSurfaceVariant)),
                        ],
                      ),
                  ],
                ),
                if (showAdvanced) ...[
                  const SizedBox(height: 10),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      if (data.availability.stockQuantity > 0)
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.inventory_2, size: 16, color: Colors.green.shade400),
                            const SizedBox(width: 4),
                            Text('${data.availability.stockQuantity} en stock',
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w500,
                                color: Colors.green.shade400)),
                          ],
                        ),
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.update, size: 16,
                            color: isDark ? Colors.white38 : theme.colorScheme.outline),
                          const SizedBox(width: 4),
                          Text(_formatLastUpdated(data.availability.lastUpdated),
                            style: TextStyle(fontSize: 11,
                              color: isDark ? Colors.white38 : theme.colorScheme.outline)),
                        ],
                      ),
                    ],
                  ),
                ],
              ],
            ),
          ),
          Container(
            decoration: BoxDecoration(
              color: isDark ? const Color(0xFF253550) : theme.colorScheme.surfaceContainerHighest,
              borderRadius: const BorderRadius.vertical(bottom: Radius.circular(14)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: onOpenMaps,
                    borderRadius: BorderRadius.only(
                      bottomLeft: const Radius.circular(14),
                      bottomRight: onCall == null ? const Radius.circular(14) : Radius.zero,
                    ),
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.map_outlined, size: 20, color: teal),
                          const SizedBox(width: 8),
                          Text('Itinéraire',
                            style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: teal)),
                        ],
                      ),
                    ),
                  ),
                ),
                if (onCall != null)
                  Container(width: 1, height: 24,
                    color: isDark ? const Color(0xFF3A4A60) : theme.colorScheme.outlineVariant),
                if (onCall != null)
                  Expanded(
                    child: InkWell(
                      onTap: onCall,
                      borderRadius: const BorderRadius.only(bottomRight: Radius.circular(14)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 12),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.phone_outlined, size: 20, color: pink),
                            const SizedBox(width: 8),
                            Text('Appeler',
                              style: TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: pink)),
                          ],
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
