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
          padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'Add to ${vehicle.name}',
                style: Theme.of(context)
                    .textTheme
                    .titleLarge
                    ?.copyWith(fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 4),
              Text(
                'Choose the record type you want to save offline.',
                style: TextStyle(
                  fontSize: 13,
                  color: Theme.of(context).colorScheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 16),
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
              const SizedBox(height: 8),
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
              const SizedBox(height: 8),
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
              const SizedBox(height: 8),
              _PickerTile(
                icon: Icons.toll_rounded,
                color: AppColors.violet500,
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
    final theme = Theme.of(context);
    final cs = theme.colorScheme;
    final isDark = theme.brightness == Brightness.dark;

    const screens = [
      DashboardScreen(),
      FuelHistoryScreen(),
      RecordsHubScreen(),
      SettingsScreen(),
    ];

    return Scaffold(
      appBar: AppBar(
        titleSpacing: 16,
        title: Row(
          children: [
            Container(
              width: 34,
              height: 34,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.emerald500, AppColors.emerald700],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.speed_rounded,
                color: Colors.white,
                size: 20,
              ),
            ),
            const SizedBox(width: 10),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  AppConstants.appName,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 18,
                    height: 1.1,
                  ),
                ),
                Text(
                  activeVehicle != null
                      ? '${activeVehicle.name} • ${activeVehicle.supportedFuels.map((f) => f.label).join(' + ')}'
                      : 'Offline Vehicle Vault',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: isDark ? 'Switch to Light Mode' : 'Switch to Dark Mode',
            icon: Icon(
              isDark ? Icons.light_mode_rounded : Icons.dark_mode_rounded,
              size: 21,
            ),
            onPressed: () {
              ref.read(settingsProvider.notifier).setThemeMode(
                    isDark ? ThemeMode.light : ThemeMode.dark,
                  );
            },
          ),
          const SizedBox(width: 6),
        ],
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
              icon: Icon(
                _tabIndex == 2
                    ? Icons.add_rounded
                    : Icons.local_gas_station_rounded,
              ),
              label: Text(_tabIndex == 2 ? 'Add Record' : 'Log Fuel'),
            )
          : null,
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          border: Border(
            top: BorderSide(color: cs.outline.withAlpha(160)),
          ),
        ),
        child: NavigationBar(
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
    final cs = Theme.of(context).colorScheme;
    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: cs.outline.withAlpha(170)),
          ),
          child: Row(
            children: [
              Container(
                width: 42,
                height: 42,
                decoration: BoxDecoration(
                  color: color.withAlpha(30),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 21),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 15,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right_rounded, color: cs.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}