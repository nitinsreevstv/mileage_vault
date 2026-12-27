import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/fuel_log.dart';
import '../providers/vault_providers.dart';
import '../widgets/vault_card.dart';
import '../widgets/vehicle_selector_bar.dart';

class FuelHistoryScreen extends ConsumerWidget {
  const FuelHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final fuelLogsAsync = ref.watch(activeFuelLogsProvider);
    final settings = ref.watch(settingsProvider);
    final cs = Theme.of(context).colorScheme;
    final dateFmt = DateFormat('dd MMM yyyy');
    final numFmt = NumberFormat('#,##0');

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        const VehicleSelectorBar(),
        const SizedBox(height: 12),
        if (activeVehicle == null)
          const VaultCard(
            child: Text('Add a vehicle first to start logging fuel fills.'),
          )
        else
          fuelLogsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (logs) {
              if (logs.isEmpty) {
                return const VaultCard(
                  child: Text(
                    'No fuel logs yet. Tap Log Fuel below to record your baseline odometer.',
                  ),
                );
              }

              return Column(
                children: logs.map((log) {
                  final Color? accColor = switch (log.mileageAccuracy) {
                    MileageAccuracy.exact => AppColors.emerald600,
                    MileageAccuracy.gaugeEstimate => AppColors.amber500,
                    MileageAccuracy.rolling => AppColors.slate500,
                    null => null,
                  };

                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: VaultCard(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // Top row: badges on left, date & amount on right
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(
                                child: Wrap(
                                  spacing: 6,
                                  runSpacing: 6,
                                  children: [
                                    if (log.fuelProvider != null)
                                      _StatusPill(
                                        label: log.fuelProvider!.label,
                                        color: Color(
                                          log.fuelProvider!.colorValue,
                                        ),
                                        dotOnly: true,
                                      ),
                                    if (log.isFullTank)
                                      const _StatusPill(
                                        label: 'Full Tank',
                                        color: AppColors.emerald600,
                                        icon: Icons.local_gas_station_rounded,
                                      )
                                    else if (log.tankLevelAfterPct != null)
                                      _StatusPill(
                                        label:
                                            'Tank ${log.tankLevelAfterPct!.toInt()}%',
                                        color: AppColors.sky500,
                                      ),
                                    if (log.isMixedFuelInterval)
                                      const _StatusPill(
                                        label: 'Mixed Fuel',
                                        color: AppColors.amber500,
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 8),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    '${settings.currencySymbol}${numFmt.format(log.amountPaid.round())}',
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                      color: cs.primary,
                                    ),
                                  ),
                                  Text(
                                    dateFmt.format(log.filledAt),
                                    style: TextStyle(
                                      fontSize: 11,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          // Middle row: odometer & qty on left, mileage & accuracy badge on right
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      '${numFmt.format(log.odometerKm.round())} ${settings.distanceUnit}${log.computedDistance != null ? '  (+${numFmt.format(log.computedDistance!.round())} ${settings.distanceUnit})' : ''}',
                                      style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '${log.actualQuantity.toStringAsFixed(2)} ${log.fuelUnit}  @  ${settings.currencySymbol}${log.pricePerUnit.toStringAsFixed(2)}/${log.fuelUnit}',
                                      style: TextStyle(
                                        fontSize: 12,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  if (log.computedMileage != null) ...[
                                    Text(
                                      '${log.computedMileage!.toStringAsFixed(1)} ${settings.distanceUnit}/${log.fuelUnit}',
                                      style: const TextStyle(
                                        fontSize: 15,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                    if (log.mileageAccuracy != null &&
                                        accColor != null) ...[
                                      const SizedBox(height: 4),
                                      _StatusPill(
                                        label: log.mileageAccuracy!.label,
                                        color: accColor,
                                      ),
                                    ],
                                  ] else
                                    Text(
                                      'Baseline',
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          if (log.hasDiscrepancy) ...[
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 8,
                                vertical: 5,
                              ),
                              decoration: BoxDecoration(
                                color: (log.quantityDiscrepancy < 0
                                        ? AppColors.rose500
                                        : AppColors.emerald500)
                                    .withAlpha(24),
                                borderRadius: BorderRadius.circular(8),
                              ),
                              child: Text(
                                log.quantityDiscrepancy < 0
                                    ? 'Pump short: ${log.quantityDiscrepancy.toStringAsFixed(2)} ${log.fuelUnit} (${settings.currencySymbol}${log.monetaryDiscrepancy.abs().toStringAsFixed(1)} less)'
                                    : 'Pump bonus: +${log.quantityDiscrepancy.toStringAsFixed(2)} ${log.fuelUnit} (+${settings.currencySymbol}${log.monetaryDiscrepancy.abs().toStringAsFixed(1)})',
                                style: TextStyle(
                                  fontSize: 11,
                                  fontWeight: FontWeight.w700,
                                  color: log.quantityDiscrepancy < 0
                                      ? AppColors.rose500
                                      : AppColors.emerald600,
                                ),
                              ),
                            ),
                          ],
                          if ((log.stationName != null &&
                                  log.stationName!.isNotEmpty) ||
                              (log.notes != null && log.notes!.isNotEmpty)) ...[
                            const SizedBox(height: 8),
                            Row(
                              children: [
                                if (log.stationName != null &&
                                    log.stationName!.isNotEmpty) ...[
                                  Icon(
                                    Icons.location_on_outlined,
                                    size: 13,
                                    color: cs.onSurfaceVariant,
                                  ),
                                  const SizedBox(width: 4),
                                ],
                                Expanded(
                                  child: Text(
                                    [
                                      if (log.stationName != null &&
                                          log.stationName!.isNotEmpty)
                                        log.stationName!,
                                      if (log.notes != null &&
                                          log.notes!.isNotEmpty)
                                        log.notes!,
                                    ].join('  •  '),
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          Align(
                            alignment: Alignment.centerRight,
                            child: IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(
                                Icons.delete_outline_rounded,
                                size: 19,
                              ),
                              onPressed: () async {
                                final messenger = ScaffoldMessenger.of(context);
                                final repo = ref.read(vaultRepositoryProvider);
                                final tickNotifier =
                                    ref.read(dataRefreshTickProvider.notifier);

                                final confirm = await showDialog<bool>(
                                  context: context,
                                  builder: (dialogCtx) => AlertDialog(
                                    title: const Text('Delete Fuel Log?'),
                                    content: Text(
                                      'Delete ${dateFmt.format(log.filledAt)} fuel entry (${settings.currencySymbol}${log.amountPaid.toStringAsFixed(0)})? Mileage for subsequent fills will be recalculated.',
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogCtx, false),
                                        child: const Text('Cancel'),
                                      ),
                                      FilledButton(
                                        onPressed: () =>
                                            Navigator.pop(dialogCtx, true),
                                        child: const Text('Delete'),
                                      ),
                                    ],
                                  ),
                                );
                                if (confirm != true) return;

                                try {
                                  await repo.deleteFuelLog(
                                    activeVehicle.id,
                                    log.id,
                                  );
                                  tickNotifier.state++;
                                  messenger.showSnackBar(
                                    const SnackBar(
                                      content: Text('Fuel log deleted.'),
                                    ),
                                  );
                                } catch (e) {
                                  messenger.showSnackBar(
                                    SnackBar(
                                      content:
                                          Text('Failed to delete fuel log: $e'),
                                    ),
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                }).toList(),
              );
            },
          ),
      ],
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;
  final IconData? icon;
  final bool dotOnly;

  const _StatusPill({
    required this.label,
    required this.color,
    this.icon,
    this.dotOnly = false,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
      decoration: BoxDecoration(
        color: color.withAlpha(28),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dotOnly) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: color,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 5),
          ] else if (icon != null) ...[
            Icon(icon, size: 11, color: color),
            const SizedBox(width: 4),
          ],
          Text(
            label,
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              color: color,
            ),
          ),
        ],
      ),
    );
  }
}