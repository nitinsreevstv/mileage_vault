import 'fuel_provider.dart';
import 'vehicle.dart';

enum MileageAccuracy {
  exact('EXACT', 'Exact'),
  gaugeEstimate('ESTIMATED', 'Est.'),
  rolling('ROLLING', 'Approx.');

  final String code;
  final String label;
  const MileageAccuracy(this.code, this.label);

  static MileageAccuracy? fromCode(String? code) {
    if (code == null || code.isEmpty) return null;
    for (final value in MileageAccuracy.values) {
      if (value.code == code) return value;
    }
    return null;
  }
}

class FuelLog {
  final String id;
  final String vehicleId;
  final DateTime filledAt;
  final double odometerKm;
  final FuelType fuelType;
  final String fuelUnit;
  final double pricePerUnit;
  final double amountPaid;
  final double expectedQuantity;
  final double actualQuantity;
  final bool isFullTank;
  final double? tankLevelAfterPct;
  final double? computedDistance;
  final double? computedMileage;
  final MileageAccuracy? mileageAccuracy;
  final bool isMixedFuelInterval;
  final FuelProvider? fuelProvider;
  final String? stationName;
  final String? notes;

  const FuelLog({
    required this.id,
    required this.vehicleId,
    required this.filledAt,
    required this.odometerKm,
    required this.fuelType,
    required this.fuelUnit,
    required this.pricePerUnit,
    required this.amountPaid,
    required this.expectedQuantity,
    required this.actualQuantity,
    this.isFullTank = false,
    this.tankLevelAfterPct,
    this.computedDistance,
    this.computedMileage,
    this.mileageAccuracy,
    this.isMixedFuelInterval = false,
    this.fuelProvider,
    this.stationName,
    this.notes,
  });

  double? get effectiveTankPct => isFullTank ? 100.0 : tankLevelAfterPct;
  double get quantityDiscrepancy => actualQuantity - expectedQuantity;
  double get monetaryDiscrepancy => quantityDiscrepancy * pricePerUnit;
  bool get hasDiscrepancy => quantityDiscrepancy.abs() >= 0.02;

  Map<String, dynamic> toMap() => {
        'id': id,
        'vehicle_id': vehicleId,
        'filled_at': filledAt.millisecondsSinceEpoch,
        'odometer_km': odometerKm,
        'fuel_type': fuelType.code,
        'fuel_unit': fuelUnit,
        'price_per_unit': pricePerUnit,
        'amount_paid': amountPaid,
        'expected_quantity': expectedQuantity,
        'actual_quantity': actualQuantity,
        'is_full_tank': isFullTank ? 1 : 0,
        'tank_level_after_pct': effectiveTankPct,
        'computed_distance': computedDistance,
        'computed_mileage': computedMileage,
        'mileage_accuracy': mileageAccuracy?.code,
        'is_mixed_fuel_interval': isMixedFuelInterval ? 1 : 0,
        'fuel_provider': fuelProvider?.code,
        'station_name': stationName,
        'notes': notes,
      };

  factory FuelLog.fromMap(Map<String, dynamic> map) => FuelLog(
        id: map['id'] as String,
        vehicleId: map['vehicle_id'] as String,
        filledAt: DateTime.fromMillisecondsSinceEpoch(map['filled_at'] as int),
        odometerKm: (map['odometer_km'] as num).toDouble(),
        fuelType: FuelType.fromCode(map['fuel_type'] as String),
        fuelUnit: map['fuel_unit'] as String,
        pricePerUnit: (map['price_per_unit'] as num).toDouble(),
        amountPaid: (map['amount_paid'] as num).toDouble(),
        expectedQuantity: (map['expected_quantity'] as num).toDouble(),
        actualQuantity: (map['actual_quantity'] as num).toDouble(),
        isFullTank: (map['is_full_tank'] as int? ?? 0) == 1,
        tankLevelAfterPct: (map['tank_level_after_pct'] as num?)?.toDouble(),
        computedDistance: (map['computed_distance'] as num?)?.toDouble(),
        computedMileage: (map['computed_mileage'] as num?)?.toDouble(),
        mileageAccuracy:
            MileageAccuracy.fromCode(map['mileage_accuracy'] as String?),
        isMixedFuelInterval: (map['is_mixed_fuel_interval'] as int? ?? 0) == 1,
        fuelProvider:
            FuelProvider.fromCode(map['fuel_provider'] as String?),
        stationName: map['station_name'] as String?,
        notes: map['notes'] as String?,
      );

  FuelLog copyWith({
    DateTime? filledAt,
    double? odometerKm,
    FuelType? fuelType,
    String? fuelUnit,
    double? pricePerUnit,
    double? amountPaid,
    double? expectedQuantity,
    double? actualQuantity,
    bool? isFullTank,
    double? tankLevelAfterPct,
    bool clearTankLevelAfterPct = false,
    double? computedDistance,
    double? computedMileage,
    MileageAccuracy? mileageAccuracy,
    bool clearComputed = false,
    bool? isMixedFuelInterval,
    FuelProvider? fuelProvider,
    bool clearFuelProvider = false,
    String? stationName,
    String? notes,
  }) {
    return FuelLog(
      id: id,
      vehicleId: vehicleId,
      filledAt: filledAt ?? this.filledAt,
      odometerKm: odometerKm ?? this.odometerKm,
      fuelType: fuelType ?? this.fuelType,
      fuelUnit: fuelUnit ?? this.fuelUnit,
      pricePerUnit: pricePerUnit ?? this.pricePerUnit,
      amountPaid: amountPaid ?? this.amountPaid,
      expectedQuantity: expectedQuantity ?? this.expectedQuantity,
      actualQuantity: actualQuantity ?? this.actualQuantity,
      isFullTank: isFullTank ?? this.isFullTank,
      tankLevelAfterPct: clearTankLevelAfterPct
          ? null
          : (tankLevelAfterPct ?? this.tankLevelAfterPct),
      computedDistance:
          clearComputed ? null : (computedDistance ?? this.computedDistance),
      computedMileage:
          clearComputed ? null : (computedMileage ?? this.computedMileage),
      mileageAccuracy:
          clearComputed ? null : (mileageAccuracy ?? this.mileageAccuracy),
      isMixedFuelInterval: isMixedFuelInterval ?? this.isMixedFuelInterval,
      fuelProvider:
          clearFuelProvider ? null : (fuelProvider ?? this.fuelProvider),
      stationName: stationName ?? this.stationName,
      notes: notes ?? this.notes,
    );
  }
}