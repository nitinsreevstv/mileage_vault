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
import '../../domain/entities/glovebox_document.dart';
import '../../domain/entities/insurance_record.dart';
import '../../domain/entities/puc_record.dart';
import '../../domain/entities/service_record.dart';
import '../../domain/entities/vehicle.dart';
import '../../domain/services/analytics_aggregator.dart';

enum HomeAnalyticsWidget {
  usagePace(
    'usage_pace',
    'Usage Pace',
    'Daily drive, refill cycle & estimated monthly fuel',
  ),
  kpiGrid(
    'kpi_grid',
    'KPI Summary Cards',
    'Last fill mileage, overall avg, fuel & total cost/km',
  ),
  spendDonut(
    'spend_donut',
    'Ownership Spend Breakdown',
    'Interactive donut chart & category progress bars',
  ),
  mileageTrend(
    'mileage_trend',
    'Mileage Trend',
    'Fill-by-fill fuel efficiency line chart',
  ),
  monthlySpend(
    'monthly_spend',
    'Monthly Spend',
    'Stacked bar chart across all vehicle expenses',
  ),
  monthlyDistance(
    'monthly_distance',
    'Distance Driven / Month',
    'Monthly distance covered bar chart',
  ),
  fuelPrice(
    'fuel_price',
    'Fuel Price History',
    'Petrol, Diesel & CNG rate trends over time',
  ),
  maintenanceTracker(
    'maintenance_tracker',
    'Since Last Changed',
    'Distance & days elapsed since each part replacement',
  ),
  garageComparison(
    'garage_comparison',
    'Garage Comparison',
    'Side-by-side comparison when 2+ vehicles have data',
  ),
  yearlySummary(
    'yearly_summary',
    'Yearly Summary',
    'Year-by-year distance, fills, services & total spend',
  ),
  providerSpend(
    'provider_spend',
    'Spend by Fuel Provider',
    'Total & average spend across each petroleum company',
  ),
  providerVolume(
    'provider_volume',
    'Fuel Volume by Provider',
    'Litres & CNG kg filled from each fuel company',
  ),
  providerShare(
    'provider_share',
    'Pump Share Breakdown',
    'Interactive donut share by fills or spend',
  ),
  providerFrequency(
    'provider_frequency',
    'Provider Visit Frequency',
    'Fill counts, last visit & mileage per company',
  );

  final String code;
  final String title;
  final String subtitle;
  const HomeAnalyticsWidget(this.code, this.title, this.subtitle);

  static HomeAnalyticsWidget? fromCode(String code) {
    for (final item in HomeAnalyticsWidget.values) {
      if (item.code == code) return item;
    }
    return null;
  }
}

class AppSettings {
  final ThemeMode themeMode;
  final String currencySymbol;
  final String distanceUnit;
  final bool insuranceAlertsEnabled;
  final bool pucAlertsEnabled;
  final bool notifyOneMonthBefore;
  final bool notifyOneWeekBefore;
  final bool notifyOneDayBefore;
  final ReminderRepeat reminderRepeat;
  final Set<HomeAnalyticsWidget> homeAnalyticsWidgets;

  const AppSettings({
    this.themeMode = ThemeMode.system,
    this.currencySymbol = '₹',
    this.distanceUnit = 'km',
    this.insuranceAlertsEnabled = false,
    this.pucAlertsEnabled = false,
    this.notifyOneMonthBefore = true,
    this.notifyOneWeekBefore = true,
    this.notifyOneDayBefore = true,
    this.reminderRepeat = ReminderRepeat.exactOnly,
    this.homeAnalyticsWidgets = const {HomeAnalyticsWidget.usagePace},
  });

  AppSettings copyWith({
    ThemeMode? themeMode,
    String? currencySymbol,
    String? distanceUnit,
    bool? insuranceAlertsEnabled,
    bool? pucAlertsEnabled,
    bool? notifyOneMonthBefore,
    bool? notifyOneWeekBefore,
    bool? notifyOneDayBefore,
    ReminderRepeat? reminderRepeat,
    Set<HomeAnalyticsWidget>? homeAnalyticsWidgets,
  }) =>
      AppSettings(
        themeMode: themeMode ?? this.themeMode,
        currencySymbol: currencySymbol ?? this.currencySymbol,
        distanceUnit: distanceUnit ?? this.distanceUnit,
        insuranceAlertsEnabled:
            insuranceAlertsEnabled ?? this.insuranceAlertsEnabled,
        pucAlertsEnabled: pucAlertsEnabled ?? this.pucAlertsEnabled,
        notifyOneMonthBefore:
            notifyOneMonthBefore ?? this.notifyOneMonthBefore,
        notifyOneWeekBefore: notifyOneWeekBefore ?? this.notifyOneWeekBefore,
        notifyOneDayBefore: notifyOneDayBefore ?? this.notifyOneDayBefore,
        reminderRepeat: reminderRepeat ?? this.reminderRepeat,
        homeAnalyticsWidgets:
            homeAnalyticsWidgets ?? this.homeAnalyticsWidgets,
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
    final insAlerts = prefs.getBool('insurance_alerts_enabled') ?? false;
    final pucAlerts = prefs.getBool('puc_alerts_enabled') ?? false;
    final oneMonth = prefs.getBool('notify_one_month_before') ?? true;
    final oneWeek = prefs.getBool('notify_one_week_before') ?? true;
    final oneDay = prefs.getBool('notify_one_day_before') ?? true;
    final repeatCode = prefs.getString('reminder_repeat_mode');
    final savedWidgetCodes = prefs.getStringList('home_analytics_widgets');

    final homeWidgets = savedWidgetCodes == null
        ? const {HomeAnalyticsWidget.usagePace}
        : savedWidgetCodes
            .map(HomeAnalyticsWidget.fromCode)
            .whereType<HomeAnalyticsWidget>()
            .toSet();

    state = AppSettings(
      themeMode: ThemeMode.values[themeIndex.clamp(0, 2)],
      currencySymbol: currency,
      distanceUnit: dist,
      insuranceAlertsEnabled: insAlerts,
      pucAlertsEnabled: pucAlerts,
      notifyOneMonthBefore: oneMonth,
      notifyOneWeekBefore: oneWeek,
      notifyOneDayBefore: oneDay,
      reminderRepeat: ReminderRepeat.fromCode(repeatCode),
      homeAnalyticsWidgets: homeWidgets,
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

  Future<void> setPucAlertsEnabled(bool enabled) async {
    state = state.copyWith(pucAlertsEnabled: enabled);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('puc_alerts_enabled', enabled);
  }

  Future<void> setNotifyOneMonthBefore(bool value) async {
    state = state.copyWith(notifyOneMonthBefore: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notify_one_month_before', value);
  }

  Future<void> setNotifyOneWeekBefore(bool value) async {
    state = state.copyWith(notifyOneWeekBefore: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notify_one_week_before', value);
  }

  Future<void> setNotifyOneDayBefore(bool value) async {
    state = state.copyWith(notifyOneDayBefore: value);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('notify_one_day_before', value);
  }

  Future<void> setReminderRepeat(ReminderRepeat repeat) async {
    state = state.copyWith(reminderRepeat: repeat);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('reminder_repeat_mode', repeat.code);
  }

  Future<void> toggleHomeAnalyticsWidget(
    HomeAnalyticsWidget widget,
    bool enabled,
  ) async {
    final updated = Set<HomeAnalyticsWidget>.from(state.homeAnalyticsWidgets);
    if (enabled) {
      updated.add(widget);
    } else {
      updated.remove(widget);
    }
    await setHomeAnalyticsWidgets(updated);
  }

  Future<void> setHomeAnalyticsWidgets(
    Set<HomeAnalyticsWidget> widgets,
  ) async {
    state = state.copyWith(homeAnalyticsWidgets: widgets);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setStringList(
      'home_analytics_widgets',
      widgets.map((w) => w.code).toList(),
    );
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

final activePucRecordsProvider = FutureProvider<List<PucRecord>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final vehicle = ref.watch(activeVehicleProvider);
  if (vehicle == null) return [];
  return ref.watch(vaultRepositoryProvider).getPucRecords(vehicle.id);
});

final activeVehicleRcProvider =
    FutureProvider<GloveboxDocument?>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final vehicle = ref.watch(activeVehicleProvider);
  if (vehicle == null) return null;
  return ref.watch(vaultRepositoryProvider).getVehicleRc(vehicle.id);
});

final drivingLicenseProvider = FutureProvider<GloveboxDocument?>((ref) async {
  ref.watch(dataRefreshTickProvider);
  return ref.watch(vaultRepositoryProvider).getDrivingLicense();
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
  final pucRecords = ref.watch(activePucRecordsProvider).valueOrNull ?? [];
  final timeframe = ref.watch(analyticsTimeframeProvider);

  return AnalyticsAggregator.compute(
    allFuelLogs: fuelLogs,
    allServiceRecords: serviceRecords,
    allInsuranceRecords: insuranceRecords,
    allChallanRecords: challanRecords,
    allFastagRecharges: fastagRecharges,
    allPucRecords: pucRecords,
    timeframe: timeframe,
  );
});

/// Side-by-side Garage Comparison across all vehicles that have logged data.
final garageComparisonProvider =
    FutureProvider<List<VehicleComparisonItem>>((ref) async {
  ref.watch(dataRefreshTickProvider);
  final vehicles = await ref.watch(vehiclesProvider.future);
  if (vehicles.length < 2) return const [];

  final repo = ref.watch(vaultRepositoryProvider);
  final timeframe = ref.watch(analyticsTimeframeProvider);
  final List<VehicleComparisonItem> items = [];

  for (final v in vehicles) {
    final fuelLogs = await repo.getFuelLogs(v.id);
    final serviceRecords = await repo.getServiceRecords(v.id);
    final insuranceRecords = await repo.getInsuranceRecords(v.id);
    final challanRecords = await repo.getChallanRecords(v.id);
    final fastagRecharges = await repo.getFastagRecharges(v.id);
    final pucRecords = await repo.getPucRecords(v.id);

    final snap = AnalyticsAggregator.compute(
      allFuelLogs: fuelLogs,
      allServiceRecords: serviceRecords,
      allInsuranceRecords: insuranceRecords,
      allChallanRecords: challanRecords,
      allFastagRecharges: fastagRecharges,
      allPucRecords: pucRecords,
      timeframe: timeframe,
    );

    if (snap.totalSpend > 0 || snap.totalDistanceKm > 0) {
      items.add(
        VehicleComparisonItem(
          vehicle: v,
          totalSpend: snap.totalSpend,
          totalDistanceKm: snap.totalDistanceKm,
          overallMileage: snap.overallAverageMileage,
          fuelCostPerKm: snap.fuelCostPerKm,
          totalCostPerKm: snap.totalCostPerKm,
        ),
      );
    }
  }

  return items;
});

/// Re-syncs all opt-in offline expiry alerts (Insurance & PUC) safely.
Future<void> resyncAllExpiryNotifications(WidgetRef ref) async {
  try {
    final settings = ref.read(settingsProvider);
    final repo = ref.read(vaultRepositoryProvider);
    final latestInsurance = await repo.getLatestInsurancePerVehicle();
    final latestPuc = await repo.getLatestPucPerVehicle();

    await ref.read(notificationServiceProvider).syncExpiryAlerts(
          insuranceEnabled: settings.insuranceAlertsEnabled,
          pucEnabled: settings.pucAlertsEnabled,
          oneMonthBefore: settings.notifyOneMonthBefore,
          oneWeekBefore: settings.notifyOneWeekBefore,
          oneDayBefore: settings.notifyOneDayBefore,
          repeat: settings.reminderRepeat,
          latestInsuranceByVehicle: latestInsurance,
          latestPucByVehicle: latestPuc,
        );
  } catch (_) {
    // Never block save/delete UI if local notification scheduling fails.
  }
}

/// Backward-compatible alias for existing callers.
Future<void> resyncInsuranceNotifications(WidgetRef ref) =>
    resyncAllExpiryNotifications(ref);