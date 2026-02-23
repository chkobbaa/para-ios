import '../config/supabase_config.dart';

class Pharmacy {
  final String? id;
  final String? userId;
  final String name;
  final String city;
  final String address;
  final double latitude;
  final double longitude;
  final String? phone;
  final String? openingHours;

  const Pharmacy({
    this.id,
    this.userId,
    required this.name,
    required this.city,
    required this.address,
    required this.latitude,
    required this.longitude,
    this.phone,
    this.openingHours,
  });

  factory Pharmacy.fromSupabase(Map<String, dynamic> json) {
    return Pharmacy(
      id: json[supabasePharmacyIdColumn] as String?,
      userId: json[supabasePharmacyUserIdColumn] as String?,
      name: json[supabasePharmacyNameColumn] as String? ?? '',
      city: json[supabasePharmacyCityColumn] as String? ?? '',
      address: json[supabasePharmacyAddressColumn] as String? ?? '',
      latitude: (json[supabasePharmacyLatitudeColumn] as num?)?.toDouble() ?? 0,
      longitude:
          (json[supabasePharmacyLongitudeColumn] as num?)?.toDouble() ?? 0,
      phone: json[supabasePharmacyPhoneColumn] as String?,
      openingHours: json[supabasePharmacyOpeningHoursColumn] as String?,
    );
  }
}
