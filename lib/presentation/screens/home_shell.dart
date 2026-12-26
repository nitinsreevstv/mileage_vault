import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../data/services/home_widget_service.dart';
import '../../domain/services/analytics_aggregator.dart';
import '../../core/constants/app_constants.dart';
import '../../core/theme/app_theme.dart';
import '../../domain/entities/vehicle.dart';
import '../providers/vault_providers.dart';
import '../widgets/vault_motion.dart';
import 'add_challan_sheet.dart';
import 'add_fastag_sheet.dart';
import 'add_fuel_sheet.dart';
import 'add_insurance_sheet.dart';
import 'add_puc_sheet.dart';
import 'add_service_sheet.dart';
import 'analytics_customize_screen.dart';
import 'dashboard_screen.dart';
import 'fuel_history_screen.dart';
import 'glovebox_screen.dart';
import 'notifications_screen.dart';
import 'records_hub_screen.dart';
import 'settings_screen.dart';

class HomeShell extends ConsumerStatefulWidget {
  const HomeShell({super.key});

  @override
  ConsumerState<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends ConsumerState<HomeShell> {
  int _tabIndex = 0;

  String? _lastWidgetSignature;
  bool _notificationsSyncedOnLaunch = false;

  void _syncHomeWidget(
    Vehicle? vehicle,
    VehicleAnalyticsSnapshot analytics,
    AppSettings settings,
  ) {
    final numFmt = NumberFormat('#,##0');
    final String vehicleName;
    final String odometerText;
    final String averageText;
    final String averageUnit;
    final double progressRatio;
    final String updatedLabel;

    if (vehicle == null) {
      vehicleName = AppConstants.appName;
      odometerText = '-- ${settings.distanceUnit}';
      averageText = '--';
      averageUnit = '${settings.distanceUnit}/L';
      progressRatio = 0.0;
      updatedLabel = 'Tap to add vehicle';
    } else {
      final odo = analytics.latestOdometerKm ?? vehicle.initialOdometer;
      final avg = analytics.overallAverageMileage;
      final fuelUnit = vehicle.primaryFuel.defaultUnit;
      vehicleName = vehicle.name;
      odometerText = '${numFmt.format(odo.round())} ${settings.distanceUnit}';
      averageText = avg != null ? avg.toStringAsFixed(1) : '--';
      averageUnit = '${settings.distanceUnit}/$fuelUnit';

      if (avg != null && avg > 0) {
        final double maxScale;
        if (vehicle.vehicleType.code != 'CAR') {
          maxScale = 70.0;
        } else if (vehicle.primaryFuel == FuelType.cng) {
          maxScale = 35.0;
        } else {
          maxScale = 28.0;
        }
        progressRatio = (avg / maxScale).clamp(0.12, 1.0);
      } else {
        progressRatio = 0.0;
      }
      updatedLabel =
          'Synced ${DateFormat('dd MMM, h:mm a').format(DateTime.now())}';
    }

    final signature =
        '$vehicleName|$odometerText|$averageText|$averageUnit|${progressRatio.toStringAsFixed(2)}';
    if (signature == _lastWidgetSignature) return;
    _lastWidgetSignature = signature;

    HomeWidgetService.instance.updateWidget(
      vehicleName: vehicleName,
      odometerText: odometerText,
      averageText: averageText,
      averageUnit: averageUnit,
      progressRatio: progressRatio,
      updatedLabel: updatedLabel,
    );
  }

  void _showAddRecordPicker(BuildContext context, Vehicle vehicle) {
    showModalBottomSheet<void>(
      context: context,
      useSafeArea: true,
      builder: (sheetCtx) {
        return SingleChildScrollView(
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
                icon: Icons.eco_rounded,
                color: AppColors.amber500,
                title: 'PUC Certificate',
                subtitle: 'Expiry date, optional fee & certificate photo/PDF',
                onTap: () {
                  Navigator.pop(sheetCtx);
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddPucSheet(vehicle: vehicle),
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

  Widget _buildDrawer(
    BuildContext context,
    Vehicle? activeVehicle,
    AppSettings settings,
  ) {
    final cs = Theme.of(context).colorScheme;

    final String alertSummary;
    if (settings.insuranceAlertsEnabled && settings.pucAlertsEnabled) {
      alertSummary = 'Insurance & PUC alerts active';
    } else if (settings.insuranceAlertsEnabled) {
      alertSummary = 'Insurance alerts active';
    } else if (settings.pucAlertsEnabled) {
      alertSummary = 'PUC alerts active';
    } else {
      alertSummary = 'Expiry alerts paused';
    }

    return Drawer(
      child: SafeArea(
        child: Column(
          children: [
            Container(
              width: double.infinity,
              margin: const EdgeInsets.fromLTRB(12, 8, 12, 12),
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [AppColors.slate900, AppColors.emerald900],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(18),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 36,
                        height: 36,
                        decoration: BoxDecoration(
                          color: Colors.white.withAlpha(24),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(
                          Icons.speed_rounded,
                          color: AppColors.emerald400,
                          size: 20,
                        ),
                      ),
                      const SizedBox(width: 10),
                      const Text(
                        AppConstants.appName,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(
                    activeVehicle != null
                        ? 'Active: ${activeVehicle.name}'
                        : 'Offline Vehicle Companion',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      color: AppColors.emerald100,
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            ),
            ListTile(
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.violet500.withAlpha(28),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.insights_rounded,
                  color: AppColors.violet500,
                  size: 20,
                ),
              ),
              title: const Text(
                'Analytics',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                '${settings.homeAnalyticsWidgets.length} of ${HomeAnalyticsWidget.values.length} cards on Home',
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const AnalyticsCustomizeScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.emerald500.withAlpha(28),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.folder_copy_rounded,
                  color: AppColors.emerald600,
                  size: 20,
                ),
              ),
              title: const Text(
                'Glovebox',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: const Text(
                'RC, Driving License, Insurance & PUC',
                style: TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const GloveboxScreen(),
                  ),
                );
              },
            ),
            ListTile(
              leading: Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.amber500.withAlpha(28),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: const Icon(
                  Icons.notifications_active_rounded,
                  color: AppColors.amber500,
                  size: 20,
                ),
              ),
              title: const Text(
                'Notifications',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              subtitle: Text(
                alertSummary,
                style: const TextStyle(fontSize: 12),
              ),
              trailing: const Icon(Icons.chevron_right_rounded),
              onTap: () {
                Navigator.pop(context);
                Navigator.push(
                  context,
                  MaterialPageRoute<void>(
                    builder: (_) => const NotificationsScreen(),
                  ),
                );
              },
            ),
            if (activeVehicle != null) ...[
              const Divider(height: 20, indent: 16, endIndent: 16),
              ListTile(
                leading: Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: AppColors.sky500.withAlpha(28),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Icon(
                    Icons.eco_rounded,
                    color: AppColors.sky500,
                    size: 20,
                  ),
                ),
                title: const Text(
                  'Quick Add PUC',
                  style: TextStyle(fontWeight: FontWeight.w700),
                ),
                subtitle: Text(
                  'Log expiry date & photo for ${activeVehicle.name}',
                  style: const TextStyle(fontSize: 12),
                ),
                onTap: () {
                  Navigator.pop(context);
                  showModalBottomSheet<void>(
                    context: context,
                    isScrollControlled: true,
                    useSafeArea: true,
                    builder: (_) => AddPucSheet(vehicle: activeVehicle),
                  );
                },
              ),
            ],
            const Spacer(),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
              child: Row(
                children: [
                  Icon(Icons.shield_rounded, size: 16, color: cs.primary),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'v${AppConstants.appVersion} • 100% Offline',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurfaceVariant,
                      ),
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

  @override
  Widget build(BuildContext context) {
    final activeVehicle = ref.watch(activeVehicleProvider);
    final fuelLogs = ref.watch(activeFuelLogsProvider).valueOrNull ?? [];
    final settings = ref.watch(settingsProvider);
    final analytics = ref.watch(activeAnalyticsProvider);
    _syncHomeWidget(activeVehicle, analytics, settings);
    if (!_notificationsSyncedOnLaunch &&
        (settings.insuranceAlertsEnabled || settings.pucAlertsEnabled)) {
      _notificationsSyncedOnLaunch = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          resyncAllExpiryNotifications(ref);
        }
      });
    }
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
      drawer: _buildDrawer(context, activeVehicle, settings),
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            Container(
              width: 32,
              height: 32,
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
                size: 19,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text(
                    AppConstants.appName,
                    style: TextStyle(
                      fontWeight: FontWeight.w800,
                      fontSize: 17,
                      height: 1.1,
                    ),
                  ),
                  Text(
                    activeVehicle != null
                        ? '${activeVehicle.name} • ${activeVehicle.supportedFuels.map((f) => f.label).join(' + ')}'
                        : 'Offline Vehicle Vault',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                      color: cs.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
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
      body: AnimatedSwitcher(
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 220),
        switchInCurve: Curves.easeOutCubic,
        switchOutCurve: Curves.easeIn,
        transitionBuilder: (child, animation) {
          final slide = Tween<Offset>(
            begin: const Offset(0, 0.025),
            end: Offset.zero,
          ).animate(animation);
          return FadeTransition(
            opacity: animation,
            child: SlideTransition(position: slide, child: child),
          );
        },
        child: KeyedSubtree(
          key: ValueKey(_tabIndex),
          child: screens[_tabIndex],
        ),
      ),
      floatingActionButton: activeVehicle != null && _tabIndex < 3
          ? FloatingActionButton.extended(
              onPressed: () {
                floatingActionButton: activeVehicle != null && _tabIndex < 3
       ? TactileBounce(
           pressedScale: 0.94,
           child: FloatingActionButton.extended(
             onPressed: () {
               VaultHaptics.tap();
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
           ),
         )
       : null,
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
          onDestinationSelected: (i) {
              if (i != _tabIndex) VaultHaptics.select();
              setState(() => _tabIndex = i);
            },          
            destinations: const [
            NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(Icons.home_rounded),
              label: 'Home',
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