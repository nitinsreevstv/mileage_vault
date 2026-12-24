import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../../domain/entities/insurance_record.dart';
import '../../domain/entities/vehicle.dart';

/// Opt-in offline notification scheduler for Insurance Expiry alerts.
/// Sends at most ONCE PER WEEK (28, 21, 14, 7, and 1 day prior to expiry at 9:00 AM local).
class NotificationService {
  NotificationService._();
  static final NotificationService instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin =
      FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const String _channelId = 'insurance_expiry_weekly';
  static const String _channelName = 'Insurance Expiry Reminders';
  static const String _channelDesc =
      'Weekly offline alerts when vehicle insurance is about to expire.';

  Future<void> initialize() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    // Do NOT request iOS permission on startup — only when user opts in.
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

  /// Reschedules weekly reminders for all vehicles' latest insurance policies.
  Future<void> syncWeeklyInsuranceAlerts({
    required bool enabled,
    required Map<Vehicle, InsuranceRecord> latestByVehicle,
  }) async {
    await initialize();
    await _plugin.cancelAll();
    if (!enabled) return;

    final now = DateTime.now();
    // Weekly offsets leading up to expiry: 4 wks, 3 wks, 2 wks, 1 wk, + final day
    const reminderOffsetsDays = [28, 21, 14, 7, 1];
    final dateFmt = DateFormat('dd MMM yyyy');

    int vehicleSlot = 0;
    for (final entry in latestByVehicle.entries) {
      final vehicle = entry.key;
      final policy = entry.value;
      final expDate = DateTime(
        policy.expiryDate.year,
        policy.expiryDate.month,
        policy.expiryDate.day,
      );

      for (int i = 0; i < reminderOffsetsDays.length; i++) {
        final daysBefore = reminderOffsetsDays[i];
        final triggerLocal = expDate
            .subtract(Duration(days: daysBefore))
            .add(const Duration(hours: 9)); // 9:00 AM local time

        if (!triggerLocal.isAfter(now)) continue;

        final scheduledTz = tz.TZDateTime.from(triggerLocal.toUtc(), tz.UTC);
        final notifId = (vehicleSlot * 100) + i + 1;

        final daysLabel = daysBefore == 1 ? 'tomorrow' : 'in $daysBefore days';
        await _plugin.zonedSchedule(
          notifId,
          '${vehicle.name}: Insurance Expiring Soon',
          '${policy.companyName} (${policy.insuranceType.label}) expires $daysLabel on ${dateFmt.format(expDate)}.',
          scheduledTz,
          const NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              _channelName,
              channelDescription: _channelDesc,
              importance: Importance.high,
              priority: Priority.high,
            ),
            iOS: DarwinNotificationDetails(),
          ),
          uiLocalNotificationDateInterpretation:
              UILocalNotificationDateInterpretation.absoluteTime,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }
      vehicleSlot++;
    }
  }
}
