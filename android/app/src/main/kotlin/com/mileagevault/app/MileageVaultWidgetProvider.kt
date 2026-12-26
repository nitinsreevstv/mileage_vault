package com.mileagevault.app

import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.graphics.Bitmap
import android.graphics.Canvas
import android.graphics.Color
import android.graphics.LinearGradient
import android.graphics.Paint
import android.graphics.RectF
import android.graphics.Shader
import android.graphics.Typeface
import android.os.Build
import android.os.Bundle
import android.util.SizeF
import android.widget.RemoteViews
import kotlin.math.cos
import kotlin.math.sin

class MileageVaultWidgetProvider : AppWidgetProvider() {

    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray
    ) {
        for (appWidgetId in appWidgetIds) {
            updateWidget(context, appWidgetManager, appWidgetId)
        }
    }

    override fun onAppWidgetOptionsChanged(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetId: Int,
        newOptions: Bundle
    ) {
        super.onAppWidgetOptionsChanged(context, appWidgetManager, appWidgetId, newOptions)
        updateWidget(context, appWidgetManager, appWidgetId)
    }

    companion object {
        const val PREFS_NAME = "mileage_vault_widget_prefs"
        const val KEY_VEHICLE_NAME = "vehicle_name"
        const val KEY_ODOMETER = "odometer_text"
        const val KEY_AVERAGE = "average_text"
        const val KEY_UNIT = "average_unit"
        const val KEY_PROGRESS = "progress_ratio"
        const val KEY_UPDATED = "updated_label"

        fun updateAllWidgets(context: Context) {
            val manager = AppWidgetManager.getInstance(context)
            val component = ComponentName(context, MileageVaultWidgetProvider::class.java)
            val ids = manager.getAppWidgetIds(component)
            for (id in ids) {
                updateWidget(context, manager, id)
            }
        }

        private fun updateWidget(
            context: Context,
            appWidgetManager: AppWidgetManager,
            appWidgetId: Int
        ) {
            val prefs = context.getSharedPreferences(PREFS_NAME, Context.MODE_PRIVATE)
            val vehicleName = prefs.getString(KEY_VEHICLE_NAME, "MileageVault") ?: "MileageVault"
            val odometerText = prefs.getString(KEY_ODOMETER, "-- km") ?: "-- km"
            val averageText = prefs.getString(KEY_AVERAGE, "--") ?: "--"
            val averageUnit = prefs.getString(KEY_UNIT, "km/L") ?: "km/L"
            val progress = prefs.getFloat(KEY_PROGRESS, 0f).coerceIn(0f, 1f)
            val updatedLabel = prefs.getString(KEY_UPDATED, "Tap to log fuel") ?: "Tap to log fuel"

            val gaugeBitmap = renderGaugeRingBitmap(averageText, averageUnit, progress)

            val finalViews = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.S) {
                val compactViews = buildRemoteViews(
                    context = context,
                    appWidgetId = appWidgetId,
                    isCompact = true,
                    vehicleName = vehicleName,
                    odometerText = odometerText,
                    updatedLabel = updatedLabel,
                    gaugeBitmap = gaugeBitmap
                )
                val wideViews = buildRemoteViews(
                    context = context,
                    appWidgetId = appWidgetId,
                    isCompact = false,
                    vehicleName = vehicleName,
                    odometerText = odometerText,
                    updatedLabel = updatedLabel,
                    gaugeBitmap = gaugeBitmap
                )
                RemoteViews(
                    mapOf(
                        SizeF(110f, 100f) to compactViews,
                        SizeF(215f, 100f) to wideViews
                    )
                )
            } else {
                val options = appWidgetManager.getAppWidgetOptions(appWidgetId)
                val minWidthDp = options.getInt(AppWidgetManager.OPTION_APPWIDGET_MIN_WIDTH, 250)
                val isCompact = minWidthDp in 1..214
                buildRemoteViews(
                    context = context,
                    appWidgetId = appWidgetId,
                    isCompact = isCompact,
                    vehicleName = vehicleName,
                    odometerText = odometerText,
                    updatedLabel = updatedLabel,
                    gaugeBitmap = gaugeBitmap
                )
            }

            appWidgetManager.updateAppWidget(appWidgetId, finalViews)
        }

        private fun buildRemoteViews(
            context: Context,
            appWidgetId: Int,
            isCompact: Boolean,
            vehicleName: String,
            odometerText: String,
            updatedLabel: String,
            gaugeBitmap: Bitmap
        ): RemoteViews {
            val layoutId = if (isCompact) {
                R.layout.mileage_vault_widget_compact
            } else {
                R.layout.mileage_vault_widget
            }

            val views = RemoteViews(context.packageName, layoutId)
            views.setTextViewText(R.id.widget_vehicle_name, vehicleName)
            views.setTextViewText(R.id.widget_odometer_value, odometerText)
            if (!isCompact) {
                views.setTextViewText(R.id.widget_updated_label, updatedLabel)
            }
            views.setImageViewBitmap(R.id.widget_gauge_image, gaugeBitmap)

            val launchIntent = Intent(context, MainActivity::class.java).apply {
                flags = Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP
            }
            val pendingIntent = PendingIntent.getActivity(
                context,
                appWidgetId,
                launchIntent,
                PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
            )
            views.setOnClickPendingIntent(R.id.widget_root, pendingIntent)

            return views
        }

        private fun renderGaugeRingBitmap(
            averageText: String,
            unitText: String,
            progress: Float
        ): Bitmap {
            val size = 280
            val bitmap = Bitmap.createBitmap(size, size, Bitmap.Config.ARGB_8888)
            val canvas = Canvas(bitmap)

            val strokeWidth = 22f
            val pad = strokeWidth + 14f
            val arcRect = RectF(pad, pad, size - pad, size - pad)

            // 1. Dark Slate gauge track (240-degree sweep)
            val trackPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                style = Paint.Style.STROKE
                this.strokeWidth = strokeWidth
                strokeCap = Paint.Cap.ROUND
                color = Color.parseColor("#334155")
            }
            canvas.drawArc(arcRect, 150f, 240f, false, trackPaint)

            // 2. Emerald active progress arc
            if (progress > 0f) {
                val sweep = 240f * progress
                val activePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.STROKE
                    this.strokeWidth = strokeWidth
                    strokeCap = Paint.Cap.ROUND
                    shader = LinearGradient(
                        0f,
                        size.toFloat(),
                        size.toFloat(),
                        0f,
                        intArrayOf(
                            Color.parseColor("#059669"),
                            Color.parseColor("#10B981"),
                            Color.parseColor("#34D399")
                        ),
                        null,
                        Shader.TileMode.CLAMP
                    )
                }
                canvas.drawArc(arcRect, 150f, sweep, false, activePaint)

                // Subtle highlight dot at arc tip
                val endAngleRad = Math.toRadians((150f + sweep).toDouble())
                val radius = (size - 2f * pad) / 2f
                val cx = size / 2f
                val cy = size / 2f
                val tipX = cx + (radius * cos(endAngleRad)).toFloat()
                val tipY = cy + (radius * sin(endAngleRad)).toFloat()

                val tipPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                    style = Paint.Style.FILL
                    color = Color.parseColor("#D1FAE5")
                }
                canvas.drawCircle(tipX, tipY, 7f, tipPaint)
            }

            // 3. Centered Average Mileage value
            val valuePaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.WHITE
                textSize = if (averageText.length > 4) 48f else 56f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }
            canvas.drawText(averageText, size / 2f, size / 2f + 12f, valuePaint)

            // 4. Unit label below value
            val unitPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#A7F3D0")
                textSize = 24f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }
            canvas.drawText(unitText, size / 2f, size / 2f + 46f, unitPaint)

            // 5. Micro "AVG" caption at bottom opening
            val avgPaint = Paint(Paint.ANTI_ALIAS_FLAG).apply {
                color = Color.parseColor("#94A3B8")
                textSize = 19f
                typeface = Typeface.create(Typeface.DEFAULT, Typeface.BOLD)
                textAlign = Paint.Align.CENTER
            }
            canvas.drawText("AVG", size / 2f, size - 22f, avgPaint)

            return bitmap
        }
    }
}