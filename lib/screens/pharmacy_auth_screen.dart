import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/pharmacy_repository.dart';
import '../services/role_service.dart';
import '../widgets/theme_toggle_button.dart';
import 'role_gate.dart';

class PharmacyAuthScreen extends StatefulWidget {
  const PharmacyAuthScreen({super.key});

  @override
  State<PharmacyAuthScreen> createState() => _PharmacyAuthScreenState();
}

class _PharmacyAuthScreenState extends State<PharmacyAuthScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  final _nameController = TextEditingController();
  final _cityController = TextEditingController();
  final _addressController = TextEditingController();
  final _latitudeController = TextEditingController();
  final _longitudeController = TextEditingController();
  final _phoneController = TextEditingController();
  final _openingHoursController = TextEditingController();
  final PharmacyRepository _pharmacyRepository = PharmacyRepository();
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    _nameController.dispose();
    _cityController.dispose();
    _addressController.dispose();
    _latitudeController.dispose();
    _longitudeController.dispose();
    _phoneController.dispose();
    _openingHoursController.dispose();
    super.dispose();
  }

  Future<void> _signIn() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      await Supabase.instance.client.auth.signInWithPassword(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const RoleGate()),
        (route) => false,
      );
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Erreur de connexion.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _signUp() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await Supabase.instance.client.auth.signUp(
        email: _emailController.text.trim(),
        password: _passwordController.text,
      );
      final user = response.user;
      if (user == null) {
        throw const AuthException('Inscription incomplète.');
      }

      final latitude = double.tryParse(
        _latitudeController.text.trim().replaceAll(',', '.'),
      );
      final longitude = double.tryParse(
        _longitudeController.text.trim().replaceAll(',', '.'),
      );

      if (latitude == null || longitude == null) {
        throw const AuthException('Coordonnées invalides.');
      }

      await _pharmacyRepository.createForUser(
        userId: user.id,
        name: _nameController.text.trim(),
        city: _cityController.text.trim(),
        address: _addressController.text.trim(),
        latitude: latitude,
        longitude: longitude,
        phone: _phoneController.text.trim().isEmpty
            ? null
            : _phoneController.text.trim(),
        openingHours: _openingHoursController.text.trim().isEmpty
            ? null
            : _openingHoursController.text.trim(),
      );

      if (!mounted) return;
      Navigator.of(context).pushAndRemoveUntil(
        MaterialPageRoute(builder: (_) => const RoleGate()),
        (route) => false,
      );
    } on AuthException catch (e) {
      setState(() => _error = e.message);
    } catch (e) {
      setState(() => _error = 'Erreur lors de l\'inscription.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _changeRole() async {
    await RoleService().clearRole();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const RoleGate()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final isDark = theme.brightness == Brightness.dark;
    final isLargeText =
      MediaQuery.textScalerOf(context).scale(1.0) >= 1.3;

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _changeRole,
          tooltip: 'Retour',
        ),
        title: const Text('Espace Parapharmacie'),
        actions: const [
          Padding(
            padding: EdgeInsets.only(right: 12),
            child: ThemeToggleButton(),
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          tabs: const [
            Tab(text: 'Connexion'),
            Tab(text: 'Inscription'),
          ],
        ),
      ),
      body: SafeArea(
        child: TabBarView(
          controller: _tabController,
          children: [
            _AuthCard(
              isDark: isDark,
              isLargeText: isLargeText,
              loading: _loading,
              error: _error,
              children: [
                _Field(
                  controller: _emailController,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                ),
                _Field(
                  controller: _passwordController,
                  label: 'Mot de passe',
                  obscureText: true,
                ),
                FilledButton(
                  onPressed: _loading ? null : _signIn,
                  child: const Text('Se connecter'),
                ),
              ],
            ),
            _AuthCard(
              isDark: isDark,
              isLargeText: isLargeText,
              loading: _loading,
              error: _error,
              children: [
                _Field(
                  controller: _emailController,
                  label: 'Email',
                  keyboardType: TextInputType.emailAddress,
                ),
                _Field(
                  controller: _passwordController,
                  label: 'Mot de passe',
                  obscureText: true,
                ),
                _Field(
                  controller: _nameController,
                  label: 'Nom de la pharmacie',
                ),
                _Field(
                  controller: _cityController,
                  label: 'Ville',
                ),
                _Field(
                  controller: _addressController,
                  label: 'Adresse',
                ),
                _Field(
                  controller: _latitudeController,
                  label: 'Latitude',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                _Field(
                  controller: _longitudeController,
                  label: 'Longitude',
                  keyboardType: const TextInputType.numberWithOptions(
                    decimal: true,
                  ),
                ),
                _Field(
                  controller: _phoneController,
                  label: 'Téléphone',
                  keyboardType: TextInputType.phone,
                ),
                _Field(
                  controller: _openingHoursController,
                  label: 'Horaires',
                ),
                FilledButton(
                  onPressed: _loading ? null : _signUp,
                  child: const Text('Créer le compte'),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _AuthCard extends StatelessWidget {
  const _AuthCard({
    required this.children,
    required this.loading,
    required this.error,
    required this.isDark,
    required this.isLargeText,
  });

  final List<Widget> children;
  final bool loading;
  final String? error;
  final bool isDark;
  final bool isLargeText;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scrollController = ScrollController();

    return Scrollbar(
      controller: scrollController,
      thumbVisibility: true,
      child: ListView(
        controller: scrollController,
        padding: EdgeInsets.fromLTRB(
          20,
          24,
          20,
          isLargeText ? 48 : 32,
        ),
        children: [
          Container(
            decoration: BoxDecoration(
              color: isDark
                  ? const Color(0xFF152238)
                  : theme.colorScheme.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: isDark
                    ? const Color(0xFF2A3A50)
                    : theme.colorScheme.outlineVariant,
              ),
            ),
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (error != null) ...[
                  Text(
                    error!,
                    style: theme.textTheme.bodySmall?.copyWith(
                      color: theme.colorScheme.error,
                    ),
                  ),
                  const SizedBox(height: 12),
                ],
                ...children
                    .expand((child) => [child, const SizedBox(height: 12)])
                    .toList()
                  ..removeLast(),
                if (loading) ...[
                  const SizedBox(height: 12),
                  const Center(child: CircularProgressIndicator()),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Field extends StatelessWidget {
  const _Field({
    required this.controller,
    required this.label,
    this.keyboardType,
    this.obscureText = false,
  });

  final TextEditingController controller;
  final String label;
  final TextInputType? keyboardType;
  final bool obscureText;

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      keyboardType: keyboardType,
      obscureText: obscureText,
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
        ),
      ),
    );
  }
}
