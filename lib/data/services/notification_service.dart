import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../../domain/entities/insurance_record.dart';
import '../../domain/entities/puc_record.dart';
import '../../domain/entities/vehicle.dart';

enum ReminderRepeat {
  exactOnly('EXACT', 'Selected days only'),
  weekly('WEEKLY', 'Weekly in last 30 days'),
  dailyLastWeek('DAILY_7', 'Daily in last 7 days');

  final String code;
  final String label;
  const ReminderRepeat(this.code, this.label);

  static ReminderRepeat fromCode(String? code) {
    return ReminderRepeat.values.firstWhere(
      (e) => e.code == code,
      orElse: () => ReminderRepeat.exactOnly,
    );
  }
}

/// Opt-in offline notification scheduler for Insurance and PUC expiry reminders.
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'document_expiry_alerts';
  static const String _channelName = 'Insurance & PUC Expiry Alerts';
  static const String _channelDesc =
      'Offline reminders before your vehicle Insurance or PUC expires.';

  /// Pure helper for building deduplicated, descending day-offsets before expiry.
  static List<int> buildReminderOffsets({
    required bool oneMonthBefore,
    required bool oneWeekBefore,
    required bool oneDayBefore,
    required ReminderRepeat repeat,
  }) {
    final Set<int> offsets = {};
    if (oneMonthBefore) offsets.add(30);
    if (oneWeekBefore) offsets.add(7);
    if (oneDayBefore) offsets.add(1);

    if (repeat == ReminderRepeat.weekly) {
      offsets.addAll([28, 21, 14, 7, 1]);
    } else if (repeat == ReminderRepeat.dailyLastWeek) {
      offsets.addAll([7, 6, 5, 4, 3, 2, 1]);
    }

    final sorted = offsets.toList()..sort((a, b) => b.compareTo(a));
    return sorted;
  }

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    // Never prompt on startup — request permission only when user enables an alert.
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: false,
      requestBadgePermission: false,
      requestSoundPermission: false,
    );

    await _plugin.initialize(
      const InitializationSettings(android: androidInit, iOS: iosInit),
    );
    _initialized = true;
  }

  Future<bool> requestPermission() async {
    await initialize();
    final androidImpl = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (androidImpl != null) {
      final granted = await androidImpl.requestNotificationsPermission();
      return granted ?? true;
    }
    final iosImpl = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (iosImpl != null) {
      final granted = await iosImpl.requestPermissions(
        alert: true,
        badge: true,
        sound: true,
      );
      return granted ?? false;
    }
    return true;
  }

  Future<void> cancelAll() async {
    await initialize();
    await _plugin.cancelAll();
  }

  /// Sends an immediate sample alert so the user can verify notification delivery.
  Future<void> showTestNotification() async {
    await initialize();
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );
    await _plugin.show(
      9999,
      'MileageVault Alerts Ready',
      'Offline Insurance & PUC expiry reminders are active on this phone.',
      details,
    );
  }

  /// Reschedules all offline expiry reminders for both Insurance and PUC.
  Future<void> syncExpiryAlerts({
    required bool insuranceEnabled,
    required bool pucEnabled,
    required bool oneMonthBefore,
    required bool oneWeekBefore,
    required bool oneDayBefore,
    required ReminderRepeat repeat,
    required Map<Vehicle, InsuranceRecord> latestInsuranceByVehicle,
    required Map<Vehicle, PucRecord> latestPucByVehicle,
  }) async {
    await initialize();
    await _plugin.cancelAll();

    if (!insuranceEnabled && !pucEnabled) return;

    final offsets = buildReminderOffsets(
      oneMonthBefore: oneMonthBefore,
      oneWeekBefore: oneWeekBefore,
      oneDayBefore: oneDayBefore,
      repeat: repeat,
    );
    if (offsets.isEmpty) return;

    final now = DateTime.now();
    final dateFmt = DateFormat('dd MMM yyyy');
    const details = NotificationDetails(
      android: AndroidNotificationDetails(
        _channelId,
        _channelName,
        channelDescription: _channelDesc,
        importance: Importance.high,
        priority: Priority.high,
      ),
      iOS: DarwinNotificationDetails(),
    );

    if (insuranceEnabled) {
      int vehicleSlot = 0;
      for (final entry in latestInsuranceByVehicle.entries) {
        final vehicle = entry.key;
        final policy = entry.value;
        final expDate = DateTime(
          policy.expiryDate.year,
          policy.expiryDate.month,
          policy.expiryDate.day,
        );

        for (int i = 0; i < offsets.length; i++) {
          final daysBefore = offsets[i];
          final triggerLocal = expDate
              .subtract(Duration(days: daysBefore))
              .add(const Duration(hours: 9)); // 9:00 AM local time

          if (!triggerLocal.isAfter(now)) continue;

          final scheduledTz = tz.TZDateTime.from(triggerLocal.toUtc(), tz.UTC);
          final notifId = 1000 + (vehicleSlot * 50) + i;
          final daysLabel =
              daysBefore == 1 ? 'tomorrow' : 'in $daysBefore days';

          await _plugin.zonedSchedule(
            notifId,
            '${vehicle.name}: Insurance Expiring Soon',
            '${policy.companyName} (${policy.insuranceType.label}) expires $daysLabel on ${dateFmt.format(expDate)}.',
            scheduledTz,
            details,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
        vehicleSlot++;
      }
    }

    if (pucEnabled) {
      int vehicleSlot = 0;
      for (final entry in latestPucByVehicle.entries) {
        final vehicle = entry.key;
        final puc = entry.value;
        final expDate = DateTime(
          puc.expiryDate.year,
          puc.expiryDate.month,
          puc.expiryDate.day,
        );

        for (int i = 0; i < offsets.length; i++) {
          final daysBefore = offsets[i];
          final triggerLocal = expDate
              .subtract(Duration(days: daysBefore))
              .add(const Duration(hours: 9, minutes: 5)); // 9:05 AM local time

          if (!triggerLocal.isAfter(now)) continue;

          final scheduledTz = tz.TZDateTime.from(triggerLocal.toUtc(), tz.UTC);
          final notifId = 2000 + (vehicleSlot * 50) + i;
          final daysLabel =
              daysBefore == 1 ? 'tomorrow' : 'in $daysBefore days';

          await _plugin.zonedSchedule(
            notifId,
            '${vehicle.name}: PUC Expiring Soon',
            'Your PUC certificate expires $daysLabel on ${dateFmt.format(expDate)}. Renew it to avoid fines.',
            scheduledTz,
            details,
            uiLocalNotificationDateInterpretation:
                UILocalNotificationDateInterpretation.absoluteTime,
            androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          );
        }
        vehicleSlot++;
      }
    }
  }
}