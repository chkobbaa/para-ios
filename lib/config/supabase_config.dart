const String supabaseUrl = String.fromEnvironment(
  'SUPABASE_URL',
  defaultValue: 'https://kqlvvhcdranksnvsewrz.supabase.co',
);

const String supabaseAnonKey = String.fromEnvironment(
  'SUPABASE_ANON_KEY',
  defaultValue:
      'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9.eyJpc3MiOiJzdXBhYmFzZSIsInJlZiI6ImtxbHZ2aGNkcmFua3NudnNld3J6Iiwicm9sZSI6ImFub24iLCJpYXQiOjE3NzA3NTAxMjQsImV4cCI6MjA4NjMyNjEyNH0.Hr5lRyMR_DMq4wAJ1yiLI-ZeeuSnu1i3yyto-mPQSYs',
);

const String supabaseProductsTable = 'products';
const String supabaseProductNameColumn = 'produit';
const String supabaseProductImporterColumn = 'importateur';
const String supabaseProductProvenanceColumn = 'provenance';

const String supabasePharmaciesTable = 'pharmacies';
const String supabasePharmacyIdColumn = 'id';
const String supabasePharmacyUserIdColumn = 'user_id';
const String supabasePharmacyNameColumn = 'name';
const String supabasePharmacyCityColumn = 'city';
const String supabasePharmacyAddressColumn = 'address';
const String supabasePharmacyLatitudeColumn = 'latitude';
const String supabasePharmacyLongitudeColumn = 'longitude';
const String supabasePharmacyPhoneColumn = 'phone';
const String supabasePharmacyOpeningHoursColumn = 'opening_hours';

const String supabaseAvailabilityTable = 'pharmacy_availability';
const String supabaseAvailabilityIdColumn = 'id';
const String supabaseAvailabilityProductIdColumn = 'product_id';
const String supabaseAvailabilityPharmacyIdColumn = 'pharmacy_id';
const String supabaseAvailabilityInStockColumn = 'in_stock';
const String supabaseAvailabilityPriceColumn = 'price';
const String supabaseAvailabilityStockQuantityColumn = 'stock_quantity';
const String supabaseAvailabilityLastUpdatedColumn = 'last_updated';
