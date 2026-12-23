import '../entities/fuel_log.dart';

class OdometerValidationException implements Exception {
  final String message;
  const OdometerValidationException(this.message);

  @override
  String toString() => message;
}

/// Option B Mileage Engine:
/// Trip Distance = Current Odometer - Previous Odometer
/// Fill Mileage  = Trip Distance / Actual Quantity Dispensed
/// Supports chronological recalculation on insert/edit/delete and dual-fuel interval tagging.
class MileageEngine {
  /// Validates a new or edited fuel entry against existing logs sorted chronologically.
  static void validateOdometerOrder({
    required List<FuelLog> existingLogs,
    required DateTime filledAt,
    required double odometerKm,
    String? editingLogId,
  }) {
    if (odometerKm <= 0) {
      throw const OdometerValidationException(
        'Odometer reading must be greater than zero.',
      );
    }

    final others = existingLogs.where((l) => l.id != editingLogId).toList()
      ..sort((a, b) {
        final cmp = a.filledAt.compareTo(b.filledAt);
        return cmp != 0 ? cmp : a.odometerKm.compareTo(b.odometerKm);
      });

    for (final log in others) {
      if (log.filledAt.isBefore(filledAt) && odometerKm <= log.odometerKm) {
        throw OdometerValidationException(
          'Odometer (${odometerKm.toStringAsFixed(1)}) must be greater than previous reading (${log.odometerKm.toStringAsFixed(1)}).',
        );
      }
      if (log.filledAt.isAfter(filledAt) && odometerKm >= log.odometerKm) {
        throw OdometerValidationException(
          'Odometer (${odometerKm.toStringAsFixed(1)}) must be less than later reading (${log.odometerKm.toStringAsFixed(1)}).',
        );
      }
    }
  }

  /// Recomputes distance, Option-B mileage, and mixed-fuel flags across all logs for a vehicle.
  static List<FuelLog> recalculateChain(List<FuelLog> rawLogs) {
    if (rawLogs.isEmpty) return const [];

    final sorted = List<FuelLog>.from(rawLogs)
      ..sort((a, b) {
        final cmp = a.filledAt.compareTo(b.filledAt);
        return cmp != 0 ? cmp : a.odometerKm.compareTo(b.odometerKm);
      });

    final List<FuelLog> result = [];
    for (int i = 0; i < sorted.length; i++) {
      final current = sorted[i];
      if (i == 0) {
        // Baseline entry establishes starting odometer
        result.add(current.copyWith(clearComputed: true, isMixedFuelInterval: false));
        continue;
      }

      final previous = sorted[i - 1];
      final distance = current.odometerKm - previous.odometerKm;
      final bool mixed = current.fuelType != previous.fuelType;

      if (distance > 0 && current.actualQuantity > 0) {
        final mileage = distance / current.actualQuantity;
        result.add(
          current.copyWith(
            computedDistance: double.parse(distance.toStringAsFixed(2)),
            computedMileage: double.parse(mileage.toStringAsFixed(2)),
            isMixedFuelInterval: mixed,
          ),
        );
      } else {
        result.add(current.copyWith(clearComputed: true, isMixedFuelInterval: mixed));
      }
    }
    return result;
  }
}
