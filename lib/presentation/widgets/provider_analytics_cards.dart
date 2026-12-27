import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/services/analytics_aggregator.dart';
import 'vault_card.dart';
import 'vault_motion.dart';

/// 1. Spend by Fuel Provider — Modern Ranked Brand Progress Bars
class ProviderSpendCard extends StatelessWidget {
  final List<FuelProviderMetrics> metrics;
  final String currency;

  const ProviderSpendCard({
    super.key,
    required this.metrics,
    required this.currency,
  });

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) {
      return const _EmptyProviderCard(
        message: 'Log fuel with a Fuel Provider to compare spend by company.',
      );
    }

    final cs = Theme.of(context).colorScheme;
    final numFmt = NumberFormat('#,##0');
    final sorted = List<FuelProviderMetrics>.from(metrics)
      ..sort((a, b) => b.totalSpend.compareTo(a.totalSpend));
    final totalSpend = sorted.fold(0.0, (sum, m) => sum + m.totalSpend);
    final maxSpend = sorted.first.totalSpend;
    final leader = sorted.first;
    final leaderColor = Color(leader.provider.colorValue);

    return VaultCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Total Tagged Fuel Spend',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    RollingCounter(
                      value: totalSpend,
                      formatter: (v) => '$currency${numFmt.format(v.round())}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: leaderColor.withAlpha(26),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: leaderColor.withAlpha(110)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: leaderColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      'Top: ${leader.provider.shortTag}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: leaderColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...sorted.asMap().entries.map((entry) {
            final isLast = entry.key == sorted.length - 1;
            final item = entry.value;
            final brandColor = Color(item.provider.colorValue);
            final barRatio =
                maxSpend > 0 ? (item.totalSpend / maxSpend).clamp(0.06, 1.0) : 0.0;

            return Padding(
              padding: EdgeInsets.only(bottom: isLast ? 0 : 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      _BrandTagBadge(
                        shortTag: item.provider.shortTag,
                        color: brandColor,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item.provider.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            Text(
                              'Avg $currency${numFmt.format(item.avgSpendPerFill.round())}/fill  •  ${item.spendSharePct.toStringAsFixed(0)}%',
                              style: TextStyle(
                                fontSize: 11,
                                color: cs.onSurfaceVariant,
                              ),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        '$currency${numFmt.format(item.totalSpend.round())}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 7),
                  _AnimatedBrandBar(
                    ratio: barRatio,
                    color: brandColor,
                    height: 8,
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

/// 2. Volume (Litres / kg) by Fuel Provider — Interactive Brand-Colored Bar Chart
class ProviderVolumeCard extends StatefulWidget {
  final List<FuelProviderMetrics> metrics;
  final String distanceUnit;

  const ProviderVolumeCard({
    super.key,
    required this.metrics,
    required this.distanceUnit,
  });

  @override
  State<ProviderVolumeCard> createState() => _ProviderVolumeCardState();
}

class _ProviderVolumeCardState extends State<ProviderVolumeCard> {
  bool _showKg = false;

  @override
  Widget build(BuildContext context) {
    if (widget.metrics.isEmpty) {
      return const _EmptyProviderCard(
        message: 'Log fuel with a Fuel Provider to track litres or kg per company.',
      );
    }

    final cs = Theme.of(context).colorScheme;
    final hasLitres = widget.metrics.any((m) => m.totalLitres > 0);
    final hasKg = widget.metrics.any((m) => m.totalKg > 0);
    final bool useKg = hasKg && (!hasLitres || _showKg);
    final unit = useKg ? 'kg' : 'L';

    final filtered = widget.metrics
        .where((m) => (useKg ? m.totalKg : m.totalLitres) > 0)
        .toList()
      ..sort((a, b) => (useKg ? b.totalKg : b.totalLitres)
          .compareTo(useKg ? a.totalKg : a.totalLitres));

    if (filtered.isEmpty) {
      return const _EmptyProviderCard(
        message: 'No fuel volume recorded for this unit in the selected period.',
      );
    }

    final display = filtered.length > 6 ? filtered.sublist(0, 6) : filtered;
    final totalVol = filtered.fold(
      0.0,
      (sum, m) => sum + (useKg ? m.totalKg : m.totalLitres),
    );
    final maxVol =
        useKg ? display.first.totalKg : display.first.totalLitres;
    final safeMaxY = (maxVol * 1.24).clamp(1.0, double.infinity);

    return VaultCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      useKg ? 'Total CNG Filled' : 'Total Fuel Volume',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    RollingCounter(
                      value: totalVol,
                      formatter: (v) => '${v.toStringAsFixed(1)} $unit',
                      style: const TextStyle(
                        fontSize: 21,
                        fontWeight: FontWeight.w800,
                      ),
                    ),
                  ],
                ),
              ),
              if (hasLitres && hasKg)
                SegmentedButton<bool>(
                  showSelectedIcon: false,
                  segments: const [
                    ButtonSegment(value: false, label: Text('Litres')),
                    ButtonSegment(value: true, label: Text('CNG kg')),
                  ],
                  selected: {useKg},
                  onSelectionChanged: (s) {
                    VaultHaptics.select();
                    setState(() => _showKg = s.first);
                  },
                ),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 185,
            child: BarChart(
              BarChartData(
                maxY: safeMaxY,
                alignment: BarChartAlignment.spaceAround,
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
                      final item = display[groupIndex];
                      final vol = useKg ? item.totalKg : item.totalLitres;
                      final pct = totalVol > 0 ? (vol / totalVol) * 100 : 0.0;
                      final lines = <String>[
                        item.provider.label,
                        '${vol.toStringAsFixed(2)} $unit (${pct.toStringAsFixed(0)}%)',
                        if (item.avgMileage != null)
                          'Avg: ${item.avgMileage!.toStringAsFixed(1)} ${widget.distanceUnit}/$unit',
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
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  rightTitles: const AxisTitles(
                    sideTitles: SideTitles(showTitles: false),
                  ),
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 40,
                      getTitlesWidget: (v, _) => Text(
                        '${v.toStringAsFixed(0)}$unit',
                        style: TextStyle(
                          fontSize: 10,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (v, _) {
                        final idx = v.toInt();
                        if (idx < 0 || idx >= display.length) {
                          return const SizedBox.shrink();
                        }
                        final p = display[idx].provider;
                        return Padding(
                          padding: const EdgeInsets.only(top: 6),
                          child: Text(
                            p.shortTag,
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: Color(p.colorValue),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ),
                barGroups: display.asMap().entries.map((entry) {
                  final item = entry.value;
                  final vol = useKg ? item.totalKg : item.totalLitres;
                  final brandColor = Color(item.provider.colorValue);
                  return BarChartGroupData(
                    x: entry.key,
                    barRods: [
                      BarChartRodData(
                        toY: vol,
                        width: display.length <= 3 ? 28 : 20,
                        borderRadius: const BorderRadius.vertical(
                          top: Radius.circular(8),
                        ),
                        gradient: LinearGradient(
                          colors: [
                            brandColor.withAlpha(185),
                            brandColor,
                          ],
                          begin: Alignment.bottomCenter,
                          end: Alignment.topCenter,
                        ),
                        backDrawRodData: BackgroundBarChartRodData(
                          show: true,
                          toY: safeMaxY,
                          color: cs.outline.withAlpha(42),
                        ),
                      ),
                    ],
                  );
                }).toList(),
              ),
            ),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: filtered.map((item) {
              final brandColor = Color(item.provider.colorValue);
              final vol = useKg ? item.totalKg : item.totalLitres;
              return Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: brandColor.withAlpha(22),
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: brandColor.withAlpha(90)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 8,
                      height: 8,
                      decoration: BoxDecoration(
                        color: brandColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    const SizedBox(width: 6),
                    Text(
                      '${item.provider.label}: ${vol.toStringAsFixed(1)} $unit',
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// 3. Pump Share Donut Card — Interactive Fixed-Color Share Breakdown
class ProviderShareDonutCard extends StatefulWidget {
  final List<FuelProviderMetrics> metrics;
  final String currency;

  const ProviderShareDonutCard({
    super.key,
    required this.metrics,
    required this.currency,
  });

  @override
  State<ProviderShareDonutCard> createState() => _ProviderShareDonutCardState();
}

class _ProviderShareDonutCardState extends State<ProviderShareDonutCard> {
  int _touchedIndex = -1;
  bool _bySpend = false;

  @override
  Widget build(BuildContext context) {
    if (widget.metrics.isEmpty) {
      return const _EmptyProviderCard(
        message: 'Log fuel with a Fuel Provider to visualize your pump share.',
      );
    }

    final cs = Theme.of(context).colorScheme;
    final numFmt = NumberFormat('#,##0');
    final sorted = List<FuelProviderMetrics>.from(widget.metrics)
      ..sort((a, b) => _bySpend
          ? b.totalSpend.compareTo(a.totalSpend)
          : b.fillCount.compareTo(a.fillCount));

    final totalFills = sorted.fold(0, (sum, m) => sum + m.fillCount);
    final totalSpend = sorted.fold(0.0, (sum, m) => sum + m.totalSpend);

    final safeTouched =
        (_touchedIndex >= 0 && _touchedIndex < sorted.length)
            ? _touchedIndex
            : -1;
    final focused = safeTouched >= 0 ? sorted[safeTouched] : null;
    final focusedColor =
        focused != null ? Color(focused.provider.colorValue) : cs.primary;

    return VaultCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  'Tap a slice to inspect share',
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
              SegmentedButton<bool>(
                showSelectedIcon: false,
                segments: const [
                  ButtonSegment(value: false, label: Text('Fills')),
                  ButtonSegment(value: true, label: Text('Spend')),
                ],
                selected: {_bySpend},
                onSelectionChanged: (s) {
                  VaultHaptics.select();
                  setState(() {
                    _bySpend = s.first;
                    _touchedIndex = -1;
                  });
                },
              ),
            ],
          ),
          const SizedBox(height: 14),
          SizedBox(
            height: 186,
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
                          if (idx >= 0) VaultHaptics.select();
                          setState(() => _touchedIndex = idx);
                        }
                      },
                    ),
                    sectionsSpace: 3,
                    centerSpaceRadius: 54,
                    sections: sorted.asMap().entries.map((entry) {
                      final isTouched = entry.key == safeTouched;
                      final item = entry.value;
                      final brandColor = Color(item.provider.colorValue);
                      final pct =
                          _bySpend ? item.spendSharePct : item.visitSharePct;
                      return PieChartSectionData(
                        color: brandColor,
                        value: _bySpend
                            ? item.totalSpend
                            : item.fillCount.toDouble(),
                        title: pct >= 12 ? '${pct.round()}%' : '',
                        titleStyle: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                        radius: isTouched ? 30 : 23,
                      );
                    }).toList(),
                  ),
                ),
                SizedBox(
                  width: 96,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        focused?.provider.shortTag ??
                            '${sorted.length} ${sorted.length == 1 ? 'Pump' : 'Pumps'}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: focused != null
                              ? focusedColor
                              : cs.onSurfaceVariant,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        focused != null
                            ? '${(_bySpend ? focused.spendSharePct : focused.visitSharePct).toStringAsFixed(0)}%'
                            : (_bySpend
                                ? '${widget.currency}${numFmt.format(totalSpend.round())}'
                                : '$totalFills ${totalFills == 1 ? 'fill' : 'fills'}'),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      if (focused != null)
                        Text(
                          _bySpend
                              ? '${widget.currency}${numFmt.format(focused.totalSpend.round())}'
                              : '${focused.fillCount} ${focused.fillCount == 1 ? 'fill' : 'fills'}',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: cs.onSurfaceVariant,
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: sorted.asMap().entries.map((entry) {
              final idx = entry.key;
              final item = entry.value;
              final brandColor = Color(item.provider.colorValue);
              final isSelected = idx == safeTouched;
              final pct = _bySpend ? item.spendSharePct : item.visitSharePct;

              return GestureDetector(
                onTap: () {
                  VaultHaptics.select();
                  setState(() {
                    _touchedIndex = isSelected ? -1 : idx;
                  });
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? brandColor.withAlpha(34)
                        : cs.surfaceContainerHighest.withAlpha(130),
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: isSelected
                          ? brandColor
                          : cs.outline.withAlpha(130),
                      width: isSelected ? 1.5 : 1,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        width: 10,
                        height: 10,
                        decoration: BoxDecoration(
                          color: brandColor,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 7),
                      Text(
                        item.provider.label,
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight:
                              isSelected ? FontWeight.w800 : FontWeight.w600,
                        ),
                      ),
                      const SizedBox(width: 6),
                      Text(
                        '${pct.toStringAsFixed(0)}%',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: brandColor,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }
}

/// 4. Fill Frequency by Fuel Provider — Visits, Last Visit & Efficiency Bonus
class ProviderFrequencyCard extends StatelessWidget {
  final List<FuelProviderMetrics> metrics;
  final String distanceUnit;

  const ProviderFrequencyCard({
    super.key,
    required this.metrics,
    required this.distanceUnit,
  });

  @override
  Widget build(BuildContext context) {
    if (metrics.isEmpty) {
      return const _EmptyProviderCard(
        message: 'Log fuel with a Fuel Provider to see visit frequency per brand.',
      );
    }

    final cs = Theme.of(context).colorScheme;
    final dateFmt = DateFormat('dd MMM');
    final sorted = List<FuelProviderMetrics>.from(metrics)
      ..sort((a, b) {
        final cmp = b.fillCount.compareTo(a.fillCount);
        return cmp != 0 ? cmp : b.lastFilledAt.compareTo(a.lastFilledAt);
      });

    final totalFills = sorted.fold(0, (sum, m) => sum + m.fillCount);
    final maxFills = sorted.first.fillCount;
    final fav = sorted.first;
    final favColor = Color(fav.provider.colorValue);

    return VaultCard(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Most Visited Provider',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      fav.provider.label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.w800,
                        color: favColor,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: cs.surfaceContainerHighest.withAlpha(170),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: cs.outline.withAlpha(130)),
                ),
                child: Text(
                  '$totalFills ${totalFills == 1 ? 'total fill' : 'total fills'}',
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 14),
          ...sorted.asMap().entries.map((entry) {
            final idx = entry.key;
            final isLast = idx == sorted.length - 1;
            final item = entry.value;
            final brandColor = Color(item.provider.colorValue);
            final barRatio =
                maxFills > 0 ? (item.fillCount / maxFills).clamp(0.08, 1.0) : 0.0;
            final unitLabel =
                item.totalKg > 0 && item.totalLitres == 0 ? 'kg' : 'L';

            return Column(
              children: [
                Row(
                  children: [
                    _BrandTagBadge(
                      shortTag: item.provider.shortTag,
                      color: brandColor,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Flexible(
                                child: Text(
                                  item.provider.label,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                              if (item.avgMileage != null) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: AppColors.emerald500.withAlpha(24),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    '${item.avgMileage!.toStringAsFixed(1)} $distanceUnit/$unitLabel',
                                    style: const TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      color: AppColors.emerald600,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Last visit: ${dateFmt.format(item.lastFilledAt)}  •  ${item.visitSharePct.toStringAsFixed(0)}% of fills',
                            style: TextStyle(
                              fontSize: 11,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: brandColor.withAlpha(28),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        '${item.fillCount}×',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: brandColor,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _AnimatedBrandBar(
                  ratio: barRatio,
                  color: brandColor,
                  height: 6,
                ),
                if (!isLast)
                  Divider(
                    height: 20,
                    color: cs.outline.withAlpha(110),
                  ),
              ],
            );
          }),
        ],
      ),
    );
  }
}

class _BrandTagBadge extends StatelessWidget {
  final String shortTag;
  final Color color;

  const _BrandTagBadge({
    required this.shortTag,
    required this.color,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 42,
      height: 36,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: color.withAlpha(120)),
      ),
      child: Text(
        shortTag,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.w800,
          color: color,
        ),
      ),
    );
  }
}

class _AnimatedBrandBar extends StatelessWidget {
  final double ratio;
  final Color color;
  final double height;

  const _AnimatedBrandBar({
    required this.ratio,
    required this.color,
    this.height = 7,
  });

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    final disableAnim = MediaQuery.disableAnimationsOf(context);
    final clamped = ratio.clamp(0.0, 1.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(height),
      child: Container(
        height: height,
        width: double.infinity,
        color: cs.outline.withAlpha(65),
        alignment: Alignment.centerLeft,
        child: TweenAnimationBuilder<double>(
          tween: Tween<double>(
            begin: disableAnim ? clamped : 0.0,
            end: clamped,
          ),
          duration: disableAnim
              ? Duration.zero
              : const Duration(milliseconds: 520),
          curve: Curves.easeOutCubic,
          builder: (context, value, _) {
            return FractionallySizedBox(
              widthFactor: value,
              child: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [color.withAlpha(195), color],
                  ),
                  borderRadius: BorderRadius.circular(height),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}

class _EmptyProviderCard extends StatelessWidget {
  final String message;
  const _EmptyProviderCard({required this.message});

  @override
  Widget build(BuildContext context) {
    final cs = Theme.of(context).colorScheme;
    return VaultCard(
      padding: const EdgeInsets.all(16),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: cs.primary.withAlpha(24),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(
              Icons.local_gas_station_rounded,
              color: cs.primary,
              size: 20,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              message,
              style: TextStyle(fontSize: 13, color: cs.onSurfaceVariant),
            ),
          ),
        ],
      ),
    );
  }
}