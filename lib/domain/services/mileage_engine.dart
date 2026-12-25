import '../entities/fuel_log.dart';
import '../entities/vehicle.dart';

class OdometerValidationException implements Exception {
  final String message;
  const OdometerValidationException(this.message);

  @override
  String toString() => message;
}

/// 3-Tier Hybrid Mileage Engine:
/// - Tier 1 (Exact): Full-Tank to Full-Tank chaining (accumulates intermediate partial fills).
/// - Tier 2 (Est.): Tank Capacity + consecutive Tank % after fill (with noise safety clamp).
/// - Tier 3 (Approx.): Rolling Option-B fallback (incremental distance / current quantity).
///
/// Incremental `computedDistance` is always O_i - O_{i-1} so total/monthly distance charts
/// never double-count across partial + full-tank chains.
class MileageEngine {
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
      ..sort((a, b) => a.filledAt.compareTo(b.filledAt));

    FuelLog? before;
    FuelLog? after;

    for (final log in others) {
      if (!log.filledAt.isAfter(filledAt)) {
        before = log;
      } else {
        after = log;
        break;
      }
    }

    if (before != null && odometerKm < before.odometerKm) {
      throw OdometerValidationException(
        'Odometer ($odometerKm) cannot be less than previous reading (${before.odometerKm}).',
      );
    }
    if (after != null && odometerKm > after.odometerKm) {
      throw OdometerValidationException(
        'Odometer ($odometerKm) cannot exceed next recorded reading (${after.odometerKm}).',
      );
    }
  }

  static List<FuelLog> recalculateChain(
    List<FuelLog> logs, {
    Vehicle? vehicle,
  }) {
    if (logs.isEmpty) return const [];

    final sorted = List<FuelLog>.from(logs)
      ..sort((a, b) {
        final cmp = a.filledAt.compareTo(b.filledAt);
        return cmp != 0 ? cmp : a.odometerKm.compareTo(b.odometerKm);
      });

    final List<FuelLog> result = [];

    for (int i = 0; i < sorted.length; i++) {
      final curr = sorted[i];

      if (i == 0) {
        result.add(curr.copyWith(clearComputed: true, isMixedFuelInterval: false));
        continue;
      }

      final prev = sorted[i - 1];
      final stepDistance = curr.odometerKm - prev.odometerKm;
      final isStepMixed = curr.fuelType != prev.fuelType;

      if (stepDistance <= 0 || curr.actualQuantity <= 0) {
        result.add(
          curr.copyWith(
            clearComputed: true,
            isMixedFuelInterval: isStepMixed,
          ),
        );
        continue;
      }

      final roundedStepDistance =
          double.parse(stepDistance.toStringAsFixed(2));

      // --- TIER 1: Exact Full-Tank Chaining ---
      if (curr.isFullTank) {
        int anchorIdx = -1;
        for (int j = i - 1; j >= 0; j--) {
          if (sorted[j].isFullTank && sorted[j].fuelType == curr.fuelType) {
            anchorIdx = j;
            break;
          }
        }

        if (anchorIdx >= 0) {
          bool hasOtherFuelInWindow = false;
          double cycleFuelQty = 0;

          for (int k = anchorIdx + 1; k <= i; k++) {
            if (sorted[k].fuelType != curr.fuelType) {
              hasOtherFuelInWindow = true;
            } else {
              cycleFuelQty += sorted[k].actualQuantity;
            }
          }

          final cycleDistance = curr.odometerKm - sorted[anchorIdx].odometerKm;

          if (!hasOtherFuelInWindow && cycleDistance > 0 && cycleFuelQty > 0) {
            final exactMileage = cycleDistance / cycleFuelQty;
            result.add(
              curr.copyWith(
                computedDistance: roundedStepDistance,
                computedMileage: double.parse(exactMileage.toStringAsFixed(2)),
                mileageAccuracy: MileageAccuracy.exact,
                isMixedFuelInterval: false,
              ),
            );
            continue;
          }
        }
      }

      // --- TIER 2: Tank Capacity + Consecutive Gauge % Estimate ---
      final tankCapacity = vehicle?.tankCapacityFor(curr.fuelType);
      final prevPct = prev.effectiveTankPct;
      final currPct = curr.effectiveTankPct;

      if (!isStepMixed &&
          tankCapacity != null &&
          tankCapacity > 0 &&
          prevPct != null &&
          currPct != null) {
        final estimatedFuel =
            curr.actualQuantity + tankCapacity * ((prevPct - currPct) / 100.0);

        // Safety clamp: reject impossible/high-noise gauge readings
        if (estimatedFuel > 0.2 * curr.actualQuantity) {
          final estMileage = stepDistance / estimatedFuel;
          result.add(
            curr.copyWith(
              computedDistance: roundedStepDistance,
              computedMileage: double.parse(estMileage.toStringAsFixed(2)),
              mileageAccuracy: MileageAccuracy.gaugeEstimate,
              isMixedFuelInterval: false,
            ),
          );
          continue;
        }
      }

      // --- TIER 3: Rolling Fallback (Option B) ---
      final rollingMileage = stepDistance / curr.actualQuantity;
      result.add(
        curr.copyWith(
          computedDistance: roundedStepDistance,
          computedMileage: double.parse(rollingMileage.toStringAsFixed(2)),
          mileageAccuracy: MileageAccuracy.rolling,
          isMixedFuelInterval: isStepMixed,
        ),
      );
    }

    return result;
  }
}