import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/theme/app_theme.dart';
import '../providers/vault_providers.dart';
import '../widgets/vault_card.dart';

class AnalyticsCustomizeScreen extends ConsumerWidget {
  const AnalyticsCustomizeScreen({super.key});

  static const List<HomeAnalyticsWidget> _generalWidgets = [
    HomeAnalyticsWidget.usagePace,
    HomeAnalyticsWidget.kpiGrid,
    HomeAnalyticsWidget.spendDonut,
    HomeAnalyticsWidget.mileageTrend,
    HomeAnalyticsWidget.monthlySpend,
    HomeAnalyticsWidget.monthlyDistance,
    HomeAnalyticsWidget.fuelPrice,
    HomeAnalyticsWidget.maintenanceTracker,
    HomeAnalyticsWidget.garageComparison,
    HomeAnalyticsWidget.yearlySummary,
  ];

  static const List<HomeAnalyticsWidget> _providerWidgets = [
    HomeAnalyticsWidget.providerSpend,
    HomeAnalyticsWidget.providerVolume,
    HomeAnalyticsWidget.providerShare,
    HomeAnalyticsWidget.providerFrequency,
  ];

  IconData _iconFor(HomeAnalyticsWidget widget) {
    return switch (widget) {
      HomeAnalyticsWidget.usagePace => Icons.route_rounded,
      HomeAnalyticsWidget.kpiGrid => Icons.grid_view_rounded,
      HomeAnalyticsWidget.spendDonut => Icons.donut_large_rounded,
      HomeAnalyticsWidget.mileageTrend => Icons.show_chart_rounded,
      HomeAnalyticsWidget.monthlySpend => Icons.bar_chart_rounded,
      HomeAnalyticsWidget.monthlyDistance => Icons.timeline_rounded,
      HomeAnalyticsWidget.fuelPrice => Icons.local_gas_station_rounded,
      HomeAnalyticsWidget.maintenanceTracker => Icons.build_circle_outlined,
      HomeAnalyticsWidget.garageComparison => Icons.compare_arrows_rounded,
      HomeAnalyticsWidget.yearlySummary => Icons.calendar_month_rounded,
      HomeAnalyticsWidget.providerSpend => Icons.payments_rounded,
      HomeAnalyticsWidget.providerVolume => Icons.water_drop_rounded,
      HomeAnalyticsWidget.providerShare => Icons.pie_chart_rounded,
      HomeAnalyticsWidget.providerFrequency => Icons.repeat_rounded,
    };
  }

  Color _accentFor(HomeAnalyticsWidget widget) {
    return switch (widget) {
      HomeAnalyticsWidget.usagePace => AppColors.emerald500,
      HomeAnalyticsWidget.kpiGrid => AppColors.emerald600,
      HomeAnalyticsWidget.spendDonut => AppColors.amber500,
      HomeAnalyticsWidget.mileageTrend => AppColors.sky500,
      HomeAnalyticsWidget.monthlySpend => AppColors.violet500,
      HomeAnalyticsWidget.monthlyDistance => AppColors.sky500,
      HomeAnalyticsWidget.fuelPrice => AppColors.amber500,
      HomeAnalyticsWidget.maintenanceTracker => AppColors.emerald500,
      HomeAnalyticsWidget.garageComparison => AppColors.violet500,
      HomeAnalyticsWidget.yearlySummary => AppColors.rose500,
      HomeAnalyticsWidget.providerSpend => const Color(0xFFDC2626),
      HomeAnalyticsWidget.providerVolume => const Color(0xFF16A34A),
      HomeAnalyticsWidget.providerShare => const Color(0xFF2563EB),
      HomeAnalyticsWidget.providerFrequency => const Color(0xFFF97316),
    };
  }

  Widget _buildToggleCard(
    BuildContext context,
    WidgetRef ref,
    List<HomeAnalyticsWidget> items,
    Set<HomeAnalyticsWidget> selected,
  ) {
    final cs = Theme.of(context).colorScheme;
    return VaultCard(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 6),
      child: Column(
        children: [
          for (int i = 0; i < items.length; i++) ...[
            Builder(
              builder: (_) {
                final item = items[i];
                final accent = _accentFor(item);
                final isEnabled = selected.contains(item);
                return SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  secondary: Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: accent.withAlpha(28),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(_iconFor(item), color: accent, size: 19),
                  ),
                  title: Text(
                    item.title,
                    style: const TextStyle(
                      fontWeight: FontWeight.w700,
                      fontSize: 14,
                    ),
                  ),
                  subtitle: Text(
                    item.subtitle,
                    style: const TextStyle(fontSize: 12),
                  ),
                  value: isEnabled,
                  onChanged: (v) => ref
                      .read(settingsProvider.notifier)
                      .toggleHomeAnalyticsWidget(item, v),
                );
              },
            ),
            if (i < items.length - 1)
              Divider(height: 6, color: cs.outline.withAlpha(110)),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    final selected = settings.homeAnalyticsWidgets;
    final cs = Theme.of(context).colorScheme;
    final total = HomeAnalyticsWidget.values.length;

    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Analytics',
          style: TextStyle(fontWeight: FontWeight.w800),
        ),
        actions: [
          TextButton(
            onPressed: () => ref
                .read(settingsProvider.notifier)
                .setHomeAnalyticsWidgets(
                  const {HomeAnalyticsWidget.usagePace},
                ),
            child: const Text('Default'),
          ),
          TextButton(
            onPressed: () => ref
                .read(settingsProvider.notifier)
                .setHomeAnalyticsWidgets(HomeAnalyticsWidget.values.toSet()),
            child: const Text('All'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 40),
        children: [
          VaultCard(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(9),
                  decoration: BoxDecoration(
                    color: cs.primary.withAlpha(28),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.dashboard_customize_rounded,
                    color: cs.primary,
                    size: 20,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '${selected.length} of $total Analytics Active on Home',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Main Vehicle Card is always pinned on Home. Toggle any extra analytics below.',
                        style: TextStyle(
                          fontSize: 12,
                          color: cs.onSurfaceVariant,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 18),
          Text(
            'Fuel Provider Analytics',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _buildToggleCard(context, ref, _providerWidgets, selected),
          const SizedBox(height: 18),
          Text(
            'General Analytics',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          _buildToggleCard(context, ref, _generalWidgets, selected),
        ],
      ),
    );
  }
}