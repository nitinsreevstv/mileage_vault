import '../entities/fuel_log.dart';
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
  final double distanceKm;

  const MonthlyMetrics({
    required this.year,
    required this.month,
    required this.fuelSpend,
    required this.serviceSpend,
    required this.distanceKm,
  });

  double get totalSpend => fuelSpend + serviceSpend;
}

class YearlyMetrics {
  final int year;
  final double fuelSpend;
  final double serviceSpend;
  final double distanceKm;
  final int fillCount;
  final int serviceCount;

  const YearlyMetrics({
    required this.year,
    required this.fuelSpend,
    required this.serviceSpend,
    required this.distanceKm,
    required this.fillCount,
    required this.serviceCount,
  });

  double get totalSpend => fuelSpend + serviceSpend;
}

class VehicleAnalyticsSnapshot {
  final double? lastFillMileage;
  final FuelType? lastFillFuelType;
  final double? overallAverageMileage;
  final Map<FuelType, double> averageMileageByFuel;
  final double totalDistanceKm;
  final double totalFuelSpend;
  final double totalServiceSpend;
  final double? fuelCostPerKm;
  final double? totalCostPerKm;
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
    this.fuelCostPerKm,
    this.totalCostPerKm,
    required this.mileageTrendPoints,
    required this.priceHistoryByFuel,
    required this.monthlyMetrics,
    required this.yearlyMetrics,
  });

  double get totalSpend => totalFuelSpend + totalServiceSpend;
}

class AnalyticsAggregator {
  static VehicleAnalyticsSnapshot compute({
    required List<FuelLog> allFuelLogs,
    required List<ServiceRecord> allServiceRecords,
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

    final validMileageLogs =
        fuelLogs.where((l) => l.computedMileage != null && l.computedDistance != null).toList();

    final lastMileageLog = validMileageLogs.isNotEmpty ? validMileageLogs.last : null;

    double totalDistance = 0;
    double totalQtyForMileage = 0;
    final Map<FuelType, double> distanceByFuel = {};
    final Map<FuelType, double> qtyByFuel = {};

    for (final log in validMileageLogs) {
      final d = log.computedDistance!;
      totalDistance += d;
      totalQtyForMileage += log.actualQuantity;

      distanceByFuel[log.fuelType] = (distanceByFuel[log.fuelType] ?? 0) + d;
      qtyByFuel[log.fuelType] = (qtyByFuel[log.fuelType] ?? 0) + log.actualQuantity;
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

    final double? fuelCostPerKm = totalDistance > 0
        ? double.parse((totalFuelSpend / totalDistance).toStringAsFixed(2))
        : null;
    final double? totalCostPerKm = totalDistance > 0
        ? double.parse(
            ((totalFuelSpend + totalServiceSpend) / totalDistance)
                .toStringAsFixed(2),
          )
        : null;

    // Price history grouped by fuel type
    final Map<FuelType, List<FuelLog>> priceHistoryByFuel = {};
    for (final log in fuelLogs) {
      priceHistoryByFuel.putIfAbsent(log.fuelType, () => []).add(log);
    }

    // Monthly & Yearly aggregation
    final Map<String, _MutableMonth> monthBuckets = {};
    final Map<int, _MutableYear> yearBuckets = {};

    for (final log in fuelLogs) {
      final key = '${log.filledAt.year}-${log.filledAt.month.toString().padLeft(2, '0')}';
      final mb = monthBuckets.putIfAbsent(
        key,
        () => _MutableMonth(log.filledAt.year, log.filledAt.month),
      );
      mb.fuelSpend += log.amountPaid;
      mb.distanceKm += log.computedDistance ?? 0;

      final yb = yearBuckets.putIfAbsent(
        log.filledAt.year,
        () => _MutableYear(log.filledAt.year),
      );
      yb.fuelSpend += log.amountPaid;
      yb.distanceKm += log.computedDistance ?? 0;
      yb.fillCount += 1;
    }

    for (final srv in serviceRecords) {
      final key = '${srv.servicedAt.year}-${srv.servicedAt.month.toString().padLeft(2, '0')}';
      final mb = monthBuckets.putIfAbsent(
        key,
        () => _MutableMonth(srv.servicedAt.year, srv.servicedAt.month),
      );
      mb.serviceSpend += srv.totalCost;

      final yb = yearBuckets.putIfAbsent(
        srv.servicedAt.year,
        () => _MutableYear(srv.servicedAt.year),
      );
      yb.serviceSpend += srv.totalCost;
      yb.serviceCount += 1;
    }

    final sortedMonths = monthBuckets.values.toList()
      ..sort((a, b) => a.year != b.year ? a.year.compareTo(b.year) : a.month.compareTo(b.month));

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
      fuelCostPerKm: fuelCostPerKm,
      totalCostPerKm: totalCostPerKm,
      mileageTrendPoints: validMileageLogs,
      priceHistoryByFuel: priceHistoryByFuel,
      monthlyMetrics: sortedMonths
          .map((m) => MonthlyMetrics(
                year: m.year,
                month: m.month,
                fuelSpend: double.parse(m.fuelSpend.toStringAsFixed(2)),
                serviceSpend: double.parse(m.serviceSpend.toStringAsFixed(2)),
                distanceKm: double.parse(m.distanceKm.toStringAsFixed(1)),
              ))
          .toList(),
      yearlyMetrics: sortedYears
          .map((y) => YearlyMetrics(
                year: y.year,
                fuelSpend: double.parse(y.fuelSpend.toStringAsFixed(2)),
                serviceSpend: double.parse(y.serviceSpend.toStringAsFixed(2)),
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
  double distanceKm = 0;
  _MutableMonth(this.year, this.month);
}

class _MutableYear {
  final int year;
  double fuelSpend = 0;
  double serviceSpend = 0;
  double distanceKm = 0;
  int fillCount = 0;
  int serviceCount = 0;
  _MutableYear(this.year);
}
