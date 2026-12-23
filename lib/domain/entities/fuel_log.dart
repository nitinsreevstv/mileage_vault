import 'vehicle.dart';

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
  final double? computedDistance;
  final double? computedMileage;
  final bool isMixedFuelInterval;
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
    this.computedDistance,
    this.computedMileage,
    this.isMixedFuelInterval = false,
    this.stationName,
    this.notes,
  });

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
        'computed_distance': computedDistance,
        'computed_mileage': computedMileage,
        'is_mixed_fuel_interval': isMixedFuelInterval ? 1 : 0,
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
        computedDistance: (map['computed_distance'] as num?)?.toDouble(),
        computedMileage: (map['computed_mileage'] as num?)?.toDouble(),
        isMixedFuelInterval: (map['is_mixed_fuel_interval'] as int? ?? 0) == 1,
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
    double? computedDistance,
    double? computedMileage,
    bool clearComputed = false,
    bool? isMixedFuelInterval,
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
      computedDistance:
          clearComputed ? null : (computedDistance ?? this.computedDistance),
      computedMileage:
          clearComputed ? null : (computedMileage ?? this.computedMileage),
      isMixedFuelInterval: isMixedFuelInterval ?? this.isMixedFuelInterval,
      stationName: stationName ?? this.stationName,
      notes: notes ?? this.notes,
    );
  }
}
