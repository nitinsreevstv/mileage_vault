import 'package:flutter_test/flutter_test.dart';
import 'package:mileage_vault/domain/entities/challan_record.dart';
import 'package:mileage_vault/domain/entities/fastag_recharge.dart';
import 'package:mileage_vault/domain/entities/fuel_log.dart';
import 'package:mileage_vault/domain/entities/fuel_provider.dart';
import 'package:mileage_vault/domain/entities/insurance_record.dart';
import 'package:mileage_vault/domain/entities/service_record.dart';
import 'package:mileage_vault/domain/entities/vehicle.dart';
import 'package:mileage_vault/domain/services/analytics_aggregator.dart';
import 'package:mileage_vault/domain/services/mileage_engine.dart';
import 'package:mileage_vault/domain/services/pump_verification_calculator.dart';
import 'package:mileage_vault/domain/services/vehicle_guard.dart';
import 'package:mileage_vault/data/services/notification_service.dart';
import 'package:mileage_vault/domain/entities/puc_record.dart';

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

  group('InsuranceRecord Expiry Status', () {
    test('classifies Active, Expiring Soon (<=30d), and Expired properly', () {
      final today = DateTime(2026, 6, 1);

      final active = InsuranceRecord(
        id: 'i1',
        vehicleId: 'v1',
        companyName: 'HDFC ERGO',
        insuranceType: InsuranceType.comprehensive,
        amount: 12000,
        startDate: DateTime(2026, 1, 1),
        expiryDate: DateTime(2026, 12, 31),
      );
      expect(active.status(referenceDate: today), InsuranceStatus.active);

      final soon = InsuranceRecord(
        id: 'i2',
        vehicleId: 'v1',
        companyName: 'Acko',
        insuranceType: InsuranceType.zeroDep,
        amount: 9500,
        startDate: DateTime(2025, 6, 20),
        expiryDate: DateTime(2026, 6, 20),
      );
      expect(soon.status(referenceDate: today), InsuranceStatus.expiringSoon);
      expect(soon.daysRemaining(referenceDate: today), 19);

      final expired = InsuranceRecord(
        id: 'i3',
        vehicleId: 'v1',
        companyName: 'ICICI Lombard',
        insuranceType: InsuranceType.thirdParty,
        amount: 4500,
        startDate: DateTime(2025, 5, 1),
        expiryDate: DateTime(2026, 5, 1),
      );
      expect(expired.status(referenceDate: today), InsuranceStatus.expired);
    });
  });

  group('AnalyticsAggregator (Option A — Full Ownership Cost)', () {
    test('includes Fuel, Service, Insurance, FASTag & Paid Challans in Total Cost/km', () {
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

      final insurances = [
        InsuranceRecord(
          id: 'i1',
          vehicleId: 'v1',
          companyName: 'HDFC ERGO',
          insuranceType: InsuranceType.comprehensive,
          amount: 400,
          startDate: DateTime(2026, 6, 2),
          expiryDate: DateTime(2027, 6, 1),
        ),
      ];

      final fastags = [
        FastagRecharge(
          id: 'f1',
          vehicleId: 'v1',
          rechargedAt: DateTime(2026, 6, 6),
          amount: 400,
          provider: 'ICICI Bank',
        ),
      ];

      final challans = [
        ChallanRecord(
          id: 'c1',
          vehicleId: 'v1',
          paidAt: DateTime(2026, 6, 8),
          amount: 200,
          reason: 'Wrong Parking',
          place: 'City Center',
        ),
      ];

      final snap = AnalyticsAggregator.compute(
        allFuelLogs: chain,
        allServiceRecords: services,
        allInsuranceRecords: insurances,
        allChallanRecords: challans,
        allFastagRecharges: fastags,
        timeframe: AnalyticsTimeframe.allTime,
        nowOverride: DateTime(2026, 6, 15),
      );

      expect(snap.totalDistanceKm, 200.0);
      expect(snap.totalFuelSpend, 2000.0);
      expect(snap.totalServiceSpend, 1000.0);
      expect(snap.totalInsuranceSpend, 400.0);
      expect(snap.totalFastagSpend, 400.0);
      expect(snap.totalChallanSpend, 200.0);
      expect(snap.totalSpend, 4000.0);
      expect(snap.fuelCostPerKm, 10.0);
      expect(snap.totalCostPerKm, 20.0);
      expect(snap.latestInsurance?.companyName, 'HDFC ERGO');
    });
  });
  group('Pro Analytics (Usage Pace, Delta & Maintenance Tracker)', () {
    test('computes usage pace, mileage delta, and since-last-changed parts', () {
      final chain = MileageEngine.recalculateChain([
        FuelLog(
          id: '1',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 5, 1),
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
          filledAt: DateTime(2026, 5, 11),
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
          filledAt: DateTime(2026, 5, 21),
          odometerKm: 10440,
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
          servicedAt: DateTime(2026, 5, 6),
          odometerKm: 10100,
          serviceCenter: 'Authorized Care',
          totalCost: 2500,
          parts: const [
            ServicePart(
              id: 'p1',
              serviceId: 's1',
              partName: 'Engine Oil',
              actionType: PartActionType.replaced,
            ),
            ServicePart(
              id: 'p2',
              serviceId: 's1',
              partName: 'Air Filter',
              actionType: PartActionType.cleaned,
            ),
          ],
        ),
      ];

      final snap = AnalyticsAggregator.compute(
        allFuelLogs: chain,
        allServiceRecords: services,
        timeframe: AnalyticsTimeframe.allTime,
        nowOverride: DateTime(2026, 5, 26),
      );

      expect(snap.latestOdometerKm, 10440.0);
      expect(snap.overallAverageMileage, 22.0);
      expect(snap.lastFillMileage, 24.0);
      expect(snap.mileageDeltaFromAvg, 2.0);
      expect(snap.usagePace, isNotNull);
      expect(snap.usagePace!.avgKmPerDay, 22.0);
      expect(snap.usagePace!.avgDaysBetweenFills, 10.0);
      expect(snap.usagePace!.estimatedMonthlyFuelCost, 3000.0);
      expect(snap.maintenanceTrackers.length, 1);
      expect(snap.maintenanceTrackers.first.partName, 'Engine Oil');
      expect(snap.maintenanceTrackers.first.kmSinceChanged, 340.0);
      expect(snap.maintenanceTrackers.first.daysSinceChanged, 20);
    });
  });

  group('3-Tier Hybrid MileageEngine', () {
    test('Tier 1 chains partial fills between Full Tanks without double-counting distance', () {
      final logs = [
        FuelLog(
          id: 'f1',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 1),
          odometerKm: 1000,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 3000,
          expectedQuantity: 30,
          actualQuantity: 30,
          isFullTank: true,
        ),
        FuelLog(
          id: 'f2',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 10),
          odometerKm: 1150,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 500,
          expectedQuantity: 5,
          actualQuantity: 5,
          isFullTank: false,
        ),
        FuelLog(
          id: 'f3',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 20),
          odometerKm: 1350,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 1500,
          expectedQuantity: 15,
          actualQuantity: 15,
          isFullTank: true,
        ),
      ];

      final chain = MileageEngine.recalculateChain(logs);
      expect(chain[0].computedMileage, isNull);
      expect(chain[1].computedDistance, 150.0);
      expect(chain[1].mileageAccuracy, MileageAccuracy.rolling);

      // Cycle: 350 km / (5 + 15 L) = 17.5 km/L Exact; incremental distance stays 200 km
      expect(chain[2].computedDistance, 200.0);
      expect(chain[2].computedMileage, 17.5);
      expect(chain[2].mileageAccuracy, MileageAccuracy.exact);
      expect(chain[2].isMixedFuelInterval, isFalse);
    });

    test('Tier 2 estimates from tank % + capacity and falls back on noisy clamp', () {
      final vehicle = Vehicle(
        id: 'v1',
        name: 'Baleno',
        vehicleType: VehicleType.car,
        primaryFuel: FuelType.petrol,
        primaryTankCapacity: 40.0,
        initialOdometer: 1000,
        createdAt: DateTime(2026, 1, 1),
      );

      final logs = [
        FuelLog(
          id: 'g1',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 1),
          odometerKm: 1000,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 2000,
          expectedQuantity: 20,
          actualQuantity: 20,
          tankLevelAfterPct: 75,
        ),
        FuelLog(
          id: 'g2',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 10),
          odometerKm: 1200,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 1000,
          expectedQuantity: 10,
          actualQuantity: 10,
          tankLevelAfterPct: 50,
        ),
        FuelLog(
          id: 'g3',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 15),
          odometerKm: 1260,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 500,
          expectedQuantity: 5,
          actualQuantity: 5,
          tankLevelAfterPct: 75, // Implies -5L consumed -> triggers safety clamp
        ),
      ];

      final chain = MileageEngine.recalculateChain(logs, vehicle: vehicle);
      // g2: F_est = 10 + 40*(0.75-0.50) = 20L -> 200/20 = 10.0 km/L (Est.)
      expect(chain[1].computedMileage, 10.0);
      expect(chain[1].mileageAccuracy, MileageAccuracy.gaugeEstimate);

      // g3: clamped -> falls back to Tier 3 rolling (60 / 5 = 12.0 km/L)
      expect(chain[2].computedMileage, 12.0);
      expect(chain[2].mileageAccuracy, MileageAccuracy.rolling);
    });

    test('Dual-fuel guard prevents false Exact tag when another fuel was filled in between', () {
      final logs = [
        FuelLog(
          id: 'd1',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 1),
          odometerKm: 1000,
          fuelType: FuelType.cng,
          fuelUnit: 'kg',
          pricePerUnit: 80,
          amountPaid: 640,
          expectedQuantity: 8,
          actualQuantity: 8,
          isFullTank: true,
        ),
        FuelLog(
          id: 'd2',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 5),
          odometerKm: 1100,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 500,
          expectedQuantity: 5,
          actualQuantity: 5,
          isFullTank: false,
        ),
        FuelLog(
          id: 'd3',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 1, 12),
          odometerKm: 1250,
          fuelType: FuelType.cng,
          fuelUnit: 'kg',
          pricePerUnit: 80,
          amountPaid: 560,
          expectedQuantity: 7,
          actualQuantity: 7,
          isFullTank: true,
        ),
      ];

      final chain = MileageEngine.recalculateChain(logs);
      expect(chain[2].isMixedFuelInterval, isTrue);
      expect(chain[2].mileageAccuracy, MileageAccuracy.rolling);
      expect(chain[2].computedDistance, 150.0);
      expect(chain[2].computedMileage, 21.43);
    });
  });
  group('PUC Analytics & Flexible Notification Offsets', () {
    test('tracks PUC status and includes PUC fee in total ownership spend', () {
      final refDate = DateTime(2026, 6, 1);
      final expiringPuc = PucRecord(
        id: 'puc1',
        vehicleId: 'v1',
        testDate: DateTime(2026, 5, 1),
        expiryDate: DateTime(2026, 6, 15),
        fee: 120.0,
        certificateNumber: 'PUC9988',
      );
      final expiredPuc = PucRecord(
        id: 'puc0',
        vehicleId: 'v1',
        testDate: DateTime(2025, 11, 1),
        expiryDate: DateTime(2026, 5, 1),
        fee: 100.0,
      );

      expect(expiringPuc.status(referenceDate: refDate), PucStatus.expiringSoon);
      expect(expiringPuc.daysRemaining(referenceDate: refDate), 14);
      expect(expiredPuc.status(referenceDate: refDate), PucStatus.expired);

      final snap = AnalyticsAggregator.compute(
        allFuelLogs: const [],
        allServiceRecords: const [],
        allPucRecords: [expiredPuc, expiringPuc],
        timeframe: AnalyticsTimeframe.threeMonths,
        nowOverride: refDate,
      );

      expect(snap.latestPuc?.id, 'puc1');
      expect(snap.totalPucSpend, 120.0);
      expect(snap.totalSpend, 120.0);
    });

    test('computes deduplicated reminder offsets for 1M / 1W / 1D & repeats', () {
      expect(
        NotificationService.buildReminderOffsets(
          oneMonthBefore: true,
          oneWeekBefore: true,
          oneDayBefore: true,
          repeat: ReminderRepeat.exactOnly,
        ),
        [30, 7, 1],
      );

      expect(
        NotificationService.buildReminderOffsets(
          oneMonthBefore: true,
          oneWeekBefore: false,
          oneDayBefore: true,
          repeat: ReminderRepeat.dailyLastWeek,
        ),
        [30, 7, 6, 5, 4, 3, 2, 1],
      );

      expect(
        NotificationService.buildReminderOffsets(
          oneMonthBefore: false,
          oneWeekBefore: true,
          oneDayBefore: false,
          repeat: ReminderRepeat.weekly,
        ),
        [28, 21, 14, 7, 1],
      );
    });
  });
  group('Fuel Provider Analytics & Fixed Brand Colors', () {
    test('keeps permanent brand colors and filters CNG utilities properly', () {
      expect(FuelProvider.indianOil.colorValue, 0xFFDC2626);
      expect(FuelProvider.jioBp.colorValue, 0xFF16A34A);

      final petrolProviders = FuelProvider.forFuel(FuelType.petrol);
      expect(petrolProviders.contains(FuelProvider.indianOil), isTrue);
      expect(petrolProviders.contains(FuelProvider.shell), isTrue);
      expect(petrolProviders.contains(FuelProvider.igl), isFalse);

      final cngProviders = FuelProvider.forFuel(FuelType.cng);
      expect(cngProviders.contains(FuelProvider.igl), isTrue);
      expect(cngProviders.contains(FuelProvider.adaniTotal), isTrue);
      expect(cngProviders.contains(FuelProvider.shell), isFalse);
    });

    test('aggregates spend, litres/kg, share % and frequency per provider', () {
      final chain = MileageEngine.recalculateChain([
        FuelLog(
          id: 'p1',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 6, 1),
          odometerKm: 1000,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 1000,
          expectedQuantity: 10,
          actualQuantity: 10,
          fuelProvider: FuelProvider.indianOil,
        ),
        FuelLog(
          id: 'p2',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 6, 10),
          odometerKm: 1200,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 1000,
          expectedQuantity: 10,
          actualQuantity: 10,
          fuelProvider: FuelProvider.indianOil,
        ),
        FuelLog(
          id: 'p3',
          vehicleId: 'v1',
          filledAt: DateTime(2026, 6, 20),
          odometerKm: 1440,
          fuelType: FuelType.petrol,
          fuelUnit: 'L',
          pricePerUnit: 100,
          amountPaid: 2000,
          expectedQuantity: 20,
          actualQuantity: 20,
          fuelProvider: FuelProvider.jioBp,
        ),
      ]);

      final snap = AnalyticsAggregator.compute(
        allFuelLogs: chain,
        allServiceRecords: const [],
        timeframe: AnalyticsTimeframe.allTime,
        nowOverride: DateTime(2026, 6, 25),
      );

      expect(snap.providerMetrics.length, 2);

      final iocl = snap.providerMetrics
          .firstWhere((m) => m.provider == FuelProvider.indianOil);
      final jio = snap.providerMetrics
          .firstWhere((m) => m.provider == FuelProvider.jioBp);

      expect(iocl.totalSpend, 2000.0);
      expect(iocl.totalLitres, 20.0);
      expect(iocl.fillCount, 2);
      expect(iocl.spendSharePct, 50.0);
      expect(iocl.visitSharePct, 66.7);

      expect(jio.totalSpend, 2000.0);
      expect(jio.totalLitres, 20.0);
      expect(jio.fillCount, 1);
      expect(jio.spendSharePct, 50.0);
      expect(jio.visitSharePct, 33.3);
      expect(jio.avgMileage, 12.0);
    });
  });
}
