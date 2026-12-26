import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/fuel_log.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/analytics_aggregator.dart';
import 'vault_card.dart';
import 'vault_motion.dart';

/// 1. Hero Vehicle Summary Card
/// 1. Hero Vehicle Summary Card (Animated Gauge Ring + Shimmer + Rolling Numbers)
class HeroVehicleCard extends StatelessWidget {
  final Vehicle vehicle;
  final VehicleAnalyticsSnapshot analytics;
  final AnalyticsTimeframe timeframe;
  final String currency;
  final String distanceUnit;

  const HeroVehicleCard({
    super.key,
    required this.vehicle,
    required this.analytics,
    required this.timeframe,
    required this.currency,
    required this.distanceUnit,
  });

  double _gaugeProgress(double? avg) {
    if (avg == null || avg <= 0) return 0.0;
    final double maxScale;
    if (vehicle.vehicleType.code != 'CAR') {
      maxScale = 70.0;
    } else if (vehicle.primaryFuel == FuelType.cng) {
      maxScale = 35.0;
    } else {
      maxScale = 28.0;
    }
    return (avg / maxScale).clamp(0.12, 1.0);
  }

  @override
  Widget build(BuildContext context) {
    final numFmt = NumberFormat('#,##0');
    final odo = analytics.latestOdometerKm ?? vehicle.initialOdometer;
    final avg = analytics.overallAverageMileage;
    final delta = analytics.mileageDeltaFromAvg;
    final fuelUnit =
        analytics.lastFillFuelType?.defaultUnit ?? vehicle.primaryFuel.defaultUnit;

    return AmbientCardShimmer(
      borderRadius: 18,
      child: VaultCard(
        padding: const EdgeInsets.all(18),
        gradient: const LinearGradient(
          colors: [AppColors.slate900, AppColors.emerald900],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderColor: AppColors.emerald600.withAlpha(130),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                EmeraldGaugeRing(
                  progress: _gaugeProgress(avg),
                  valueText: avg != null ? avg.toStringAsFixed(1) : '--',
                  unitText: '$distanceUnit/${vehicle.primaryFuel.defaultUnit}',
                  size: 76,
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            vehicle.vehicleType.code == 'CAR'
                                ? Icons.directions_car_rounded
                                : Icons.two_wheeler_rounded,
                            color: AppColors.emerald400,
                            size: 16,
                          ),
                          const SizedBox(width: 6),
                          Expanded(
                            child: Text(
                              vehicle.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Text(
                        [
                          vehicle.supportedFuels.map((f) => f.label).join(' + '),
                          if (vehicle.registrationNo != null &&
                              vehicle.registrationNo!.isNotEmpty)
                            vehicle.registrationNo!,
                        ].join('  •  '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: AppColors.slate200,
                          fontSize: 12,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (delta != null) ...[
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 9,
                            vertical: 4,
                          ),
                          decoration: BoxDecoration(
                            color: (delta >= 0
                                    ? AppColors.emerald500
                                    : AppColors.rose500)
                                .withAlpha(48),
                            borderRadius: BorderRadius.circular(20),
                            border: Border.all(
                              color: (delta >= 0
                                      ? AppColors.emerald400
                                      : AppColors.rose500)
                                  .withAlpha(180),
                            ),
                          ),
                          child: Text(
                            '${delta >= 0 ? '▲ +' : '▼ '}${delta.toStringAsFixed(1)} $distanceUnit/$fuelUnit vs avg',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: delta >= 0
                                  ? AppColors.emerald100
                                  : const Color(0xFFFFE4E6),
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(55),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _HeroMetric(
                      label: 'Odometer',
                      value: odo,
                      begin: odo > 100 ? odo * 0.92 : 0,
                      formatter: (v) =>
                          '${numFmt.format(v.round())} $distanceUnit',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 30,
                    color: Colors.white.withAlpha(32),
                  ),
                  Expanded(
                    child: _HeroMetric(
                      label: 'Spend (${timeframe.label})',
                      value: analytics.totalSpend,
                      formatter: (v) => '$currency${numFmt.format(v.round())}',
                    ),
                  ),
                  Container(
                    width: 1,
                    height: 30,
                    color: Colors.white.withAlpha(32),
                  ),
                  Expanded(
                    child: _HeroMetric(
                      label: 'Driven (${timeframe.label})',
                      value: analytics.totalDistanceKm,
                      formatter: (v) =>
                          '${numFmt.format(v.round())} $distanceUnit',
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _HeroMetric extends StatelessWidget {
  final String label;
  final double value;
  final double? begin;
  final String Function(double) formatter;

  const _HeroMetric({
    required this.label,
    required this.value,
    this.begin,
    required this.formatter,
  });

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
            color: AppColors.slate400,
            fontSize: 11,
            fontWeight: FontWeight.w500,
          ),
        ),
        const SizedBox(height: 3),
        RollingCounter(
          value: value,
          begin: begin,
          formatter: formatter,
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: Colors.white,
            fontSize: 14,
            fontWeight: FontWeight.w800,
          ),
        ),
      ],
    );
  }
}

/// 2. Pro KPI Grid with Efficiency & Month-over-Month Delta Badges
class ProKpiGrid extends StatelessWidget {
  final Vehicle vehicle;
  final VehicleAnalyticsSnapshot analytics;
  final String currency;
  final String distanceUnit;

  const ProKpiGrid({
    super.key,
    required this.vehicle,
    required this.analytics,
    required this.currency,
    required this.distanceUnit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final numFmt = NumberFormat('#,##0');
    final mileageDelta = analytics.mileageDeltaFromAvg;
    final momDelta = analytics.monthlySpendDeltaPct;
    final lastAccuracy = analytics.mileageTrendPoints.isNotEmpty
        ? analytics.mileageTrendPoints.last.mileageAccuracy
        : null;
    final Color? accColor = switch (lastAccuracy) {
      MileageAccuracy.exact => AppColors.emerald600,
      MileageAccuracy.gaugeEstimate => AppColors.amber500,
      MileageAccuracy.rolling => AppColors.slate500,
      null => null,
    };
    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 10,
      crossAxisSpacing: 10,
      childAspectRatio: 1.32,
      children: [
        _ProKpiTile(
          title: 'Last Fill Mileage',
          value: analytics.lastFillMileage != null
              ? '${analytics.lastFillMileage!.toStringAsFixed(1)} $distanceUnit/${analytics.lastFillFuelType?.defaultUnit ?? 'L'}'
              : '—',
          badgeText: mileageDelta != null
              ? '${mileageDelta >= 0 ? '▲ +' : '▼ '}${mileageDelta.toStringAsFixed(1)} vs avg'
              : null,
          badgePositive: mileageDelta != null ? mileageDelta >= 0 : null,
          tagText: lastAccuracy?.label,
          tagColor: accColor,
          icon: Icons.speed_rounded,
          accent: cs.primary,
        ),
        _ProKpiTile(
          title: 'Overall Average',
          value: analytics.overallAverageMileage != null
              ? '${analytics.overallAverageMileage!.toStringAsFixed(1)} $distanceUnit/${vehicle.primaryFuel.defaultUnit}'
              : '—',
          subtitle: vehicle.isDualFuel &&
                  analytics.averageMileageByFuel.isNotEmpty
              ? analytics.averageMileageByFuel.entries
                  .map((e) =>
                      '${e.key.label}: ${e.value.toStringAsFixed(1)}/${e.key.defaultUnit}')
                  .join(' • ')
              : '${analytics.mileageTrendPoints.length} tracked intervals',
          icon: Icons.local_gas_station_rounded,
          accent: AppColors.emerald500,
        ),
        _ProKpiTile(
          title: 'Fuel Cost / $distanceUnit',
          value: analytics.fuelCostPerKm != null
              ? '$currency${analytics.fuelCostPerKm!.toStringAsFixed(2)}'
              : '—',
          subtitle:
              'Fuel: $currency${numFmt.format(analytics.totalFuelSpend.round())}',
          icon: Icons.currency_rupee_rounded,
          accent: AppColors.sky500,
        ),
        _ProKpiTile(
          title: 'Total Cost / $distanceUnit',
          value: analytics.totalCostPerKm != null
              ? '$currency${analytics.totalCostPerKm!.toStringAsFixed(2)}'
              : '—',
          badgeText: momDelta != null
              ? '${momDelta > 0 ? '▲ +' : '▼ '}${momDelta.abs().toStringAsFixed(0)}% MoM'
              : null,
          // Lower spend month-over-month is positive (green)
          badgePositive: momDelta != null ? momDelta <= 0 : null,
          subtitle:
              'All-in: $currency${numFmt.format(analytics.totalSpend.round())}',
          icon: Icons.account_balance_wallet_rounded,
          accent: AppColors.amber500,
        ),
      ],
    );
  }
}

class _ProKpiTile extends StatelessWidget {
  final String title;
  final String value;
  final String? subtitle;
  final String? badgeText;
  final bool? badgePositive;
  final String? tagText;
  final Color? tagColor;
  final IconData icon;
  final Color accent;

  const _ProKpiTile({
    required this.title,
    required this.value,
    this.subtitle,
    this.badgeText,
    this.badgePositive,
    this.tagText,
    this.tagColor,
    required this.icon,
    required this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final badgeColor =
        (badgePositive ?? true) ? AppColors.emerald600 : AppColors.rose500;

    return VaultCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(5),
                decoration: BoxDecoration(
                  color: accent.withAlpha(28),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(icon, size: 15, color: accent),
              ),
              const SizedBox(width: 7),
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
              // Accuracy tag (Exact / Est. / Approx.)
              if (tagText != null && tagColor != null) ...[
                const SizedBox(width: 4),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                  decoration: BoxDecoration(
                    color: tagColor!.withAlpha(28),
                    borderRadius: BorderRadius.circular(5),
                  ),
                  child: Text(
                    tagText!,
                    style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: tagColor,
                    ),
                  ),
                ),
              ],
            ],
          ),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w800),
          ),
          Row(
            children: [
              if (badgeText != null)
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: badgeColor.withAlpha(28),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(
                    badgeText!,
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                      color: badgeColor,
                    ),
                  ),
                )
              else if (subtitle != null)
                Expanded(
                  child: Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}

/// 3. Interactive Ownership Spend Donut Chart + Progress Bars
class OwnershipSpendDonutCard extends StatefulWidget {
  final VehicleAnalyticsSnapshot analytics;
  final String currency;

  const OwnershipSpendDonutCard({
    super.key,
    required this.analytics,
    required this.currency,
  });

  @override
  State<OwnershipSpendDonutCard> createState() =>
      _OwnershipSpendDonutCardState();
}

class _SpendSlice {
  final String label;
  final double amount;
  final Color color;
  const _SpendSlice(this.label, this.amount, this.color);
}

class _OwnershipSpendDonutCardState extends State<OwnershipSpendDonutCard> {
  int _touchedIndex = -1;

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final numFmt = NumberFormat('#,##0');
    final a = widget.analytics;

   final allSlices = [
      _SpendSlice('Fuel', a.totalFuelSpend, cs.primary),
      _SpendSlice(
          'Service & Maintenance', a.totalServiceSpend, AppColors.amber500),
      _SpendSlice('Insurance', a.totalInsuranceSpend, AppColors.sky500),
      _SpendSlice('FASTag Recharges', a.totalFastagSpend, AppColors.violet500),
      _SpendSlice('Paid Challans', a.totalChallanSpend, AppColors.rose500),
      if (a.totalPucSpend > 0)
        _SpendSlice('PUC Fees', a.totalPucSpend, const Color(0xFF14B8A6)),
    ];

    final activeSlices = allSlices.where((s) => s.amount > 0).toList();
    if (a.totalSpend <= 0 || activeSlices.isEmpty) {
      return const VaultCard(
        child: Text('No expenses recorded in this period.'),
      );
    }

    final safeTouched =
        (_touchedIndex >= 0 && _touchedIndex < activeSlices.length)
            ? _touchedIndex
            : -1;
    final focusedSlice = safeTouched >= 0 ? activeSlices[safeTouched] : null;

    return VaultCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          SizedBox(
            height: 176,
            child: Stack(
              alignment: Alignment.center,
              children: [
                PieChart(
                  PieChartData(
                    pieTouchData: PieTouchData(
                      touchCallback: (event, response) {
                        if (!event.isInterestedForInteractions ||
                            response == null ||
                            response.touchedSection == null) {
                          if (_touchedIndex != -1) {
                            setState(() => _touchedIndex = -1);
                          }
                          return;
                        }
                        final idx =
                            response.touchedSection!.touchedSectionIndex;
                        if (idx != _touchedIndex) {
                          setState(() => _touchedIndex = idx);
                        }
                      },
                    ),
                    sectionsSpace: 2.5,
                    centerSpaceRadius: 50,
                    sections: activeSlices.asMap().entries.map((entry) {
                      final isTouched = entry.key == safeTouched;
                      return PieChartSectionData(
                        color: entry.value.color,
                        value: entry.value.amount,
                        title: '',
                        radius: isTouched ? 26 : 20,
                      );
                    }).toList(),
                  ),
                ),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      focusedSlice?.label.split(' ').first ?? 'Total',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      '${widget.currency}${numFmt.format((focusedSlice?.amount ?? a.totalSpend).round())}',
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                    if (focusedSlice != null)
                      Text(
                        '${(focusedSlice.amount / a.totalSpend * 100).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w700,
                          color: focusedSlice.color,
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          ...allSlices.map((slice) {
            final ratio = a.totalSpend > 0 ? slice.amount / a.totalSpend : 0.0;
            final highlighted = focusedSlice?.label == slice.label;
            return Padding(
              padding: const EdgeInsets.only(bottom: 10),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: slice.color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          slice.label,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight:
                                highlighted ? FontWeight.w800 : FontWeight.w600,
                          ),
                        ),
                      ),
                      Text(
                        '${(ratio * 100).toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 78,
                        child: Text(
                          '${widget.currency}${numFmt.format(slice.amount.round())}',
                          textAlign: TextAlign.end,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 5),
                  ClipRRect(
                    borderRadius: BorderRadius.circular(6),
                    child: LinearProgressIndicator(
                      value: ratio.clamp(0.0, 1.0),
                      minHeight: highlighted ? 7 : 5,
                      backgroundColor: cs.outline.withAlpha(90),
                      valueColor: AlwaysStoppedAnimation<Color>(slice.color),
                    ),
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }
}

/// 4. Usage Pace Card (Daily Drive, Refill Interval, Estimated Monthly Fuel Cost)
/// 4. Usage Pace Card (Daily Drive, Refill Interval, Estimated Monthly Fuel Cost)
class UsagePaceCard extends StatelessWidget {
  final UsagePaceMetrics? pace;
  final String currency;
  final String distanceUnit;

  const UsagePaceCard({
    super.key,
    required this.pace,
    required this.currency,
    required this.distanceUnit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final numFmt = NumberFormat('#,##0');

    if (pace == null) {
      return const VaultCard(
        child: Text(
          'Log at least 2 fuel fills on different days to calculate your daily usage pace and monthly fuel estimate.',
        ),
      );
    }

    return VaultCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: _PaceColumn(
                  icon: Icons.route_rounded,
                  color: AppColors.emerald500,
                  label: 'Daily Drive',
                  value: pace!.avgKmPerDay,
                  formatter: (v) => '${v.toStringAsFixed(1)} $distanceUnit',
                ),
              ),
              Expanded(
                child: _PaceColumn(
                  icon: Icons.schedule_rounded,
                  color: AppColors.sky500,
                  label: 'Refill Cycle',
                  value: pace!.avgDaysBetweenFills,
                  formatter: (v) => '${v.toStringAsFixed(0)} days',
                ),
              ),
              Expanded(
                child: _PaceColumn(
                  icon: Icons.payments_rounded,
                  color: AppColors.amber500,
                  label: 'Est. Monthly Fuel',
                  value: pace!.estimatedMonthlyFuelCost,
                  formatter: (v) => '$currency${numFmt.format(v.round())}',
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            'Projected from ${pace!.trackedDays} tracked days in the selected timeframe.',
            style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}

class _PaceColumn extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String label;
  final double value;
  final String Function(double) formatter;

  const _PaceColumn({
    required this.icon,
    required this.color,
    required this.label,
    required this.value,
    required this.formatter,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: color),
        const SizedBox(height: 6),
        RollingCounter(
          value: value,
          formatter: formatter,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
        ),
        const SizedBox(height: 2),
        Text(
          label,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
        ),
      ],
    );
  }
}

/// 5. "Since Last Changed" Maintenance Tracker
class MaintenanceTrackerCard extends StatelessWidget {
  final List<PartMaintenanceStatus> trackers;
  final String distanceUnit;

  const MaintenanceTrackerCard({
    super.key,
    required this.trackers,
    required this.distanceUnit,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final numFmt = NumberFormat('#,##0');
    final dateFmt = DateFormat('dd MMM yyyy');

    if (trackers.isEmpty) {
      return const VaultCard(
        child: Text(
          'No replaced parts logged yet. When you record replaced parts in a Service entry, MileageVault tracks km and days since last change here.',
        ),
      );
    }

    return VaultCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        children: trackers.asMap().entries.map((entry) {
          final isLast = entry.key == trackers.length - 1;
          final part = entry.value;
          final km = part.kmSinceChanged;
          final bool dueAttention =
              (km != null && km >= 5000) || part.daysSinceChanged >= 180;
          final accent = dueAttention ? AppColors.amber500 : cs.primary;

          return Column(
            children: [
              Row(
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: accent.withAlpha(28),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.build_circle_outlined,
                      size: 18,
                      color: accent,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          part.partName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${dateFmt.format(part.lastChangedAt)}  •  ${numFmt.format(part.lastChangedOdometer.round())} $distanceUnit',
                          style: TextStyle(
                            fontSize: 11,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      if (km != null)
                        Text(
                          '+${numFmt.format(km.round())} $distanceUnit',
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: accent,
                          ),
                        ),
                      Text(
                        part.daysSinceChanged == 0
                            ? 'Today'
                            : '${part.daysSinceChanged}d ago',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
              if (!isLast)
                Divider(
                  height: 18,
                  color: cs.outline.withAlpha(130),
                ),
            ],
          );
        }).toList(),
      ),
    );
  }
}

/// 6. Conditional Garage Comparison Card (shown only when 2+ vehicles have data)
class GarageComparisonCard extends StatelessWidget {
  final List<VehicleComparisonItem> items;
  final String activeVehicleId;
  final String currency;
  final String distanceUnit;
  final ValueChanged<String> onSelectVehicle;

  const GarageComparisonCard({
    super.key,
    required this.items,
    required this.activeVehicleId,
    required this.currency,
    required this.distanceUnit,
    required this.onSelectVehicle,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final numFmt = NumberFormat('#,##0');

    final withCost = items.where((i) => i.totalCostPerKm != null).toList();
    String? bestValueVehicleId;
    if (withCost.length >= 2) {
      withCost.sort(
        (a, b) => a.totalCostPerKm!.compareTo(b.totalCostPerKm!),
      );
      bestValueVehicleId = withCost.first.vehicle.id;
    }

    return Column(
      children: items.map((item) {
        final isActive = item.vehicle.id == activeVehicleId;
        final isBest = item.vehicle.id == bestValueVehicleId;

        return Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: VaultCard(
            padding: const EdgeInsets.all(14),
            borderColor: isActive ? cs.primary : null,
            onTap: () => onSelectVehicle(item.vehicle.id),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      item.vehicle.vehicleType.code == 'CAR'
                          ? Icons.directions_car_rounded
                          : Icons.two_wheeler_rounded,
                      size: 18,
                      color: isActive ? cs.primary : cs.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        item.vehicle.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                    if (isBest)
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.emerald500.withAlpha(32),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Best Value',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.emerald600,
                          ),
                        ),
                      ),
                    if (isActive) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 3,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primaryContainer,
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: Text(
                          'Viewing',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: cs.onPrimaryContainer,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _CompareMetric(
                        label: 'Total Spend',
                        value: '$currency${numFmt.format(item.totalSpend.round())}',
                      ),
                    ),
                    Expanded(
                      child: _CompareMetric(
                        label: 'Avg Mileage',
                        value: item.overallMileage != null
                            ? '${item.overallMileage!.toStringAsFixed(1)} $distanceUnit/${item.vehicle.primaryFuel.defaultUnit}'
                            : '—',
                      ),
                    ),
                    Expanded(
                      child: _CompareMetric(
                        label: 'Cost / $distanceUnit',
                        value: item.totalCostPerKm != null
                            ? '$currency${item.totalCostPerKm!.toStringAsFixed(2)}'
                            : '—',
                        accent: isBest ? AppColors.emerald600 : null,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      }).toList(),
    );
  }
}

class _CompareMetric extends StatelessWidget {
  final String label;
  final String value;
  final Color? accent;

  const _CompareMetric({
    required this.label,
    required this.value,
    this.accent,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(fontSize: 11, color: cs.onSurfaceVariant),
        ),
        const SizedBox(height: 2),
        Text(
          value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w800,
            color: accent,
          ),
        ),
      ],
    );
  }
}