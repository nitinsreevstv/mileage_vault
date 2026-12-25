package com.mileagevault.app

import android.content.Context
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    companion object {
        private const val CHANNEL = "com.mileagevault.app/home_widget"
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
            .setMethodCallHandler { call, result ->
                if (call.method == "updateWidget") {
                    val prefs = applicationContext.getSharedPreferences(
                        MileageVaultWidgetProvider.PREFS_NAME,
                        Context.MODE_PRIVATE
                    )
                    prefs.edit()
                        .putString(
                            MileageVaultWidgetProvider.KEY_VEHICLE_NAME,
                            call.argument<String>("vehicleName") ?: "MileageVault"
                        )
                        .putString(
                            MileageVaultWidgetProvider.KEY_ODOMETER,
                            call.argument<String>("odometerText") ?: "-- km"
                        )
                        .putString(
                            MileageVaultWidgetProvider.KEY_AVERAGE,
                            call.argument<String>("averageText") ?: "--"
                        )
                        .putString(
                            MileageVaultWidgetProvider.KEY_UNIT,
                            call.argument<String>("averageUnit") ?: "km/L"
                        )
                        .putFloat(
                            MileageVaultWidgetProvider.KEY_PROGRESS,
                            call.argument<Double>("progressRatio")?.toFloat() ?: 0f
                        )
                        .putString(
                            MileageVaultWidgetProvider.KEY_UPDATED,
                            call.argument<String>("updatedLabel") ?: "Tap to open"
                        )
                        .apply()

                    MileageVaultWidgetProvider.updateAllWidgets(applicationContext)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }
}