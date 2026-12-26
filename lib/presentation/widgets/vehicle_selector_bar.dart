import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../providers/vault_providers.dart';
import '../screens/add_vehicle_sheet.dart';
import 'vault_motion.dart';

class VehicleSelectorBar extends ConsumerWidget {
  const VehicleSelectorBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final activeVehicle = ref.watch(activeVehicleProvider);
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    return vehiclesAsync.when(
      loading: () => const SizedBox(height: 44),
      error: (e, _) => Text('Error: $e'),
      data: (vehicles) {
        return SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: Row(
            children: [
              ...vehicles.map((v) {
                final selected = activeVehicle?.id == v.id;
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: TactileBounce(
                    pressedScale: 0.95,
                    child: Material(
                      color: Colors.transparent,
                      borderRadius: BorderRadius.circular(14),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(14),
                        onTap: () {
                          if (!selected) VaultHaptics.select();
                          ref.read(selectedVehicleIdProvider.notifier).state =
                              v.id;
                        },
                        child: AnimatedContainer(
                          duration: const Duration(milliseconds: 220),
                          curve: Curves.easeOutCubic,
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 9,
                          ),
                          decoration: BoxDecoration(
                            color: selected
                                ? cs.primaryContainer
                                : (isDark
                                    ? cs.surfaceContainerHighest
                                    : Colors.white),
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(
                              color: selected ? cs.primary : cs.outline,
                              width: selected ? 1.5 : 1,
                            ),
                            boxShadow: selected
                                ? [
                                    BoxShadow(
                                      color: cs.primary.withAlpha(45),
                                      blurRadius: 10,
                                      offset: const Offset(0, 3),
                                    ),
                                  ]
                                : null,
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                v.vehicleType.code == 'CAR'
                                    ? Icons.directions_car_rounded
                                    : Icons.two_wheeler_rounded,
                                size: 16,
                                color: selected
                                    ? cs.onPrimaryContainer
                                    : cs.onSurfaceVariant,
                              ),
                              const SizedBox(width: 7),
                              Text(
                                v.name,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: selected
                                      ? FontWeight.w700
                                      : FontWeight.w600,
                                  color: selected
                                      ? cs.onPrimaryContainer
                                      : cs.onSurface,
                                ),
                              ),
                              if (v.isDualFuel) ...[
                                const SizedBox(width: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 5,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: cs.primary.withAlpha(32),
                                    borderRadius: BorderRadius.circular(5),
                                  ),
                                  child: Text(
                                    'DUAL',
                                    style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: cs.primary,
                                    ),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                );
              }),
              if (vehicles.length < AppConstants.maxVehicles)
                TactileBounce(
                  pressedScale: 0.95,
                  child: Material(
                    color: Colors.transparent,
                    borderRadius: BorderRadius.circular(14),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(14),
                      onTap: () {
                        VaultHaptics.tap();
                        showModalBottomSheet<void>(
                          context: context,
                          isScrollControlled: true,
                          useSafeArea: true,
                          builder: (_) => const AddVehicleSheet(),
                        );
                      },
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: cs.primary.withAlpha(18),
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(
                            color: cs.primary.withAlpha(120),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(Icons.add_rounded,
                                size: 17, color: cs.primary),
                            const SizedBox(width: 4),
                            Text(
                              'Add (${vehicles.length}/${AppConstants.maxVehicles})',
                              style: TextStyle(
                                fontSize: 13,
                                color: cs.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}