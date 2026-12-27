import '../entities/challan_record.dart';
import '../entities/fastag_recharge.dart';
import '../entities/fuel_log.dart';
import '../entities/fuel_provider.dart';
import '../entities/insurance_record.dart';
import '../entities/puc_record.dart';
import '../entities/service_record.dart';
import '../entities/vehicle.dart';

enum AnalyticsTimeframe {
  threeMonths('3M', 90),
  sixMonths('6M', 180),
  oneYear('1Y', 365),
  allTime('All', null);

  final String label;
  final int? days;
  const AnalyticsTimeframe(this.label, this.days);
}

class MonthlyMetrics {
  final int year;
  final int month;
  final double fuelSpend;
  final double serviceSpend;
  final double insuranceSpend;
  final double fastagSpend;
  final double challanSpend;
  final double pucSpend;
  final double distanceKm;

  const MonthlyMetrics({
    required this.year,
    required this.month,
    required this.fuelSpend,
    required this.serviceSpend,
    required this.insuranceSpend,
    required this.fastagSpend,
    required this.challanSpend,
    this.pucSpend = 0,
    required this.distanceKm,
  });

  double get otherSpend =>
      insuranceSpend + fastagSpend + challanSpend + pucSpend;
  double get totalSpend =>
      fuelSpend +
      serviceSpend +
      insuranceSpend +
      fastagSpend +
      challanSpend +
      pucSpend;
}

class YearlyMetrics {
  final int year;
  final double fuelSpend;
  final double serviceSpend;
  final double insuranceSpend;
  final double fastagSpend;
  final double challanSpend;
  final double pucSpend;
  final double distanceKm;
  final int fillCount;
  final int serviceCount;

  const YearlyMetrics({
    required this.year,
    required this.fuelSpend,
    required this.serviceSpend,
    required this.insuranceSpend,
    required this.fastagSpend,
    required this.challanSpend,
    this.pucSpend = 0,
    required this.distanceKm,
    required this.fillCount,
    required this.serviceCount,
  });

  double get totalSpend =>
      fuelSpend +
      serviceSpend +
      insuranceSpend +
      fastagSpend +
      challanSpend +
      pucSpend;
}

class UsagePaceMetrics {
  final double avgKmPerDay;
  final double avgDaysBetweenFills;
  final double estimatedMonthlyFuelCost;
  final int trackedDays;

  const UsagePaceMetrics({
    required this.avgKmPerDay,
    required this.avgDaysBetweenFills,
    required this.estimatedMonthlyFuelCost,
    required this.trackedDays,
  });
}

class PartMaintenanceStatus {
  final String partName;
  final DateTime lastChangedAt;
  final double lastChangedOdometer;
  final double? kmSinceChanged;
  final int daysSinceChanged;

  const PartMaintenanceStatus({
    required this.partName,
    required this.lastChangedAt,
    required this.lastChangedOdometer,
    this.kmSinceChanged,
    required this.daysSinceChanged,
  });
}

class VehicleComparisonItem {
  final Vehicle vehicle;
  final double totalSpend;
  final double totalDistanceKm;
  final double? overallMileage;
  final double? fuelCostPerKm;
  final double? totalCostPerKm;

  const VehicleComparisonItem({
    required this.vehicle,
    required this.totalSpend,
    required this.totalDistanceKm,
    this.overallMileage,
    this.fuelCostPerKm,
    this.totalCostPerKm,
  });
}

class FuelProviderMetrics {
  final FuelProvider provider;
  final double totalSpend;
  final double totalLitres;
  final double totalKg;
  final int fillCount;
  final double spendSharePct;
  final double visitSharePct;
  final double avgSpendPerFill;
  final double? avgMileage;
  final DateTime lastFilledAt;

  const FuelProviderMetrics({
    required this.provider,
    required this.totalSpend,
    required this.totalLitres,
    required this.totalKg,
    required this.fillCount,
    required this.spendSharePct,
    required this.visitSharePct,
    required this.avgSpendPerFill,
    this.avgMileage,
    required this.lastFilledAt,
  });

  double get totalVolumeCombined => totalLitres + totalKg;
}

class VehicleAnalyticsSnapshot {
  final double? lastFillMileage;
  final FuelType? lastFillFuelType;
  final double? overallAverageMileage;
  final double? mileageDeltaFromAvg;
  final double? monthlySpendDeltaPct;
  final double? latestOdometerKm;
  final Map<FuelType, double> averageMileageByFuel;
  final double totalDistanceKm;
  final double totalFuelSpend;
  final double totalServiceSpend;
  final double totalInsuranceSpend;
  final double totalFastagSpend;
  final double totalChallanSpend;
  final double totalPucSpend;
  final double? fuelCostPerKm;
  final double? totalCostPerKm;
  final InsuranceRecord? latestInsurance;
  final PucRecord? latestPuc;
  final UsagePaceMetrics? usagePace;
  final List<PartMaintenanceStatus> maintenanceTrackers;
  final List<FuelLog> mileageTrendPoints;
  final Map<FuelType, List<FuelLog>> priceHistoryByFuel;
  final List<MonthlyMetrics> monthlyMetrics;
  final List<YearlyMetrics> yearlyMetrics;
  final List<FuelProviderMetrics> providerMetrics;

  const VehicleAnalyticsSnapshot({
    this.lastFillMileage,
    this.lastFillFuelType,
    this.overallAverageMileage,
    this.mileageDeltaFromAvg,
    this.monthlySpendDeltaPct,
    this.latestOdometerKm,
    required this.averageMileageByFuel,
    required this.totalDistanceKm,
    required this.totalFuelSpend,
    required this.totalServiceSpend,
    this.totalInsuranceSpend = 0,
    this.totalFastagSpend = 0,
    this.totalChallanSpend = 0,
    this.totalPucSpend = 0,
    this.fuelCostPerKm,
    this.totalCostPerKm,
    this.latestInsurance,
    this.latestPuc,
    this.usagePace,
    this.maintenanceTrackers = const [],
    required this.mileageTrendPoints,
    required this.priceHistoryByFuel,
    required this.monthlyMetrics,
    required this.yearlyMetrics,
    this.providerMetrics = const [],
  });

  double get totalSpend =>
      totalFuelSpend +
      totalServiceSpend +
      totalInsuranceSpend +
      totalFastagSpend +
      totalChallanSpend +
      totalPucSpend;
}

class AnalyticsAggregator {
  static VehicleAnalyticsSnapshot compute({
    required List<FuelLog> allFuelLogs,
    required List<ServiceRecord> allServiceRecords,
    List<InsuranceRecord> allInsuranceRecords = const [],
    List<ChallanRecord> allChallanRecords = const [],
    List<FastagRecharge> allFastagRecharges = const [],
    List<PucRecord> allPucRecords = const [],
    required AnalyticsTimeframe timeframe,
    DateTime? nowOverride,
  }) {
    final now = nowOverride ?? DateTime.now();
    final cutoff = timeframe.days != null
        ? now.subtract(Duration(days: timeframe.days!))
        : null;

    final fuelLogs = allFuelLogs
        .where((l) => cutoff == null || !l.filledAt.isBefore(cutoff))
        .toList()
      ..sort((a, b) => a.filledAt.compareTo(b.filledAt));

    final serviceRecords = allServiceRecords
        .where((s) => cutoff == null || !s.servicedAt.isBefore(cutoff))
        .toList()
      ..sort((a, b) => a.servicedAt.compareTo(b.servicedAt));

    final insuranceRecords = allInsuranceRecords
        .where((i) => cutoff == null || !i.startDate.isBefore(cutoff))
        .toList()
      ..sort((a, b) => a.startDate.compareTo(b.startDate));

    final challanRecords = allChallanRecords
        .where((c) => cutoff == null || !c.paidAt.isBefore(cutoff))
        .toList()
      ..sort((a, b) => a.paidAt.compareTo(b.paidAt));

    final fastagRecharges = allFastagRecharges
        .where((f) => cutoff == null || !f.rechargedAt.isBefore(cutoff))
        .toList()
      ..sort((a, b) => a.rechargedAt.compareTo(b.rechargedAt));

    final pucRecords = allPucRecords
        .where((p) => cutoff == null || !p.testDate.isBefore(cutoff))
        .toList()
      ..sort((a, b) => a.testDate.compareTo(b.testDate));

    // Latest odometer across all recorded history
    double? latestOdometerKm;
    for (final log in allFuelLogs) {
      if (latestOdometerKm == null || log.odometerKm > latestOdometerKm) {
        latestOdometerKm = log.odometerKm;
      }
    }
    for (final srv in allServiceRecords) {
      if (latestOdometerKm == null || srv.odometerKm > latestOdometerKm) {
        latestOdometerKm = srv.odometerKm;
      }
    }

    // Latest Insurance & PUC across ALL history (for Dashboard expiry banners)
    InsuranceRecord? latestInsurance;
    if (allInsuranceRecords.isNotEmpty) {
      final sortedIns = List<InsuranceRecord>.from(allInsuranceRecords)
        ..sort((a, b) => b.expiryDate.compareTo(a.expiryDate));
      latestInsurance = sortedIns.first;
    }

    PucRecord? latestPuc;
    if (allPucRecords.isNotEmpty) {
      final sortedPuc = List<PucRecord>.from(allPucRecords)
        ..sort((a, b) => b.expiryDate.compareTo(a.expiryDate));
      latestPuc = sortedPuc.first;
    }

    final validMileageLogs = fuelLogs
        .where((l) => l.computedMileage != null && l.computedDistance != null)
        .toList();

    final lastMileageLog =
        validMileageLogs.isNotEmpty ? validMileageLogs.last : null;

    double totalDistance = 0;
    double totalQtyForMileage = 0;
    final Map<FuelType, double> distanceByFuel = {};
    final Map<FuelType, double> qtyByFuel = {};

    for (final log in validMileageLogs) {
      final d = log.computedDistance!;
      totalDistance += d;
      totalQtyForMileage += log.actualQuantity;

      distanceByFuel[log.fuelType] = (distanceByFuel[log.fuelType] ?? 0) + d;
      qtyByFuel[log.fuelType] =
          (qtyByFuel[log.fuelType] ?? 0) + log.actualQuantity;
    }

    final Map<FuelType, double> avgByFuel = {};
    for (final entry in distanceByFuel.entries) {
      final q = qtyByFuel[entry.key] ?? 0;
      if (q > 0) {
        avgByFuel[entry.key] = double.parse((entry.value / q).toStringAsFixed(2));
      }
    }

    final double? overallAvg = totalQtyForMileage > 0
        ? double.parse((totalDistance / totalQtyForMileage).toStringAsFixed(2))
        : null;

    // Efficiency delta: compare last fill against same-fuel average (or overall avg)
    double? mileageDeltaFromAvg;
    if (lastMileageLog?.computedMileage != null) {
      final baselineAvg = avgByFuel[lastMileageLog!.fuelType] ?? overallAvg;
      if (baselineAvg != null) {
        mileageDeltaFromAvg = double.parse(
          (lastMileageLog.computedMileage! - baselineAvg).toStringAsFixed(2),
        );
      }
    }

    final double totalFuelSpend =
        fuelLogs.fold(0.0, (sum, l) => sum + l.amountPaid);
    final double totalServiceSpend =
        serviceRecords.fold(0.0, (sum, s) => sum + s.totalCost);
    final double totalInsuranceSpend =
        insuranceRecords.fold(0.0, (sum, i) => sum + i.amount);
    final double totalFastagSpend =
        fastagRecharges.fold(0.0, (sum, f) => sum + f.amount);
    final double totalChallanSpend =
        challanRecords.fold(0.0, (sum, c) => sum + c.amount);
    final double totalPucSpend =
        pucRecords.fold(0.0, (sum, p) => sum + p.fee);

    final double totalOwnershipSpend = totalFuelSpend +
        totalServiceSpend +
        totalInsuranceSpend +
        totalFastagSpend +
        totalChallanSpend +
        totalPucSpend;

    final double? fuelCostPerKm = totalDistance > 0
        ? double.parse((totalFuelSpend / totalDistance).toStringAsFixed(2))
        : null;
    final double? totalCostPerKm = totalDistance > 0
        ? double.parse((totalOwnershipSpend / totalDistance).toStringAsFixed(2))
        : null;

    // Usage Pace (requires >= 2 fills spanning at least 1 day)
    UsagePaceMetrics? usagePace;
    if (fuelLogs.length >= 2 && totalDistance > 0) {
      final spanDays =
          fuelLogs.last.filledAt.difference(fuelLogs.first.filledAt).inHours /
              24.0;
      if (spanDays >= 1.0) {
        final paceFuelSpend =
            validMileageLogs.fold(0.0, (sum, l) => sum + l.amountPaid);
        usagePace = UsagePaceMetrics(
          avgKmPerDay: double.parse((totalDistance / spanDays).toStringAsFixed(1)),
          avgDaysBetweenFills: double.parse(
            (spanDays / (fuelLogs.length - 1)).toStringAsFixed(1),
          ),
          estimatedMonthlyFuelCost: double.parse(
            ((paceFuelSpend / spanDays) * 30.0).toStringAsFixed(0),
          ),
          trackedDays: spanDays.round(),
        );
      }
    }

    // "Since Last Changed" Maintenance Tracker (across all service history)
    final Map<String, PartMaintenanceStatus> latestPartByKey = {};
    final sortedAllServices = List<ServiceRecord>.from(allServiceRecords)
      ..sort((a, b) => a.servicedAt.compareTo(b.servicedAt));

    for (final srv in sortedAllServices) {
      for (final part in srv.parts) {
        if (part.actionType != PartActionType.replaced) continue;
        final trimmed = part.partName.trim();
        if (trimmed.isEmpty) continue;
        final key = trimmed.toLowerCase();
        final kmSince = latestOdometerKm != null
            ? (latestOdometerKm - srv.odometerKm)
                .clamp(0.0, double.infinity)
                .toDouble()
            : null;
        final daysSince = now.difference(srv.servicedAt).inDays.clamp(0, 99999);
        latestPartByKey[key] = PartMaintenanceStatus(
          partName: trimmed,
          lastChangedAt: srv.servicedAt,
          lastChangedOdometer: srv.odometerKm,
          kmSinceChanged:
              kmSince != null ? double.parse(kmSince.toStringAsFixed(0)) : null,
          daysSinceChanged: daysSince,
        );
      }
    }

    final maintenanceTrackers = latestPartByKey.values.toList()
      ..sort((a, b) {
        final kmCmp =
            (b.kmSinceChanged ?? -1).compareTo(a.kmSinceChanged ?? -1);
        return kmCmp != 0
            ? kmCmp
            : b.daysSinceChanged.compareTo(a.daysSinceChanged);
      });

    // Price history grouped by fuel type
    final Map<FuelType, List<FuelLog>> priceHistoryByFuel = {};
    for (final log in fuelLogs) {
      priceHistoryByFuel.putIfAbsent(log.fuelType, () => []).add(log);
    }

    // Monthly & Yearly aggregation across all 6 ownership categories
    final Map<String, _MutableMonth> monthBuckets = {};
    final Map<int, _MutableYear> yearBuckets = {};

    _MutableMonth monthOf(DateTime dt) {
      final key = '${dt.year}-${dt.month.toString().padLeft(2, '0')}';
      return monthBuckets.putIfAbsent(key, () => _MutableMonth(dt.year, dt.month));
    }

    _MutableYear yearOf(DateTime dt) {
      return yearBuckets.putIfAbsent(dt.year, () => _MutableYear(dt.year));
    }

    for (final log in fuelLogs) {
      final mb = monthOf(log.filledAt);
      mb.fuelSpend += log.amountPaid;
      mb.distanceKm += log.computedDistance ?? 0;

      final yb = yearOf(log.filledAt);
      yb.fuelSpend += log.amountPaid;
      yb.distanceKm += log.computedDistance ?? 0;
      yb.fillCount += 1;
    }

    for (final srv in serviceRecords) {
      monthOf(srv.servicedAt).serviceSpend += srv.totalCost;
      final yb = yearOf(srv.servicedAt);
      yb.serviceSpend += srv.totalCost;
      yb.serviceCount += 1;
    }

    for (final ins in insuranceRecords) {
      monthOf(ins.startDate).insuranceSpend += ins.amount;
      yearOf(ins.startDate).insuranceSpend += ins.amount;
    }

    for (final tag in fastagRecharges) {
      monthOf(tag.rechargedAt).fastagSpend += tag.amount;
      yearOf(tag.rechargedAt).fastagSpend += tag.amount;
    }

    for (final ch in challanRecords) {
      monthOf(ch.paidAt).challanSpend += ch.amount;
      yearOf(ch.paidAt).challanSpend += ch.amount;
    }

    for (final puc in pucRecords) {
      if (puc.fee > 0) {
        monthOf(puc.testDate).pucSpend += puc.fee;
        yearOf(puc.testDate).pucSpend += puc.fee;
      }
    }

    final sortedMonths = monthBuckets.values.toList()
      ..sort((a, b) =>
          a.year != b.year ? a.year.compareTo(b.year) : a.month.compareTo(b.month));

    final monthlyList = sortedMonths
        .map((m) => MonthlyMetrics(
              year: m.year,
              month: m.month,
              fuelSpend: double.parse(m.fuelSpend.toStringAsFixed(2)),
              serviceSpend: double.parse(m.serviceSpend.toStringAsFixed(2)),
              insuranceSpend: double.parse(m.insuranceSpend.toStringAsFixed(2)),
              fastagSpend: double.parse(m.fastagSpend.toStringAsFixed(2)),
              challanSpend: double.parse(m.challanSpend.toStringAsFixed(2)),
              pucSpend: double.parse(m.pucSpend.toStringAsFixed(2)),
              distanceKm: double.parse(m.distanceKm.toStringAsFixed(1)),
            ))
        .toList();

    // Month-over-Month spend delta %
    double? monthlySpendDeltaPct;
    if (monthlyList.length >= 2) {
      final latestM = monthlyList.last;
      final prevM = monthlyList[monthlyList.length - 2];
      if (prevM.totalSpend > 0) {
        monthlySpendDeltaPct = double.parse(
          (((latestM.totalSpend - prevM.totalSpend) / prevM.totalSpend) * 100)
              .toStringAsFixed(1),
        );
      }
    }

final sortedYears = yearBuckets.values.toList()
      ..sort((a, b) => b.year.compareTo(a.year));

    // Fuel Provider Analytics (Spend, Volume L/kg, Pump Share %, Visit Frequency)
    final Map<FuelProvider, _MutableProvider> providerBuckets = {};
    double totalTaggedSpend = 0;
    int totalTaggedFills = 0;

    for (final log in fuelLogs) {
      final provider = log.fuelProvider;
      if (provider == null) continue;
      final bucket = providerBuckets.putIfAbsent(
        provider,
        () => _MutableProvider(provider, log.filledAt),
      );
      bucket.totalSpend += log.amountPaid;
      if (log.fuelUnit.toLowerCase() == 'kg') {
        bucket.totalKg += log.actualQuantity;
      } else {
        bucket.totalLitres += log.actualQuantity;
      }
      bucket.fillCount += 1;
      if (log.filledAt.isAfter(bucket.lastFilledAt)) {
        bucket.lastFilledAt = log.filledAt;
      }
      if (log.computedDistance != null &&
          log.computedMileage != null &&
          !log.isMixedFuelInterval) {
        bucket.mileageDistance += log.computedDistance!;
        bucket.mileageQty += log.actualQuantity;
      }
      totalTaggedSpend += log.amountPaid;
      totalTaggedFills += 1;
    }

    final providerMetrics = providerBuckets.values.map((b) {
      final spendPct = totalTaggedSpend > 0
          ? double.parse(
              ((b.totalSpend / totalTaggedSpend) * 100).toStringAsFixed(1),
            )
          : 0.0;
      final visitPct = totalTaggedFills > 0
          ? double.parse(
              ((b.fillCount / totalTaggedFills) * 100).toStringAsFixed(1),
            )
          : 0.0;
      final avgPerFill = b.fillCount > 0
          ? double.parse((b.totalSpend / b.fillCount).toStringAsFixed(0))
          : 0.0;
      final avgMileage = b.mileageQty > 0
          ? double.parse((b.mileageDistance / b.mileageQty).toStringAsFixed(1))
          : null;

      return FuelProviderMetrics(
        provider: b.provider,
        totalSpend: double.parse(b.totalSpend.toStringAsFixed(2)),
        totalLitres: double.parse(b.totalLitres.toStringAsFixed(2)),
        totalKg: double.parse(b.totalKg.toStringAsFixed(2)),
        fillCount: b.fillCount,
        spendSharePct: spendPct,
        visitSharePct: visitPct,
        avgSpendPerFill: avgPerFill,
        avgMileage: avgMileage,
        lastFilledAt: b.lastFilledAt,
      );
    }).toList()
      ..sort((a, b) {
        final spendCmp = b.totalSpend.compareTo(a.totalSpend);
        return spendCmp != 0 ? spendCmp : b.fillCount.compareTo(a.fillCount);
      });

    return VehicleAnalyticsSnapshot(
      lastFillMileage: lastMileageLog?.computedMileage,
      lastFillFuelType: lastMileageLog?.fuelType,
      overallAverageMileage: overallAvg,
      mileageDeltaFromAvg: mileageDeltaFromAvg,
      monthlySpendDeltaPct: monthlySpendDeltaPct,
      latestOdometerKm: latestOdometerKm,
      averageMileageByFuel: avgByFuel,
      totalDistanceKm: double.parse(totalDistance.toStringAsFixed(1)),
      totalFuelSpend: double.parse(totalFuelSpend.toStringAsFixed(2)),
      totalServiceSpend: double.parse(totalServiceSpend.toStringAsFixed(2)),
      totalInsuranceSpend: double.parse(totalInsuranceSpend.toStringAsFixed(2)),
      totalFastagSpend: double.parse(totalFastagSpend.toStringAsFixed(2)),
      totalChallanSpend: double.parse(totalChallanSpend.toStringAsFixed(2)),
      totalPucSpend: double.parse(totalPucSpend.toStringAsFixed(2)),
      fuelCostPerKm: fuelCostPerKm,
      totalCostPerKm: totalCostPerKm,
      latestInsurance: latestInsurance,
      latestPuc: latestPuc,
      usagePace: usagePace,
      maintenanceTrackers: maintenanceTrackers,
      mileageTrendPoints: validMileageLogs,
      priceHistoryByFuel: priceHistoryByFuel,
      monthlyMetrics: monthlyList,
      yearlyMetrics: sortedYears
          .map((y) => YearlyMetrics(
                year: y.year,
                fuelSpend: double.parse(y.fuelSpend.toStringAsFixed(2)),
                serviceSpend: double.parse(y.serviceSpend.toStringAsFixed(2)),
                insuranceSpend: double.parse(y.insuranceSpend.toStringAsFixed(2)),
                fastagSpend: double.parse(y.fastagSpend.toStringAsFixed(2)),
                challanSpend: double.parse(y.challanSpend.toStringAsFixed(2)),
                pucSpend: double.parse(y.pucSpend.toStringAsFixed(2)),
                distanceKm: double.parse(y.distanceKm.toStringAsFixed(1)),
                fillCount: y.fillCount,
                serviceCount: y.serviceCount,
              ))
          .toList(),
      providerMetrics: providerMetrics,
    );
  }
}

class _MutableMonth {
  final int year;
  final int month;
  double fuelSpend = 0;
  double serviceSpend = 0;
  double insuranceSpend = 0;
  double fastagSpend = 0;
  double challanSpend = 0;
  double pucSpend = 0;
  double distanceKm = 0;
  _MutableMonth(this.year, this.month);
}

class _MutableYear {
  final int year;
  double fuelSpend = 0;
  double serviceSpend = 0;
  double insuranceSpend = 0;
  double fastagSpend = 0;
  double challanSpend = 0;
  double pucSpend = 0;
  double distanceKm = 0;
  int fillCount = 0;
  int serviceCount = 0;
  _MutableYear(this.year);
}

class _MutableProvider {
  final FuelProvider provider;
  double totalSpend = 0;
  double totalLitres = 0;
  double totalKg = 0;
  int fillCount = 0;
  double mileageDistance = 0;
  double mileageQty = 0;
  DateTime lastFilledAt;
  _MutableProvider(this.provider, this.lastFilledAt);
}