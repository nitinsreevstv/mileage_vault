import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../core/theme/app_theme.dart';
import '../providers/vault_providers.dart';
import '../widgets/vault_card.dart';
import '../widgets/vehicle_selector_bar.dart';

class FuelHistoryScreen extends ConsumerWidget {
  const FuelHistoryScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final logsAsync = ref.watch(activeFuelLogsProvider);
    final settings = ref.watch(settingsProvider);
    final cs = Theme.of(context).colorScheme;

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 96),
      children: [
        const VehicleSelectorBar(),
        const SizedBox(height: 12),
        if (activeVehicle == null)
          const VaultCard(child: Text('Add a vehicle first to record fuel fills.'))
        else
          logsAsync.when(
            loading: () => const Center(child: CircularProgressIndicator()),
            error: (e, _) => Text('Error: $e'),
            data: (logs) {
              if (logs.isEmpty) {
                return const VaultCard(
                  child: Text('No fuel logs yet. Tap + to record your first fill.'),
                );
              }
              return Column(
                children: logs.map((log) {
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: VaultCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Row(
                                children: [
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 8, vertical: 3),
                                    decoration: BoxDecoration(
                                      color: cs.primaryContainer,
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: Text(
                                      log.fuelType.label,
                                      style: TextStyle(
                                        fontSize: 11,
                                        fontWeight: FontWeight.w700,
                                        color: cs.onPrimaryContainer,
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Text(
                                    DateFormat('dd MMM yyyy').format(log.filledAt),
                                    style: TextStyle(
                                      fontSize: 13,
                                      color: cs.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
                              IconButton(
                                icon: const Icon(Icons.delete_outline_rounded, size: 19),
                                onPressed: () async {
                                  await ref
                                      .read(vaultRepositoryProvider)
                                      .deleteFuelLog(activeVehicle.id, log.id);
                                  ref.read(dataRefreshTickProvider.notifier).state++;
                                },
                              ),
                            ],
                          ),
                          const SizedBox(height: 6),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${settings.currencySymbol}${log.amountPaid.toStringAsFixed(0)}  •  ${log.actualQuantity.toStringAsFixed(2)} ${log.fuelUnit}',
                                    style: const TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  Text(
                                    'Odo: ${log.odometerKm.toStringAsFixed(1)} ${settings.distanceUnit} @ ${settings.currencySymbol}${log.pricePerUnit.toStringAsFixed(2)}/${log.fuelUnit}',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                ],
                              ),
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.end,
                                children: [
                                  Text(
                                    log.computedMileage != null
                                        ? '${log.computedMileage!.toStringAsFixed(1)} ${settings.distanceUnit}/${log.fuelUnit}'
                                        : 'Baseline',
                                    style: TextStyle(
                                      fontSize: 15,
                                      fontWeight: FontWeight.w800,
                                      color: cs.primary,
                                    ),
                                  ),
                                  if (log.computedDistance != null)
                                    Text(
                                      '+${log.computedDistance!.toStringAsFixed(1)} ${settings.distanceUnit}',
                                      style: TextStyle(
                                        fontSize: 11,
                                        color: cs.onSurfaceVariant,
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          ),
                          if (log.isMixedFuelInterval || log.hasDiscrepancy) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 6,
                              children: [
                                if (log.isMixedFuelInterval)
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: const Text('Mixed fuel interval',
                                        style: TextStyle(fontSize: 11)),
                                    backgroundColor:
                                        AppColors.amber500.withAlpha(30),
                                  ),
                                if (log.hasDiscrepancy)
                                  Chip(
                                    visualDensity: VisualDensity.compact,
                                    label: Text(
                                      'Pump diff: ${log.quantityDiscrepancy >= 0 ? '+' : ''}${log.quantityDiscrepancy.toStringAsFixed(2)} ${log.fuelUnit}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    backgroundColor:
                                        AppColors.rose500.withAlpha(30),
                                  ),
                              ],
                            ),
                          ],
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
