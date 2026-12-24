import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/fuel_log.dart';
import '../../domain/entities/insurance_record.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/analytics_aggregator.dart';
import '../providers/vault_providers.dart';
import '../widgets/pro_analytics_cards.dart';
import '../widgets/vault_card.dart';
import '../widgets/vehicle_selector_bar.dart';
import 'add_vehicle_sheet.dart';

class DashboardScreen extends ConsumerWidget {
  const DashboardScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final analytics = ref.watch(activeAnalyticsProvider);
    final timeframe = ref.watch(analyticsTimeframeProvider);
    final settings = ref.watch(settingsProvider);
    final garageComparison =
        ref.watch(garageComparisonProvider).valueOrNull ?? const [];
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        const VehicleSelectorBar(),
        const SizedBox(height: 12),
        if (activeVehicle == null)
          VaultCard(
            padding: const EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.directions_car_filled_rounded,
                    size: 48, color: cs.primary),
                const SizedBox(height: 12),
                Text(
                  'Welcome to MileageVault',
                  style: Theme.of(context)
                      .textTheme
                      .titleLarge
                      ?.copyWith(fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  'Add up to 3 vehicles (single or dual-fuel) to track fuel pump accuracy, mileage, service, insurance, challans & FASTag completely offline.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => const AddVehicleSheet(),
                  ),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Add First Vehicle'),
                ),
              ],
            ),
          )
        else ...[
          // Insurance Expiry Banner (if expiring within 30 days or already expired)
          if (analytics.latestInsurance != null &&
              analytics.latestInsurance!.status() != InsuranceStatus.active) ...[
            _InsuranceAlertBanner(policy: analytics.latestInsurance!),
            const SizedBox(height: 12),
          ],

          // Timeframe Filter
          SegmentedButton<AnalyticsTimeframe>(
            segments: AnalyticsTimeframe.values
                .map((t) => ButtonSegment(value: t, label: Text(t.label)))
                .toList(),
            selected: {timeframe},
            onSelectionChanged: (s) =>
                ref.read(analyticsTimeframeProvider.notifier).state = s.first,
          ),
          const SizedBox(height: 14),

          // KPI Grid (2x2)
          // 1. Hero Vehicle Summary Card
          HeroVehicleCard(
            vehicle: activeVehicle,
            analytics: analytics,
            timeframe: timeframe,
            currency: settings.currencySymbol,
            distanceUnit: settings.distanceUnit,
          ),
          const SizedBox(height: 14),

          // 2. Pro KPI Grid with Delta Badges
          ProKpiGrid(
            vehicle: activeVehicle,
            analytics: analytics,
            currency: settings.currencySymbol,
            distanceUnit: settings.distanceUnit,
          ),
          const SizedBox(height: 16),

          // 3. Usage Pace Card
          const _SectionTitle('Usage Pace', 'Driving & Refill Rhythm'),
          const SizedBox(height: 8),
          UsagePaceCard(
            pace: analytics.usagePace,
            currency: settings.currencySymbol,
            distanceUnit: settings.distanceUnit,
          ),
          const SizedBox(height: 16),

          // 4. Interactive Ownership Spend Donut + Progress Bars
          _SectionTitle(
            'Ownership Spend Breakdown',
            '${settings.currencySymbol}${analytics.totalSpend.toStringAsFixed(0)}',
          ),
          const SizedBox(height: 8),
          OwnershipSpendDonutCard(
            analytics: analytics,
            currency: settings.currencySymbol,
          ),
          const SizedBox(height: 14),

          // Option A: Ownership Spend Breakdown (Fuel, Service, Insurance, FASTag, Challans)
          _SectionTitle(
            'Ownership Spend Breakdown',
            '${settings.currencySymbol}${analytics.totalSpend.toStringAsFixed(0)}',
          ),
          const SizedBox(height: 8),
          VaultCard(
            padding: const EdgeInsets.all(14),
            child: Column(
              children: [
                _BreakdownRow(
                  color: cs.primary,
                  label: 'Fuel',
                  amount: analytics.totalFuelSpend,
                  total: analytics.totalSpend,
                  currency: settings.currencySymbol,
                ),
                _BreakdownRow(
                  color: AppColors.amber500,
                  label: 'Service & Maintenance',
                  amount: analytics.totalServiceSpend,
                  total: analytics.totalSpend,
                  currency: settings.currencySymbol,
                ),
                _BreakdownRow(
                  color: AppColors.sky500,
                  label: 'Insurance',
                  amount: analytics.totalInsuranceSpend,
                  total: analytics.totalSpend,
                  currency: settings.currencySymbol,
                ),
                _BreakdownRow(
                  color: const Color(0xFF8B5CF6),
                  label: 'FASTag Recharges',
                  amount: analytics.totalFastagSpend,
                  total: analytics.totalSpend,
                  currency: settings.currencySymbol,
                ),
                _BreakdownRow(
                  color: AppColors.rose500,
                  label: 'Paid Challans',
                  amount: analytics.totalChallanSpend,
                  total: analytics.totalSpend,
                  currency: settings.currencySymbol,
                  isLast: true,
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),

          // Chart 1: Mileage Trend Line Chart
          _SectionTitle(
            'Mileage Trend',
            '${analytics.totalDistanceKm.toStringAsFixed(0)} ${settings.distanceUnit} tracked',
          ),
          const SizedBox(height: 8),
          _MileageTrendChart(
            analytics: analytics,
            distanceUnit: settings.distanceUnit,
          ),
          const SizedBox(height: 16),

          // Chart 2: Monthly Spend (Fuel, Service, Insurance/FASTag/Challan)
          _SectionTitle(
            'Monthly Spend (All Expenses)',
            'Total: ${settings.currencySymbol}${analytics.totalSpend.toStringAsFixed(0)}',
          ),
          const SizedBox(height: 8),
          _MonthlySpendChart(
            months: analytics.monthlyMetrics,
            currency: settings.currencySymbol,
          ),
          const SizedBox(height: 16),

          // Chart 3: Distance Driven per Month
          _SectionTitle('Distance Driven / Month', settings.distanceUnit),
          const SizedBox(height: 8),
          _MonthlyDistanceChart(
            months: analytics.monthlyMetrics,
            distanceUnit: settings.distanceUnit,
          ),
          const SizedBox(height: 16),

          // Chart 4: Fuel Price History
          _SectionTitle(
              'Fuel Price History', '${settings.currencySymbol} per unit'),
          const SizedBox(height: 8),
          _FuelPriceChart(
            priceHistoryByFuel: analytics.priceHistoryByFuel,
            currency: settings.currencySymbol,
          ),
          const SizedBox(height: 16),
          // 5. "Since Last Changed" Maintenance Tracker
          _SectionTitle(
            'Since Last Changed',
            '${analytics.maintenanceTrackers.length} tracked parts',
          ),
          const SizedBox(height: 8),
          MaintenanceTrackerCard(
            trackers: analytics.maintenanceTrackers,
            distanceUnit: settings.distanceUnit,
          ),
          const SizedBox(height: 16),

          // 6. Conditional Garage Comparison (only shown when 2+ vehicles have data)
          if (garageComparison.length >= 2) ...[
            _SectionTitle(
              'Garage Comparison',
              '${garageComparison.length} vehicles (${timeframe.label})',
            ),
            const SizedBox(height: 8),
            GarageComparisonCard(
              items: garageComparison,
              activeVehicleId: activeVehicle.id,
              currency: settings.currencySymbol,
              distanceUnit: settings.distanceUnit,
              onSelectVehicle: (id) {
                ref.read(selectedVehicleIdProvider.notifier).state = id;
              },
            ),
            const SizedBox(height: 12),
          ],

          // Yearly Summary Table
          if (analytics.yearlyMetrics.isNotEmpty) ...[
            const _SectionTitle('Yearly Summary', 'All Ownership Costs'),
            const SizedBox(height: 8),
            VaultCard(
              padding: const EdgeInsets.all(12),
              child: Column(
                children: analytics.yearlyMetrics.map((y) {
                  return Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Row(
                      children: [
                        SizedBox(
                          width: 54,
                          child: Text(
                            '${y.year}',
                            style: const TextStyle(fontWeight: FontWeight.w800),
                          ),
                        ),
                        Expanded(
                          child: Text(
                            '${y.distanceKm.toStringAsFixed(0)} ${settings.distanceUnit} • ${y.fillCount} fills • ${y.serviceCount} srv',
                            style: TextStyle(
                                fontSize: 12, color: cs.onSurfaceVariant),
                          ),
                        ),
                        Text(
                          '${settings.currencySymbol}${y.totalSpend.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: cs.primary,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ],
      ],
    );
  }
}

class _InsuranceAlertBanner extends StatelessWidget {
  final InsuranceRecord policy;
  const _InsuranceAlertBanner({required this.policy});

  @override
  Widget build(BuildContext context) {
    final isExpired = policy.status() == InsuranceStatus.expired;
    final days = policy.daysRemaining();
    final color = isExpired ? AppColors.rose500 : AppColors.amber500;

    final message = isExpired
        ? 'Insurance expired ${days.abs()} days ago (${DateFormat('dd MMM yyyy').format(policy.expiryDate)})'
        : days == 0
            ? 'Insurance expires today!'
            : 'Insurance expires in $days days (${DateFormat('dd MMM yyyy').format(policy.expiryDate)})';

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color),
      ),
      child: Row(
        children: [
          Icon(
            isExpired ? Icons.error_outline_rounded : Icons.warning_amber_rounded,
            color: color,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${policy.companyName} (${policy.insuranceType.label})',
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 13,
                    color: color,
                  ),
                ),
                Text(
                  message,
                  style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}


class _SectionTitle extends StatelessWidget {
  final String title;
  final String trailing;
  const _SectionTitle(this.title, this.trailing);

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: Theme.of(context)
              .textTheme
              .titleMedium
              ?.copyWith(fontWeight: FontWeight.w700),
        ),
        Text(
          trailing,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w600,
            color: cs.onSurfaceVariant,
          ),
        ),
      ],
    );
  }
}

class _MileageTrendChart extends StatelessWidget {
  final VehicleAnalyticsSnapshot analytics;
  final String distanceUnit;
  const _MileageTrendChart({
    required this.analytics,
    required this.distanceUnit,
  });

  @override
  Widget build(BuildContext context) {
    final points = analytics.mileageTrendPoints;
    final cs = Theme.of(context).colorScheme;
    if (points.length < 2) {
      return const VaultCard(
        child: Text('Log at least 3 fuel fills to visualize your mileage trend.'),
      );
    }

    final spots = points
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), e.value.computedMileage!))
        .toList();

    return VaultCard(
      child: SizedBox(
        height: 195,
        child: LineChart(
          LineChartData(
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            lineTouchData: LineTouchData(
              handleBuiltInTouches: true,
              touchTooltipData: LineTouchTooltipData(
                getTooltipColor: (_) => AppColors.slate900,
                getTooltipItems: (touchedSpots) {
                  return touchedSpots.map((spot) {
                    final idx = spot.x.toInt();
                    if (idx < 0 || idx >= points.length) return null;
                    final log = points[idx];
                    final dt = DateFormat('dd MMM yy').format(log.filledAt);
                    final dist = (log.computedDistance ?? 0).toStringAsFixed(0);
                    return LineTooltipItem(
                      '${log.computedMileage!.toStringAsFixed(1)} $distanceUnit/${log.fuelUnit}\n$dt • +$dist $distanceUnit',
                      const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w700,
                        fontSize: 11,
                      ),
                    );
                  }).toList();
                },
              ),
            ),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  interval: (points.length / 4).ceilToDouble().clamp(1, 99),
                  getTitlesWidget: (val, _) {
                    final idx = val.toInt();
                    if (idx < 0 || idx >= points.length) return const SizedBox();
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        DateFormat('dd/MM').format(points[idx].filledAt),
                        style:
                            TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                      ),
                    );
                  },
                ),
              ),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 36,
                  getTitlesWidget: (val, _) => Text(
                    val.toStringAsFixed(0),
                    style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                  ),
                ),
              ),
            ),
            extraLinesData: analytics.overallAverageMileage != null
                ? ExtraLinesData(horizontalLines: [
                    HorizontalLine(
                      y: analytics.overallAverageMileage!,
                      color: AppColors.amber500,
                      strokeWidth: 1.5,
                      dashArray: [6, 4],
                    ),
                  ])
                : null,
            lineBarsData: [
              LineChartBarData(
                spots: spots,
                isCurved: true,
                color: cs.primary,
                barWidth: 3,
                dotData: const FlDotData(show: true),
                belowBarData: BarAreaData(
                  show: true,
                  color: cs.primary.withAlpha(35),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MonthlySpendChart extends StatelessWidget {
  final List<MonthlyMetrics> months;
  final String currency;
  const _MonthlySpendChart({required this.months, required this.currency});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (months.isEmpty) {
      return const VaultCard(child: Text('No spend recorded in this period.'));
    }

    final display =
        months.length > 6 ? months.sublist(months.length - 6) : months;

    return VaultCard(
      child: Column(
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _LegendDot(color: cs.primary, label: 'Fuel'),
              const _LegendDot(color: AppColors.amber500, label: 'Service'),
              const _LegendDot(
                  color: AppColors.sky500, label: 'Ins / FASTag / Challan'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 185,
            child: BarChart(
              BarChartData(
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                barTouchData: BarTouchData(
                  enabled: true,
                  touchTooltipData: BarTouchTooltipData(
                    getTooltipColor: (_) => AppColors.slate900,
                    getTooltipItem: (group, groupIndex, rod, rodIndex) {
                      if (groupIndex < 0 || groupIndex >= display.length) {
                        return null;
                      }
                      final m = display[groupIndex];
                      final monthLabel = DateFormat('MMM yyyy')
                          .format(DateTime(m.year, m.month));
                      final lines = <String>[
                        '$monthLabel — $currency${m.totalSpend.toStringAsFixed(0)}',
                        if (m.fuelSpend > 0)
                          'Fuel: $currency${m.fuelSpend.toStringAsFixed(0)}',
                        if (m.serviceSpend > 0)
                          'Service: $currency${m.serviceSpend.toStringAsFixed(0)}',
                        if (m.otherSpend > 0)
                          'Other: $currency${m.otherSpend.toStringAsFixed(0)}',
                      ];
                      return BarTooltipItem(
                        lines.join('\n'),
                        const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.w700,
                          fontSize: 11,
                        ),
                      );
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, _) => Text(
                        '$currency${v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0)}',
                        style:
                            TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= display.length) {
                          return const SizedBox();
                        }
                        final m = display[idx];
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            DateFormat('MMM').format(DateTime(m.year, m.month)),
                            style: TextStyle(
                                fontSize: 10, color: cs.onSurfaceVariant),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: display.asMap().entries.map((entry) {
                  final m = entry.value;
                  final fuelEnd = m.fuelSpend;
                  final serviceEnd = fuelEnd + m.serviceSpend;
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: [
                      BarChartRodData(
                        toY: m.totalSpend,
                        width: 18,
                        borderRadius: BorderRadius.circular(5),
                        rodStackItems: [
                          BarChartRodStackItem(0, fuelEnd, cs.primary),
                          BarChartRodStackItem(
                              fuelEnd, serviceEnd, AppColors.amber500),
                          BarChartRodStackItem(
                              serviceEnd, m.totalSpend, AppColors.sky500),
                        ],
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyDistanceChart extends StatelessWidget {
  final List<MonthlyMetrics> months;
  final String distanceUnit;
  const _MonthlyDistanceChart({
    required this.months,
    required this.distanceUnit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final withDist = months.where((m) => m.distanceKm > 0).toList();
    if (withDist.isEmpty) {
      return const VaultCard(
          child: Text('Not enough odometer entries for monthly distance.'));
    }

    final display =
        withDist.length > 6 ? withDist.sublist(withDist.length - 6) : withDist;

    return VaultCard(
      child: SizedBox(
        height: 170,
        child: BarChart(
          BarChartData(
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            barTouchData: BarTouchData(
              enabled: true,
              touchTooltipData: BarTouchTooltipData(
                getTooltipColor: (_) => AppColors.slate900,
                getTooltipItem: (group, groupIndex, rod, rodIndex) {
                  if (groupIndex < 0 || groupIndex >= display.length) {
                    return null;
                  }
                  final m = display[groupIndex];
                  final monthLabel = DateFormat('MMM yyyy')
                      .format(DateTime(m.year, m.month));
                  return BarTooltipItem(
                    '$monthLabel\n${m.distanceKm.toStringAsFixed(0)} $distanceUnit',
                    const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.w700,
                      fontSize: 11,
                    ),
                  );
                },
              ),
            ),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (v, _) => Text(
                    v.toStringAsFixed(0),
                    style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, _) {
                    final idx = v.toInt();
                    if (idx < 0 || idx >= display.length) {
                      return const SizedBox();
                    }
                    final m = display[idx];
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        DateFormat('MMM').format(DateTime(m.year, m.month)),
                        style:
                            TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: display.asMap().entries.map((entry) {
              return BarChartGroupData(
                x: entry.key,
                barRods: [
                  BarChartRodData(
                    toY: entry.value.distanceKm,
                    color: AppColors.sky500,
                    width: 18,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _FuelPriceChart extends StatelessWidget {
  final Map<FuelType, List<FuelLog>> priceHistoryByFuel;
  final String currency;
  const _FuelPriceChart({
    required this.priceHistoryByFuel,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final seriesColors = {
      FuelType.petrol: AppColors.emerald500,
      FuelType.diesel: AppColors.amber500,
      FuelType.cng: AppColors.sky500,
    };

    final activeSeries = priceHistoryByFuel.entries
        .where((e) => e.value.length >= 2)
        .toList();

    if (activeSeries.isEmpty) {
      return const VaultCard(
        child: Text('Log at least 2 fills of a fuel type to view price trends.'),
      );
    }

    final bars = activeSeries.map((entry) {
      return LineChartBarData(
        spots: entry.value
            .asMap()
            .entries
            .map((e) => FlSpot(e.key.toDouble(), e.value.pricePerUnit))
            .toList(),
        isCurved: true,
        color: seriesColors[entry.key] ?? cs.primary,
        barWidth: 2.6,
        dotData: const FlDotData(show: true),
      );
    }).toList();

    return VaultCard(
      child: Column(
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: activeSeries
                .map((e) => _LegendDot(
                      color: seriesColors[e.key] ?? cs.primary,
                      label: '${e.key.label} ($currency/${e.key.defaultUnit})',
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 170,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                lineTouchData: LineTouchData(
                  handleBuiltInTouches: true,
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => AppColors.slate900,
                    getTooltipItems: (touchedSpots) {
                      return touchedSpots.map((spot) {
                        if (spot.barIndex < 0 ||
                            spot.barIndex >= activeSeries.length) {
                          return null;
                        }
                        final series = activeSeries[spot.barIndex];
                        final idx = spot.x.toInt();
                        if (idx < 0 || idx >= series.value.length) return null;
                        final log = series.value[idx];
                        final dt = DateFormat('dd MMM yy').format(log.filledAt);
                        return LineTooltipItem(
                          '${series.key.label}: $currency${log.pricePerUnit.toStringAsFixed(2)}/${series.key.defaultUnit}\n$dt',
                          const TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                            fontSize: 11,
                          ),
                        );
                      }).toList();
                    },
                  ),
                ),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (v, _) => Text(
                        v.toStringAsFixed(0),
                        style:
                            TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                ),
                lineBarsData: bars,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _MonthlySpendChart extends StatelessWidget {
  final List<MonthlyMetrics> months;
  final String currency;
  const _MonthlySpendChart({required this.months, required this.currency});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    if (months.isEmpty) {
      return const VaultCard(child: Text('No spend recorded in this period.'));
    }

    final display =
        months.length > 6 ? months.sublist(months.length - 6) : months;

    return VaultCard(
      child: Column(
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 6,
            children: [
              _LegendDot(color: cs.primary, label: 'Fuel'),
              const _LegendDot(color: AppColors.amber500, label: 'Service'),
              const _LegendDot(
                  color: AppColors.sky500, label: 'Ins / FASTag / Challan'),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 180,
            child: BarChart(
              BarChartData(
                borderData: FlBorderData(show: false),
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, _) => Text(
                        '$currency${v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0)}',
                        style:
                            TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= display.length) {
                          return const SizedBox();
                        }
                        final m = display[idx];
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            DateFormat('MMM').format(DateTime(m.year, m.month)),
                            style: TextStyle(
                                fontSize: 10, color: cs.onSurfaceVariant),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: display.asMap().entries.map((entry) {
                  final m = entry.value;
                  final fuelEnd = m.fuelSpend;
                  final serviceEnd = fuelEnd + m.serviceSpend;
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: [
                      BarChartRodData(
                        toY: m.totalSpend,
                        width: 18,
                        borderRadius: BorderRadius.circular(5),
                        rodStackItems: [
                          BarChartRodStackItem(0, fuelEnd, cs.primary),
                          BarChartRodStackItem(
                              fuelEnd, serviceEnd, AppColors.amber500),
                          BarChartRodStackItem(
                              serviceEnd, m.totalSpend, AppColors.sky500),
                        ],
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _MonthlyDistanceChart extends StatelessWidget {
  final List<MonthlyMetrics> months;
  final String distanceUnit;
  const _MonthlyDistanceChart({
    required this.months,
    required this.distanceUnit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final withDist = months.where((m) => m.distanceKm > 0).toList();
    if (withDist.isEmpty) {
      return const VaultCard(
          child: Text('Not enough odometer entries for monthly distance.'));
    }

    final display =
        withDist.length > 6 ? withDist.sublist(withDist.length - 6) : withDist;

    return VaultCard(
      child: SizedBox(
        height: 165,
        child: BarChart(
          BarChartData(
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            titlesData: FlTitlesData(
              topTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles:
                  const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              leftTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  reservedSize: 40,
                  getTitlesWidget: (v, _) => Text(
                    v.toStringAsFixed(0),
                    style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                  ),
                ),
              ),
              bottomTitles: AxisTitles(
                sideTitles: SideTitles(
                  showTitles: true,
                  getTitlesWidget: (v, _) {
                    final idx = v.toInt();
                    if (idx < 0 || idx >= display.length) {
                      return const SizedBox();
                    }
                    final m = display[idx];
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        DateFormat('MMM').format(DateTime(m.year, m.month)),
                        style:
                            TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                      ),
                    );
                  },
                ),
              ),
            ),
            barGroups: display.asMap().entries.map((entry) {
              return BarChartGroupData(
                x: entry.key,
                barRods: [
                  BarChartRodData(
                    toY: entry.value.distanceKm,
                    color: AppColors.sky500,
                    width: 18,
                    borderRadius: BorderRadius.circular(5),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ),
    );
  }
}

class _FuelPriceChart extends StatelessWidget {
  final Map<FuelType, List<dynamic>> priceHistoryByFuel;
  final String currency;
  const _FuelPriceChart({
    required this.priceHistoryByFuel,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final seriesColors = {
      FuelType.petrol: AppColors.emerald500,
      FuelType.diesel: AppColors.amber500,
      FuelType.cng: AppColors.sky500,
    };

    final bars = <LineChartBarData>[];
    priceHistoryByFuel.forEach((fuel, logs) {
      if (logs.length >= 2) {
        bars.add(
          LineChartBarData(
            spots: logs
                .asMap()
                .entries
                .map((e) =>
                    FlSpot(e.key.toDouble(), e.value.pricePerUnit as double))
                .toList(),
            isCurved: true,
            color: seriesColors[fuel] ?? cs.primary,
            barWidth: 2.6,
            dotData: const FlDotData(show: true),
          ),
        );
      }
    });

    if (bars.isEmpty) {
      return const VaultCard(
        child: Text('Log at least 2 fills of a fuel type to view price trends.'),
      );
    }

    return VaultCard(
      child: Column(
        children: [
          Row(
            children: priceHistoryByFuel.keys
                .map((f) => Padding(
                      padding: const EdgeInsets.only(right: 12),
                      child: _LegendDot(
                        color: seriesColors[f] ?? cs.primary,
                        label: '${f.label} ($currency/${f.defaultUnit})',
                      ),
                    ))
                .toList(),
          ),
          const SizedBox(height: 12),
          SizedBox(
            height: 165,
            child: LineChart(
              LineChartData(
                gridData: const FlGridData(show: true, drawVerticalLine: false),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (v, _) => Text(
                        v.toStringAsFixed(0),
                        style:
                            TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                ),
                lineBarsData: bars,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LegendDot extends StatelessWidget {
  final Color color;
  final String label;
  const _LegendDot({required this.color, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 10,
          height: 10,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 5),
        Text(label,
            style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
