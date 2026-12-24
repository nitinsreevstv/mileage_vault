import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../data/local/app_database.dart';
import '../../data/repositories/vault_repository.dart';
import '../../data/services/backup_service.dart';
import '../../data/services/notification_service.dart';
import '../../data/services/receipt_storage_service.dart';
import '../../domain/entities/challan_record.dart';
import '../../domain/entities/fastag_recharge.dart';
import '../../domain/entities/fuel_log.dart';
import '../../domain/entities/insurance_record.dart';
import '../../domain/entities/service_record.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/analytics_aggregator.dart';

class AppSettings {
  final ThemeMode themeMode;
  final String currencySymbol;
  final String distanceUnit;
  final bool insuranceAlertsEnabled;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.currencySymbol = '₹',
    this.distanceUnit = 'km',
    this.insuranceAlertsEnabled = false,
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? currencySymbol,
    String? distanceUnit,
    bool? insuranceAlertsEnabled,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        currencySymbol: currencySymbol ?? this.currencySymbol,
        distanceUnit: distanceUnit ?? this.distanceUnit,
        insuranceAlertsEnabled:
            insuranceAlertsEnabled ?? this.insuranceAlertsEnabled,
      );
}

class AppSettingsNotifier extends StateNotifier<AppSettings> {
  AppSettingsNotifier() : super(const AppSettings()) {
    _load();
  }

  Future<void> _load() async {
    final prefs = await SharedPreferences.getInstance();
    final themeIndex = prefs.getInt('theme_mode') ?? ThemeMode.system.index;
    final currency = prefs.getString('currency_symbol') ?? '₹';
    final dist = prefs.getString('distance_unit') ?? 'km';
    final alerts = prefs.getBool('insurance_alerts_enabled') ?? false;
    state = AppSettings(
      themeMode: ThemeMode.values[themeIndex.clamp(0, 2)],
      currencySymbol: currency,
      distanceUnit: dist,
      insuranceAlertsEnabled: alerts,
    );
  }

  Future<void> setThemeMode(ThemeMode mode) async {
    state = state.copyWith(themeMode: mode);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt('theme_mode', mode.index);
  }

  Future<void> setCurrency(String symbol) async {
    state = state.copyWith(currencySymbol: symbol);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('currency_symbol', symbol);
  }

  Future<void> setDistanceUnit(String unit) async {
    state = state.copyWith(distanceUnit: unit);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('distance_unit', unit);
  }

  Future<void> setInsuranceAlertsEnabled(bool enabled) async {
    state = state.copyWith(insuranceAlertsEnabled: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('insurance_alerts_enabled', enabled);
  }
}

final settingsProvider =
    StateNotifierProvider<AppSettingsNotifier, AppSettings>(
  (ref) => AppSettingsNotifier(),
);

final vaultRepositoryProvider = Provider<VaultRepository>(
  (ref) => VaultRepository(AppDatabase.instance),
);

final receiptStorageProvider = Provider<ReceiptStorageService>(
  (ref) => ReceiptStorageService(),
);

final notificationServiceProvider = Provider<NotificationService>(
  (ref) => NotificationService.instance,
);

final backupServiceProvider = Provider<BackupService>(
  (ref) => BackupService(
    ref.watch(vaultRepositoryProvider),
    ref.watch(receiptStorageProvider),
  ),
);

final dataRefreshTickProvider = StateProvider<int>((ref) => 0);

/// Active sub-tab inside the Records hub: 0=Service, 1=Insurance, 2=Challans, 3=FASTag
final recordsSubTabProvider = StateProvider<int>((ref) => 0);

final vehiclesProvider = FutureProvider<List<Vehicle>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  return ref.watch(vaultRepositoryProvider).getVehicles();
});

final selectedVehicleIdProvider = StateProvider<String?>((ref) => null);

final activeVehicleProvider = Provider<Vehicle?>((ref) {
  final vehicles = ref.watch(vehiclesProvider).valueOrNull ?? [];
  if (vehicles.isEmpty) return null;
  final selectedId = ref.watch(selectedVehicleIdProvider);
  return vehicles.firstWhere(
    (v) => v.id == selectedId,
    orElse: () => vehicles.first,
  );
});

final activeFuelLogsProvider = FutureProvider<List<FuelLog>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final vehicle = ref.watch(activeVehicleProvider);
  if (vehicle == null) return [];
  return ref.watch(vaultRepositoryProvider).getFuelLogs(vehicle.id);
});

final activeServiceRecordsProvider =
    FutureProvider<List<ServiceRecord>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final vehicle = ref.watch(activeVehicleProvider);
  if (vehicle == null) return [];
  return ref.watch(vaultRepositoryProvider).getServiceRecords(vehicle.id);
});

final activeInsuranceRecordsProvider =
    FutureProvider<List<InsuranceRecord>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final vehicle = ref.watch(activeVehicleProvider);
  if (vehicle == null) return [];
  return ref.watch(vaultRepositoryProvider).getInsuranceRecords(vehicle.id);
});

final activeChallanRecordsProvider =
    FutureProvider<List<ChallanRecord>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final vehicle = ref.watch(activeVehicleProvider);
  if (vehicle == null) return [];
  return ref.watch(vaultRepositoryProvider).getChallanRecords(vehicle.id);
});

final activeFastagRechargesProvider =
    FutureProvider<List<FastagRecharge>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final vehicle = ref.watch(activeVehicleProvider);
  if (vehicle == null) return [];
  return ref.watch(vaultRepositoryProvider).getFastagRecharges(vehicle.id);
});

final analyticsTimeframeProvider = StateProvider<AnalyticsTimeframe>(
  (ref) => AnalyticsTimeframe.sixMonths,
);

final activeAnalyticsProvider = Provider<VehicleAnalyticsSnapshot>((ref) {
  final fuelLogs = ref.watch(activeFuelLogsProvider).valueOrNull ?? [];
  final serviceRecords =
      ref.watch(activeServiceRecordsProvider).valueOrNull ?? [];
  final insuranceRecords =
      ref.watch(activeInsuranceRecordsProvider).valueOrNull ?? [];
  final challanRecords =
      ref.watch(activeChallanRecordsProvider).valueOrNull ?? [];
  final fastagRecharges =
      ref.watch(activeFastagRechargesProvider).valueOrNull ?? [];
  final timeframe = ref.watch(analyticsTimeframeProvider);

  return AnalyticsAggregator.compute(
    allFuelLogs: fuelLogs,
    allServiceRecords: serviceRecords,
    allInsuranceRecords: insuranceRecords,
    allChallanRecords: challanRecords,
    allFastagRecharges: fastagRecharges,
    timeframe: timeframe,
  );
});

/// Helper to re-sync opt-in weekly insurance expiry alerts whenever policies change.
Future<void> resyncInsuranceNotifications(WidgetRef ref) async {
  try {
    final enabled = ref.read(settingsProvider).insuranceAlertsEnabled;
    final latest =
        await ref.read(vaultRepositoryProvider).getLatestInsurancePerVehicle();
    await ref.read(notificationServiceProvider).syncWeeklyInsuranceAlerts(
          enabled: enabled,
          latestByVehicle: latest,
        );
  } catch (_) {
    // Never block save/delete UI if local notification scheduling fails.
  }
}
