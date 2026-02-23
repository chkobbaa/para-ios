import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../services/role_service.dart';
import 'pharmacy_auth_screen.dart';
import 'pharmacy_availability_screen.dart';
import 'product_list_screen_new.dart';
import 'role_picker_screen.dart';

class RoleGate extends StatefulWidget {
  const RoleGate({super.key});

  @override
  State<RoleGate> createState() => _RoleGateState();
}

class _RoleGateState extends State<RoleGate> {
  final RoleService _roleService = RoleService();
  String? _role;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _loadRole();
  }

  Future<void> _loadRole() async {
    final role = await _roleService.getRole();
    if (!mounted) return;
    setState(() {
      _role = role;
      _loading = false;
    });
  }

  Future<void> _setRole(String role) async {
    await _roleService.setRole(role);
    setState(() => _role = role);
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    if (_role == null) {
      return RoleSelectionScreen(onRoleSelected: _setRole);
    }

    if (_role == 'doctor') {
      return const ProductListScreenNew();
    }

    final session = Supabase.instance.client.auth.currentSession;
    if (session == null) {
      return const PharmacyAuthScreen();
    }

    return const PharmacyAvailabilityScreen();
  }
}
