import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/constants/app_constants.dart';
import '../providers/vault_providers.dart';
import 'add_fuel_sheet.dart';
import 'add_service_sheet.dart';
import 'dashboard_screen.dart';
import 'fuel_history_screen.dart';
import 'service_history_screen.dart';
import 'settings_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tabIndex = 0;

  @override
  Widget build(BuildContext context) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final fuelLogs = ref.watch(activeFuelLogsProvider).valueOrNull ?? [];

    const screens = [
      DashboardScreen(),
      FuelHistoryScreen(),
      ServiceHistoryScreen(),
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
                  showModalBottomSheet(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddServiceSheet(vehicle: activeVehicle),
                  );
                } else {
                  showModalBottomSheet(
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
                  ? Icons.build_rounded
                  : Icons.local_gas_station_rounded),
              label: Text(_tabIndex == 2 ? 'Add Service' : 'Log Fuel'),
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
            icon: Icon(Icons.build_outlined),
            selectedIcon: Icon(Icons.build_rounded),
            label: 'Service',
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
