import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/analytics_aggregator.dart';
import '../providers/vault_providers.dart';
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
                  'Add up to 3 vehicles (single or dual-fuel) to track fuel pump accuracy, mileage averages, and service history completely offline.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: cs.onSurfaceVariant),
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: () => showModalBottomSheet(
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
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.48,
            children: [
              _KpiTile(
                title: 'Last Fill Mileage',
                value: analytics.lastFillMileage != null
                    ? '${analytics.lastFillMileage!.toStringAsFixed(1)} ${settings.distanceUnit}/${analytics.lastFillFuelType?.defaultUnit ?? 'L'}'
                    : '—',
                icon: Icons.speed_rounded,
                accent: cs.primary,
              ),
              _KpiTile(
                title: 'Overall Average',
                value: analytics.overallAverageMileage != null
                    ? '${analytics.overallAverageMileage!.toStringAsFixed(1)} ${settings.distanceUnit}/${activeVehicle.primaryFuel.defaultUnit}'
                    : '—',
                subtitle: activeVehicle.isDualFuel &&
                        analytics.averageMileageByFuel.isNotEmpty
                    ? analytics.averageMileageByFuel.entries
                        .map((e) =>
                            '${e.key.label}: ${e.value.toStringAsFixed(1)}/${e.key.defaultUnit}')
                        .join(' • ')
                    : null,
                icon: Icons.local_gas_station_rounded,
                accent: AppColors.emerald500,
              ),
              _KpiTile(
                title: 'Fuel Cost / ${settings.distanceUnit}',
                value: analytics.fuelCostPerKm != null
                    ? '${settings.currencySymbol}${analytics.fuelCostPerKm!.toStringAsFixed(2)}'
                    : '—',
                subtitle:
                    'Fuel: ${settings.currencySymbol}${analytics.totalFuelSpend.toStringAsFixed(0)}',
                icon: Icons.currency_rupee_rounded,
                accent: AppColors.sky500,
              ),
              _KpiTile(
                title: 'Total Cost / ${settings.distanceUnit}',
                value: analytics.totalCostPerKm != null
                    ? '${settings.currencySymbol}${analytics.totalCostPerKm!.toStringAsFixed(2)}'
                    : '—',
                subtitle:
                    'Service: ${settings.currencySymbol}${analytics.totalServiceSpend.toStringAsFixed(0)}',
                icon: Icons.build_circle_rounded,
                accent: AppColors.amber500,
              ),
            ],
          ),
          const SizedBox(height: 16),

          // Chart 1: Mileage Trend Line Chart
          _SectionTitle('Mileage Trend', '${analytics.totalDistanceKm.toStringAsFixed(0)} ${settings.distanceUnit} tracked'),
          const SizedBox(height: 8),
          _MileageTrendChart(
            analytics: analytics,
            distanceUnit: settings.distanceUnit,
          ),
          const SizedBox(height: 16),

          // Chart 2: Monthly Spend (Fuel vs Service)
          _SectionTitle(
            'Monthly Spend (Fuel vs Service)',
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
          _SectionTitle('Fuel Price History', '${settings.currencySymbol} per unit'),
          const SizedBox(height: 8),
          _FuelPriceChart(
            priceHistoryByFuel: analytics.priceHistoryByFuel,
            currency: settings.currencySymbol,
          ),
          const SizedBox(height: 16),

          // Yearly Summary Table
          if (analytics.yearlyMetrics.isNotEmpty) ...[
            const _SectionTitle('Yearly Summary', 'Fuel + Service'),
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

class _KpiTile extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final IconData icon;
  final Color accent;

  const _KpiTile({
    required this.title,
    required this.value,
    this.subtitle,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return VaultCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: accent),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          if (subtitle != null)
            Text(
              subtitle!,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
            ),
        ],
      ),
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
        height: 190,
        child: LineChart(
          LineChartData(
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            borderData: FlBorderData(show: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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
                        style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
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

    final display = months.length > 6 ? months.sublist(months.length - 6) : months;

    return VaultCard(
      child: Column(
        children: [
          Row(
            children: [
              _LegendDot(color: cs.primary, label: 'Fuel'),
              const SizedBox(width: 14),
              const _LegendDot(color: AppColors.amber500, label: 'Service'),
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
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 44,
                      getTitlesWidget: (v, _) => Text(
                        '$currency${v >= 1000 ? '${(v / 1000).toStringAsFixed(1)}k' : v.toStringAsFixed(0)}',
                        style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= display.length) return const SizedBox();
                        final m = display[idx];
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            DateFormat('MMM').format(DateTime(m.year, m.month)),
                            style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: display.asMap().entries.map((entry) {
                  final m = entry.value;
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: [
                      BarChartRodData(
                        toY: m.totalSpend,
                        width: 18,
                        borderRadius: BorderRadius.circular(5),
                        rodStackItems: [
                          BarChartRodStackItem(0, m.fuelSpend, cs.primary),
                          BarChartRodStackItem(
                              m.fuelSpend, m.totalSpend, AppColors.amber500),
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
      return const VaultCard(child: Text('Not enough odometer entries for monthly distance.'));
    }

    final display = withDist.length > 6 ? withDist.sublist(withDist.length - 6) : withDist;

    return VaultCard(
      child: SizedBox(
        height: 165,
        child: BarChart(
          BarChartData(
            borderData: FlBorderData(show: false),
            gridData: const FlGridData(show: true, drawVerticalLine: false),
            titlesData: FlTitlesData(
              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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
                    if (idx < 0 || idx >= display.length) return const SizedBox();
                    final m = display[idx];
                    return Padding(
                      padding: const EdgeInsets.only(top: 6),
                      child: Text(
                        DateFormat('MMM').format(DateTime(m.year, m.month)),
                        style: TextStyle(fontSize: 10, color: cs.onSurfaceVariant),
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
                .map((e) => FlSpot(e.key.toDouble(), e.value.pricePerUnit as double))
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
                  topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                  bottomTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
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
        Text(label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      ],
    );
  }
}
