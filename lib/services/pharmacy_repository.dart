import 'package:supabase_flutter/supabase_flutter.dart';

import '../config/supabase_config.dart';
import '../models/pharmacy.dart';

class PharmacyRepository {
  PharmacyRepository({SupabaseClient? client})
      : _client = client ?? Supabase.instance.client;

  final SupabaseClient _client;

  Future<List<Pharmacy>> fetchAll() async {
    final response = await _client.from(supabasePharmaciesTable).select();
    final rows = response as List<dynamic>;
    return rows
        .map((row) => Pharmacy.fromSupabase(row as Map<String, dynamic>))
        .toList();
  }

  Future<Pharmacy?> fetchForUser(String userId) async {
    final response = await _client
        .from(supabasePharmaciesTable)
        .select()
        .eq(supabasePharmacyUserIdColumn, userId)
        .maybeSingle();
    if (response == null) return null;
    return Pharmacy.fromSupabase(response);
  }

  Future<Pharmacy> createForUser({
    required String userId,
    required String name,
    required String city,
    required String address,
    required double latitude,
    required double longitude,
    String? phone,
    String? openingHours,
  }) async {
    final response = await _client
        .from(supabasePharmaciesTable)
        .insert({
          supabasePharmacyUserIdColumn: userId,
          supabasePharmacyNameColumn: name,
          supabasePharmacyCityColumn: city,
          supabasePharmacyAddressColumn: address,
          supabasePharmacyLatitudeColumn: latitude,
          supabasePharmacyLongitudeColumn: longitude,
          supabasePharmacyPhoneColumn: phone,
          supabasePharmacyOpeningHoursColumn: openingHours,
        })
        .select()
        .single();

    return Pharmacy.fromSupabase(response);
  }
}
