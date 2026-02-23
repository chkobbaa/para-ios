import '../config/supabase_config.dart';

class Product {
  final String? id;
  final String name;
  final String brand;
  final String category;
  final double avgPrice;
  final String? form;      // e.g., "Cp. disp.", "Gél.", "Cp."
  final String? format;    // e.g., "Bt. 24", "Bt. 12"
  final String? dosage;    // e.g., "500 mg", "1000 mg"
  final String? manufacturer; // e.g., "SAIPH", "SANOFI"
  final String? provenance;   // e.g., "France"
  final String? subcategory;  // e.g., "Bêta-lactamines: pénicillines à large spectre"
  final bool isReimbursed;    // CNAM reimbursement
  final int? reimbursementRate; // % remboursement (e.g., 40, 70, 100)
  final String? atcCode;      // ATC classification code
  final bool prescriptionRequired; // Ordonnance obligatoire

  Product({
    this.id,
    required this.name,
    required this.brand,
    required this.category,
    required this.avgPrice,
    this.form,
    this.format,
    this.dosage,
    this.manufacturer,
    this.provenance,
    this.subcategory,
    this.isReimbursed = true,
    this.reimbursementRate,
    this.atcCode,
    this.prescriptionRequired = false,
  });

  factory Product.fromSupabase(Map<String, dynamic> json) {
    final name = (json[supabaseProductNameColumn] as String?)?.trim() ?? '';
    final importer =
      (json[supabaseProductImporterColumn] as String?)?.trim();
    final provenance =
      (json[supabaseProductProvenanceColumn] as String?)?.trim();

    return Product(
      id: json['id'] as String?,
      name: name,
      brand: importer?.isNotEmpty == true ? importer! : 'Unknown',
      category: (json['category'] as String?)?.trim() ?? 'Autre',
      avgPrice: (json['avg_price'] as num?)?.toDouble() ?? 0,
      form: json['form'] as String?,
      format: json['format'] as String?,
      dosage: json['dosage'] as String?,
      manufacturer: importer,
      provenance: provenance,
      subcategory: json['subcategory'] as String?,
      isReimbursed: (json['is_reimbursed'] as bool?) ?? true,
      reimbursementRate: json['reimbursement_rate'] as int?,
      atcCode: json['atc_code'] as String?,
      prescriptionRequired: (json['prescription_required'] as bool?) ?? false,
    );
  }
}
