import 'vehicle.dart';

enum FuelProvider {
  indianOil(
    'IOCL',
    'IndianOil',
    'IOCL',
    0xFFDC2626, // Red
    {FuelType.petrol, FuelType.diesel, FuelType.cng},
  ),
  jioBp(
    'JIO_BP',
    'Jio-bp',
    'JIO',
    0xFF16A34A, // Green
    {FuelType.petrol, FuelType.diesel, FuelType.cng},
  ),
  bharatPetroleum(
    'BPCL',
    'Bharat Petroleum',
    'BPCL',
    0xFFEAB308, // Gold Yellow
    {FuelType.petrol, FuelType.diesel, FuelType.cng},
  ),
  hindustanPetroleum(
    'HPCL',
    'Hindustan Petroleum',
    'HPCL',
    0xFF2563EB, // Royal Blue
    {FuelType.petrol, FuelType.diesel, FuelType.cng},
  ),
  nayara(
    'NAYARA',
    'Nayara Energy',
    'NAY',
    0xFF0D9488, // Teal
    {FuelType.petrol, FuelType.diesel},
  ),
  shell(
    'SHELL',
    'Shell',
    'SHL',
    0xFFF97316, // Vibrant Orange
    {FuelType.petrol, FuelType.diesel},
  ),
  igl(
    'IGL',
    'IGL (Indraprastha Gas)',
    'IGL',
    0xFF0284C7, // Sky Blue
    {FuelType.cng},
  ),
  adaniTotal(
    'ADANI_GAS',
    'Adani Total Gas',
    'ATGL',
    0xFF7C3AED, // Violet
    {FuelType.cng},
  ),
  mgl(
    'MGL',
    'MGL (Mahanagar Gas)',
    'MGL',
    0xFF4F46E5, // Indigo
    {FuelType.cng},
  ),
  gailGas(
    'GAIL_GAS',
    'GAIL / Green Gas',
    'GAIL',
    0xFF059669, // Emerald
    {FuelType.cng},
  ),
  torrentGas(
    'TORRENT_GAS',
    'Torrent Gas',
    'TG',
    0xFFE11D48, // Rose
    {FuelType.cng},
  ),
  other(
    'OTHER',
    'Other / Local Pump',
    'OTH',
    0xFF64748B, // Slate Grey
    {FuelType.petrol, FuelType.diesel, FuelType.cng},
  );

  final String code;
  final String label;
  final String shortTag;
  final int colorValue;
  final Set<FuelType> supportedFuels;

  const FuelProvider(
    this.code,
    this.label,
    this.shortTag,
    this.colorValue,
    this.supportedFuels,
  );

  bool supports(FuelType fuel) => supportedFuels.contains(fuel);

  static List<FuelProvider> forFuel(FuelType fuel) {
    return FuelProvider.values.where((p) => p.supports(fuel)).toList();
  }

  static FuelProvider? fromCode(String? code) {
    if (code == null || code.isEmpty) return null;
    for (final value in FuelProvider.values) {
      if (value.code == code) return value;
    }
    return null;
  }
}