enum VehicleType {
  car('CAR', 'Car'),
  bike('BIKE', 'Bike'),
  // scooter('SCOOTER', 'Scooter'),
  // other('OTHER', 'Other');

  final String code;
  final String label;
  const VehicleType(this.code, this.label);

  static VehicleType fromCode(String code) {
    if (code == 'SCOOTER') return VehicleType.bike;
    return VehicleType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => VehicleType.car,
    );
  }
}

enum FuelType {
  petrol('PETROL', 'Petrol', 'L'),
  diesel('DIESEL', 'Diesel', 'L'),
  cng('CNG', 'CNG', 'kg');

  final String code;
  final String label;
  final String defaultUnit;
  const FuelType(this.code, this.label, this.defaultUnit);

  static FuelType fromCode(String code) {
    return FuelType.values.firstWhere(
      (e) => e.code == code,
      orElse: () => FuelType.petrol,
    );
  }
}

class Vehicle {
  final String id;
  final String name;
  final VehicleType vehicleType;
  final String? registrationNo;
  final FuelType primaryFuel;
  final FuelType? secondaryFuel;
  final double? primaryTankCapacity;
  final double? secondaryTankCapacity;
  final double initialOdometer;
  final DateTime createdAt;

  const Vehicle({
    required this.id,
    required this.name,
    required this.vehicleType,
    this.registrationNo,
    required this.primaryFuel,
    this.secondaryFuel,
    this.primaryTankCapacity,
    this.secondaryTankCapacity,
    required this.initialOdometer,
    required this.createdAt,
  });

  bool get isDualFuel => secondaryFuel != null && secondaryFuel != primaryFuel;

  List<FuelType> get supportedFuels =>
      isDualFuel ? [primaryFuel, secondaryFuel!] : [primaryFuel];

  double? tankCapacityFor(FuelType fuel) {
    if (fuel == primaryFuel) return primaryTankCapacity;
    if (fuel == secondaryFuel) return secondaryTankCapacity;
    return null;
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'name': name,
        'vehicle_type': vehicleType.code,
        'registration_no': registrationNo,
        'primary_fuel': primaryFuel.code,
        'secondary_fuel': secondaryFuel?.code,
        'primary_tank_capacity': primaryTankCapacity,
        'secondary_tank_capacity': secondaryTankCapacity,
        'initial_odometer': initialOdometer,
        'created_at': createdAt.millisecondsSinceEpoch,
      };

  factory Vehicle.fromMap(Map<String, dynamic> map) => Vehicle(
        id: map['id'] as String,
        name: map['name'] as String,
        vehicleType: VehicleType.fromCode(map['vehicle_type'] as String),
        registrationNo: map['registration_no'] as String?,
        primaryFuel: FuelType.fromCode(map['primary_fuel'] as String),
        secondaryFuel: map['secondary_fuel'] != null
            ? FuelType.fromCode(map['secondary_fuel'] as String)
            : null,
        primaryTankCapacity:
            (map['primary_tank_capacity'] as num?)?.toDouble(),
        secondaryTankCapacity:
            (map['secondary_tank_capacity'] as num?)?.toDouble(),
        initialOdometer: (map['initial_odometer'] as num).toDouble(),
        createdAt: DateTime.fromMillisecondsSinceEpoch(map['created_at'] as int),
      );

  Vehicle copyWith({
    String? name,
    VehicleType? vehicleType,
    String? registrationNo,
    FuelType? primaryFuel,
    FuelType? secondaryFuel,
    bool clearSecondaryFuel = false,
    double? primaryTankCapacity,
    double? secondaryTankCapacity,
    bool clearSecondaryTankCapacity = false,
    double? initialOdometer,
  }) {
    return Vehicle(
      id: id,
      name: name ?? this.name,
      vehicleType: vehicleType ?? this.vehicleType,
      registrationNo: registrationNo ?? this.registrationNo,
      primaryFuel: primaryFuel ?? this.primaryFuel,
      secondaryFuel:
          clearSecondaryFuel ? null : (secondaryFuel ?? this.secondaryFuel),
      primaryTankCapacity: primaryTankCapacity ?? this.primaryTankCapacity,
      secondaryTankCapacity: (clearSecondaryFuel || clearSecondaryTankCapacity)
          ? null
          : (secondaryTankCapacity ?? this.secondaryTankCapacity),
      initialOdometer: initialOdometer ?? this.initialOdometer,
      createdAt: createdAt,
    );
  }
}
