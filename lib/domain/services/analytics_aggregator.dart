import '../entities/challan_record.dart';
import '../entities/fastag_recharge.dart';
import '../entities/fuel_log.dart';
import '../entities/insurance_record.dart';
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
  final double distanceKm;

  const MonthlyMetrics({
    required this.year,
    required this.month,
    required this.fuelSpend,
    required this.serviceSpend,
    required this.insuranceSpend,
    required this.fastagSpend,
    required this.challanSpend,
    required this.distanceKm,
  });

  double get otherSpend => insuranceSpend + fastagSpend + challanSpend;
  double get totalSpend =>
      fuelSpend + serviceSpend + insuranceSpend + fastagSpend + challanSpend;
}

class YearlyMetrics {
  final int year;
  final double fuelSpend;
  final double serviceSpend;
  final double insuranceSpend;
  final double fastagSpend;
  final double challanSpend;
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
    required this.distanceKm,
    required this.fillCount,
    required this.serviceCount,
  });

  double get totalSpend =>
      fuelSpend + serviceSpend + insuranceSpend + fastagSpend + challanSpend;
}

class VehicleAnalyticsSnapshot {
  final double? lastFillMileage;
  final FuelType? lastFillFuelType;
  final double? overallAverageMileage;
  final Map<FuelType, double> averageMileageByFuel;
  final double totalDistanceKm;
  final double totalFuelSpend;
  final double totalServiceSpend;
  final double totalInsuranceSpend;
  final double totalFastagSpend;
  final double totalChallanSpend;
  final double? fuelCostPerKm;
  final double? totalCostPerKm;
  final InsuranceRecord? latestInsurance;
  final List<FuelLog> mileageTrendPoints;
  final Map<FuelType, List<FuelLog>> priceHistoryByFuel;
  final List<MonthlyMetrics> monthlyMetrics;
  final List<YearlyMetrics> yearlyMetrics;

  const VehicleAnalyticsSnapshot({
    this.lastFillMileage,
    this.lastFillFuelType,
    this.overallAverageMileage,
    required this.averageMileageByFuel,
    required this.totalDistanceKm,
    required this.totalFuelSpend,
    required this.totalServiceSpend,
    this.totalInsuranceSpend = 0,
    this.totalFastagSpend = 0,
    this.totalChallanSpend = 0,
    this.fuelCostPerKm,
    this.totalCostPerKm,
    this.latestInsurance,
    required this.mileageTrendPoints,
    required this.priceHistoryByFuel,
    required this.monthlyMetrics,
    required this.yearlyMetrics,
  });

  double get totalSpend =>
      totalFuelSpend +
      totalServiceSpend +
      totalInsuranceSpend +
      totalFastagSpend +
      totalChallanSpend;
}

class AnalyticsAggregator {
  static VehicleAnalyticsSnapshot compute({
    required List<FuelLog> allFuelLogs,
    required List<ServiceRecord> allServiceRecords,
    List<InsuranceRecord> allInsuranceRecords = const [],
    List<ChallanRecord> allChallanRecords = const [],
    List<FastagRecharge> allFastagRecharges = const [],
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

    // Latest insurance across ALL history (for expiry status banner regardless of timeframe)
    InsuranceRecord? latestInsurance;
    if (allInsuranceRecords.isNotEmpty) {
      final sortedIns = List<InsuranceRecord>.from(allInsuranceRecords)
        ..sort((a, b) => b.expiryDate.compareTo(a.expiryDate));
      latestInsurance = sortedIns.first;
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

    final double totalOwnershipSpend = totalFuelSpend +
        totalServiceSpend +
        totalInsuranceSpend +
        totalFastagSpend +
        totalChallanSpend;

    final double? fuelCostPerKm = totalDistance > 0
        ? double.parse((totalFuelSpend / totalDistance).toStringAsFixed(2))
        : null;
    final double? totalCostPerKm = totalDistance > 0
        ? double.parse((totalOwnershipSpend / totalDistance).toStringAsFixed(2))
        : null;

    // Price history grouped by fuel type
    final Map<FuelType, List<FuelLog>> priceHistoryByFuel = {};
    for (final log in fuelLogs) {
      priceHistoryByFuel.putIfAbsent(log.fuelType, () => []).add(log);
    }

    // Monthly & Yearly aggregation across all 5 cost categories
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

    final sortedMonths = monthBuckets.values.toList()
      ..sort((a, b) =>
          a.year != b.year ? a.year.compareTo(b.year) : a.month.compareTo(b.month));

    final sortedYears = yearBuckets.values.toList()
      ..sort((a, b) => b.year.compareTo(a.year));

    return VehicleAnalyticsSnapshot(
      lastFillMileage: lastMileageLog?.computedMileage,
      lastFillFuelType: lastMileageLog?.fuelType,
      overallAverageMileage: overallAvg,
      averageMileageByFuel: avgByFuel,
      totalDistanceKm: double.parse(totalDistance.toStringAsFixed(1)),
      totalFuelSpend: double.parse(totalFuelSpend.toStringAsFixed(2)),
      totalServiceSpend: double.parse(totalServiceSpend.toStringAsFixed(2)),
      totalInsuranceSpend: double.parse(totalInsuranceSpend.toStringAsFixed(2)),
      totalFastagSpend: double.parse(totalFastagSpend.toStringAsFixed(2)),
      totalChallanSpend: double.parse(totalChallanSpend.toStringAsFixed(2)),
      fuelCostPerKm: fuelCostPerKm,
      totalCostPerKm: totalCostPerKm,
      latestInsurance: latestInsurance,
      mileageTrendPoints: validMileageLogs,
      priceHistoryByFuel: priceHistoryByFuel,
      monthlyMetrics: sortedMonths
          .map((m) => MonthlyMetrics(
                year: m.year,
                month: m.month,
                fuelSpend: double.parse(m.fuelSpend.toStringAsFixed(2)),
                serviceSpend: double.parse(m.serviceSpend.toStringAsFixed(2)),
                insuranceSpend: double.parse(m.insuranceSpend.toStringAsFixed(2)),
                fastagSpend: double.parse(m.fastagSpend.toStringAsFixed(2)),
                challanSpend: double.parse(m.challanSpend.toStringAsFixed(2)),
                distanceKm: double.parse(m.distanceKm.toStringAsFixed(1)),
              ))
          .toList(),
      yearlyMetrics: sortedYears
          .map((y) => YearlyMetrics(
                year: y.year,
                fuelSpend: double.parse(y.fuelSpend.toStringAsFixed(2)),
                serviceSpend: double.parse(y.serviceSpend.toStringAsFixed(2)),
                insuranceSpend: double.parse(y.insuranceSpend.toStringAsFixed(2)),
                fastagSpend: double.parse(y.fastagSpend.toStringAsFixed(2)),
                challanSpend: double.parse(y.challanSpend.toStringAsFixed(2)),
                distanceKm: double.parse(y.distanceKm.toStringAsFixed(1)),
                fillCount: y.fillCount,
                serviceCount: y.serviceCount,
              ))
          .toList(),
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
  double distanceKm = 0;
  int fillCount = 0;
  int serviceCount = 0;
  _MutableYear(this.year);
}
