/// What a car runs on. The database prices each with its own pump price.
enum FuelType { petrol, diesel }

/// A car's fuel type and how much it uses. The fuel cost of a ride is worked out
/// from these by the database (see fuel_cost() in the migrations), never in the app.
class FuelDetails {
  const FuelDetails({this.type = FuelType.petrol, this.litresPer100km = defaultLitres});

  factory FuelDetails.fromRow(Map<String, dynamic> row) => FuelDetails(
        type: FuelType.values.byName(row['fuel_type'] as String),
        litresPer100km: (row['litres_per_100km'] as num).toDouble(),
      );

  /// The starting value for a new car (settings.default_litres_per_100km).
  static const defaultLitres = 8.0;

  /// The range the database accepts.
  static const minLitres = 3.0;
  static const maxLitres = 30.0;

  final FuelType type;
  final double litresPer100km;

  Map<String, dynamic> toRow() => {'fuel_type': type.name, 'litres_per_100km': litresPer100km};

  /// Reads what the driver typed ("7.5" or "7,5"); null if it is not a usable number.
  static double? parseLitres(String text) {
    final value = double.tryParse(text.trim().replaceAll(',', '.'));
    if (value == null || value < minLitres || value > maxLitres) return null;
    return (value * 10).round() / 10; // the database keeps one decimal
  }

  /// "8" or "7.5": no ".0" for whole numbers.
  static String formatLitres(double value) =>
      value == value.roundToDouble() ? value.toStringAsFixed(0) : value.toStringAsFixed(1);

  @override
  bool operator ==(Object other) =>
      other is FuelDetails && other.type == type && other.litresPer100km == litresPer100km;

  @override
  int get hashCode => Object.hash(type, litresPer100km);
}
