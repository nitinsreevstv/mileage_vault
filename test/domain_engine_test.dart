import 'package:flutter_test/flutter_test.dart';
import 'package:mileage_vault/domain/entities/fuel_log.dart';
import 'package:mileage_vault/domain/entities/service_record.dart';
import 'package:mileage_vault/domain/entities/vehicle.dart';
import 'package:mileage_vault/domain/services/analytics_aggregator.dart';
import 'package:mileage_vault/domain/services/mileage_engine.dart';
import 'package:mileage_vault/domain/services/pump_verification_calculator.dart';
import 'package:mileage_vault/domain/services/vehicle_guard.dart';

void main() {
  group('VehicleGuard (Max 3 Vehicles & Dual Fuel)', () {
    test('allows up to 3 vehicles and blocks 4th', () {
      expect(
        () => VehicleGuard.validateCanAdd(
          currentVehicleCount: 2,
          name: 'Swift VXi',
          primaryFuel: FuelType.petrol,
          secondaryFuel: FuelType.cng,
          initialOdometer: 12000,
        ),
        returnsNormally,
      );

      expect(
        () => VehicleGuard.validateCanAdd(
          currentVehicleCount: 3,
          name: 'Fourth Car',
          primaryFuel: FuelType.diesel,
          initialOdometer: 0,
        ),
        throwsA(isA<VehicleValidationException>()),
      );
    });

    test('rejects identical primary and secondary fuel', () {
      expect(
        () => VehicleGuard.validateFields(
          name: 'Invalid Dual',
          primaryFuel: FuelType.petrol,
          secondaryFuel: FuelType.petrol,
          initialOdometer: 100,
        ),
        throwsA(isA<VehicleValidationException>()),
      );
    });
  });

  group('PumpVerificationCalculator', () {
    test('calculates expected quantity and flags short dispense', () {
      final result = PumpVerificationCalculator.verify(
        pricePerUnit: 100.0,
        amountPaid: 1000.0,
        actualMeterQuantity: 9.85,
      );
      expect(result.expectedQuantity, 10.0);
      expect(result.quantityDifference, -0.15);
      expect(result.monetaryDifference, -15.0);
      expect(result.isShortDispensed, isTrue);
    });
  });

  group('MileageEngine (Option B + Dual Fuel)', () {
    test('computes baseline, Option-B mileage, and mixed fuel tags', () {
      final logs = [
        FuelLog(
          id: '1',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 1),
          odometerKm: 10000,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 1000,
          expectedQuantity: 10,
          actualQuantity: 10,
        ),
        FuelLog(
          id: '2',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 10),
          odometerKm: 10200,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 1000,
          expectedQuantity: 10,
          actualQuantity: 10,
        ),
        FuelLog(
          id: '3',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 20),
          odometerKm: 10440,
          fuelType: FuelType.cng,
          fuelUnit: 'kg',
          pricePerUnit: 80,
          amountPaid: 640,
          expectedQuantity: 8,
          actualQuantity: 8,
        ),
      ];

      final chain = MileageEngine.recalculateChain(logs);
      expect(chain[0].computedMileage, isNull);
      expect(chain[1].computedDistance, 200);
      expect(chain[1].computedMileage, 20.0);
      expect(chain[1].isMixedFuelInterval, isFalse);
      expect(chain[2].computedDistance, 240);
      expect(chain[2].computedMileage, 30.0);
      expect(chain[2].isMixedFuelInterval, isTrue);
    });

    test('blocks non-monotonic odometer entries', () {
      final existing = [
        FuelLog(
          id: '1',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 1),
          odometerKm: 10500,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 500,
          expectedQuantity: 5,
          actualQuantity: 5,
        ),
      ];
      expect(
        () => MileageEngine.validateOdometerOrder(
          existingLogs: existing,
          filledAt: DateTime(2026, 1, 5),
          odometerKm: 10400,
        ),
        throwsA(isA<OdometerValidationException>()),
      );
    });
  });

  group('AnalyticsAggregator', () {
    test('computes fuel cost/km and total cost/km accurately', () {
      final chain = MileageEngine.recalculateChain([
        FuelLog(
          id: '1',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 6, 1),
          odometerKm: 1000,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 1000,
          expectedQuantity: 10,
          actualQuantity: 10,
        ),
        FuelLog(
          id: '2',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 6, 10),
          odometerKm: 1200,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 1000,
          expectedQuantity: 10,
          actualQuantity: 10,
        ),
      ]);

      final services = [
        ServiceRecord(
          id: 's1',
          vehicleId: 'v1',
          servicedAt: DateTime(2026, 6, 5),
          odometerKm: 1100,
          serviceCenter: 'Authorized Care',
          totalCost: 1000,
        ),
      ];

      final snap = AnalyticsAggregator.compute(
        allFuelLogs: chain,
        allServiceRecords: services,
        timeframe: AnalyticsTimeframe.allTime,
        nowOverride: DateTime(2026, 6, 15),
      );

      expect(snap.totalDistanceKm, 200.0);
      expect(snap.totalFuelSpend, 2000.0);
      expect(snap.totalServiceSpend, 1000.0);
      expect(snap.fuelCostPerKm, 10.0);
      expect(snap.totalCostPerKm, 15.0);
    });
  });
}
