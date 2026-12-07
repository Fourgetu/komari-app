package com.komari.komari_app

import android.appwidget.AppWidgetManager
import android.content.Context
import android.content.SharedPreferences
import android.net.Uri
import android.widget.RemoteViews
import androidx.core.content.ContextCompat
import es.antonborri.home_widget.HomeWidgetLaunchIntent
import es.antonborri.home_widget.HomeWidgetProvider

/**
 * 4x2 SAO-styled Cluster Overview Android Home-Screen Widget.
 */
class ClusterOverviewWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_cluster_overview).apply {
                val title = widgetData.getString("cluster_title", "Komari Monitor") ?: "Komari Monitor"
                val online = widgetData.getString("cluster_online", "-- / -- 在线") ?: "-- / -- 在线"
                val offlineCount = widgetData.getInt("cluster_offline_count", 0)
                val cpu = widgetData.getString("cluster_cpu", "0.0%") ?: "0.0%"
                val cpuInt = widgetData.getInt("cluster_cpu_int", 0)
                val speed = widgetData.getString("cluster_speed", "↑ 0B/s  ↓ 0B/s") ?: "↑ 0B/s  ↓ 0B/s"
                val expiry = widgetData.getString("cluster_expiry", "等待同步") ?: "等待同步"
                val updated = widgetData.getString("cluster_updated", "点击打开") ?: "点击打开"

                setTextViewText(R.id.tv_cluster_title, title)
                setTextViewText(R.id.tv_cluster_online, online)
                setTextViewText(R.id.tv_cluster_cpu, cpu)
                setProgressBar(R.id.pb_cluster_cpu, 100, cpuInt, false)
                setTextViewText(R.id.tv_cluster_speed, speed)
                setTextViewText(R.id.tv_cluster_expiry, expiry)
                setTextViewText(R.id.tv_cluster_updated, updated)

                val badgeColor = ContextCompat.getColor(
                    context,
                    if (offlineCount > 0) R.color.sao_danger else R.color.sao_brand,
                )
                setTextColor(R.id.tv_cluster_online, badgeColor)

                val openIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    Uri.parse("komari://overview"),
                )
                setOnClickPendingIntent(R.id.widget_cluster_root, openIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
