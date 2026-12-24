import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/vehicle.dart';
import '../providers/vault_providers.dart';
import 'add_challan_sheet.dart';
import 'add_fastag_sheet.dart';
import 'add_fuel_sheet.dart';
import 'add_insurance_sheet.dart';
import 'add_service_sheet.dart';
import 'dashboard_screen.dart';
import 'fuel_history_screen.dart';
import 'records_hub_screen.dart';
import 'settings_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tabIndex = 0;

  void _showAddRecordPicker(BuildContext context, Vehicle vehicle) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetCtx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'What would you like to add?',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 14),
              _PickerTile(
                icon: Icons.build_rounded,
                color: AppColors.emerald500,
                title: 'Service Record',
                subtitle: 'Parts changed, service center, cost & bill photo',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddServiceSheet(vehicle: vehicle),
                  );
                },
              ),
              _PickerTile(
                icon: Icons.verified_user_rounded,
                color: AppColors.sky500,
                title: 'Insurance Policy',
                subtitle: 'Company, type, amount, expiry date & PDF/photo',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddInsuranceSheet(vehicle: vehicle),
                  );
                },
              ),
              _PickerTile(
                icon: Icons.gavel_rounded,
                color: AppColors.rose500,
                title: 'Paid Challan',
                subtitle: 'Fine amount, violation reason & place',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddChallanSheet(vehicle: vehicle),
                  );
                },
              ),
              _PickerTile(
                icon: Icons.toll_rounded,
                color: AppColors.amber500,
                title: 'FASTag Recharge',
                subtitle: 'Track amount added to your FASTag account',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddFastagSheet(vehicle: vehicle),
                  );
                },
              ),
            ],
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final fuelLogs = ref.watch(activeFuelLogsProvider).valueOrNull ?? [];

    const screens = [
      DashboardScreen(),
      FuelHistoryScreen(),
      RecordsHubScreen(),
      SettingsScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Icon(Icons.local_gas_station_rounded,
                color: Theme.of(context).colorScheme.primary),
            const SizedBox(width: 8),
            const Text(
              AppConstants.appName,
              style: TextStyle(fontWeight: FontWeight.w800),
            ),
          ],
        ),
      ),
      body: screens[_tabIndex],
      floatingActionButton: activeVehicle != null && _tabIndex < 3
          ? FloatingActionButton.extended(
              onPressed: () {
                if (_tabIndex == 2) {
                  _showAddRecordPicker(context, activeVehicle);
                } else {
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddFuelSheet(
                      vehicle: activeVehicle,
                      lastLog: fuelLogs.isNotEmpty ? fuelLogs.first : null,
                    ),
                  );
                }
              },
              icon: Icon(_tabIndex == 2
                  ? Icons.add_rounded
                  : Icons.local_gas_station_rounded),
              label: Text(_tabIndex == 2 ? 'Add Record' : 'Log Fuel'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _tabIndex,
        onDestinationSelected: (i) => setState(() => _tabIndex = i),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.insights_outlined),
            selectedIcon: Icon(Icons.insights_rounded),
            label: 'Analytics',
          ),
          NavigationDestination(
            icon: Icon(Icons.local_gas_station_outlined),
            selectedIcon: Icon(Icons.local_gas_station_rounded),
            label: 'Fuel Logs',
          ),
          NavigationDestination(
            icon: Icon(Icons.folder_special_outlined),
            selectedIcon: Icon(Icons.folder_special_rounded),
            label: 'Records',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Backup',
          ),
        ],
      ),
    );
  }
}

class _PickerTile extends StatelessWidget {
  final IconData icon;
  final Color color;
  final String title;
  final String subtitle;
  final VoidCallback onTap;

  const _PickerTile({
    required this.icon,
    required this.color,
    required this.title,
    required this.subtitle,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(vertical: 4),
      leading: CircleAvatar(
        backgroundColor: color.withAlpha(32),
        child: Icon(icon, color: color),
      ),
      title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700)),
      subtitle: Text(subtitle, style: const TextStyle(fontSize: 12)),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: onTap,
    );
  }
}
