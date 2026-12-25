import 'package:flutter/services.dart';

class HomeWidgetService {
  HomeWidgetService._();
  static final HomeWidgetService instance = HomeWidgetService._();

  static const MethodChannel _channel =
      MethodChannel('com.mileagevault.app/home_widget');

  Future<void> updateWidget({
    required String vehicleName,
    required String odometerText,
    required String averageText,
    required String averageUnit,
    required double progressRatio,
    required String updatedLabel,
  }) async {
    try {
      await _channel.invokeMethod<void>('updateWidget', {
        'vehicleName': vehicleName,
        'odometerText': odometerText,
        'averageText': averageText,
        'averageUnit': averageUnit,
        'progressRatio': progressRatio.clamp(0.0, 1.0),
        'updatedLabel': updatedLabel,
      });
    } catch (_) {
      // Safely ignore on non-Android platforms, tests, or before widget is pinned.
    }
  }
}