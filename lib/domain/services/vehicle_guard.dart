import '../../core/constants/app_constants.dart';
import '../entities/vehicle.dart';

class VehicleValidationException implements Exception {
  final String message;
  const VehicleValidationException(this.message);

  @override
  String toString() => message;
}

class VehicleGuard {
  static void validateCanAdd({
    required int currentVehicleCount,
    required String name,
    required FuelType primaryFuel,
    FuelType? secondaryFuel,
    double? primaryTankCapacity,
    double? secondaryTankCapacity,
    required double initialOdometer,
  }) {
    if (currentVehicleCount >= AppConstants.maxVehicles) {
      throw const VehicleValidationException(
        'Maximum limit of ${AppConstants.maxVehicles} vehicles reached. Remove an existing vehicle to add a new one.',
      );
    }
    validateFields(
      name: name,
      primaryFuel: primaryFuel,
      secondaryFuel: secondaryFuel,
      primaryTankCapacity: primaryTankCapacity,
      secondaryTankCapacity: secondaryTankCapacity,
      initialOdometer: initialOdometer,
    );
  }

  static void validateFields({
    required String name,
    required FuelType primaryFuel,
    FuelType? secondaryFuel,
    double? primaryTankCapacity,
    double? secondaryTankCapacity,
    required double initialOdometer,
  }) {
    if (name.trim().isEmpty) {
      throw const VehicleValidationException('Vehicle name is required.');
    }
    if (initialOdometer < 0) {
      throw const VehicleValidationException(
          'Odometer reading cannot be negative.');
    }
    if (secondaryFuel != null && secondaryFuel == primaryFuel) {
      throw const VehicleValidationException(
        'Secondary fuel must be different from primary fuel.',
      );
    }
    if (primaryTankCapacity != null && primaryTankCapacity <= 0) {
      throw const VehicleValidationException(
        'Primary tank capacity must be greater than zero.',
      );
    }
    if (secondaryTankCapacity != null && secondaryTankCapacity <= 0) {
      throw const VehicleValidationException(
        'Secondary tank capacity must be greater than zero.',
      );
    }
  }
}