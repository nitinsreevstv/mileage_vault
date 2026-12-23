import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../providers/vault_providers.dart';
import '../screens/add_vehicle_sheet.dart';

class VehicleSelectorBar extends ConsumerWidget {
  const VehicleSelectorBar({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final vehiclesAsync = ref.watch(vehiclesProvider);
    final activeVehicle = ref.watch(activeVehicleProvider);
    final cs = Theme.of(context).colorScheme;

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
                  child: ChoiceChip(
                    selected: selected,
                    selectedColor: cs.primaryContainer,
                    label: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          v.vehicleType.code == 'CAR'
                              ? Icons.directions_car_rounded
                              : Icons.two_wheeler_rounded,
                          size: 16,
                          color: selected ? cs.onPrimaryContainer : cs.onSurfaceVariant,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          v.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w600,
                            color: selected ? cs.onPrimaryContainer : cs.onSurface,
                          ),
                        ),
                        if (v.isDualFuel) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 1),
                            decoration: BoxDecoration(
                              color: cs.primary.withAlpha(30),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Text(
                              'DUAL',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w700,
                                color: cs.primary,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                    onSelected: (_) {
                      ref.read(selectedVehicleIdProvider.notifier).state = v.id;
                    },
                  ),
                );
              }),
              if (vehicles.length < AppConstants.maxVehicles)
                ActionChip(
                  avatar: Icon(Icons.add_rounded, size: 18, color: cs.primary),
                  label: Text(
                    'Add (${vehicles.length}/${AppConstants.maxVehicles})',
                    style: TextStyle(
                      color: cs.primary,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onPressed: () => showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => const AddVehicleSheet(),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}
