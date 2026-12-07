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
 * 2x2 / 4x1 SAO-styled Single Node Status Android Home-Screen Widget.
 * Tapping navigates directly into that node's detail view via deep link.
 */
class NodeStatusWidgetProvider : HomeWidgetProvider() {
    override fun onUpdate(
        context: Context,
        appWidgetManager: AppWidgetManager,
        appWidgetIds: IntArray,
        widgetData: SharedPreferences,
    ) {
        for (appWidgetId in appWidgetIds) {
            val views = RemoteViews(context.packageName, R.layout.widget_node_status).apply {
                val uuid = widgetData.getString("node_uuid", "") ?: ""
                val name = widgetData.getString("node_name", "未绑定节点") ?: "未绑定节点"
                val status = widgetData.getString("node_status", "待机") ?: "待机"
                val online = widgetData.getBoolean("node_online", false)
                val cpuText = widgetData.getString("node_cpu_text", "--") ?: "--"
                val cpuInt = widgetData.getInt("node_cpu_int", 0)
                val ramText = widgetData.getString("node_ram_text", "--") ?: "--"
                val ramInt = widgetData.getInt("node_ram_int", 0)
                val speed = widgetData.getString("node_speed", "打开 APP 同步") ?: "打开 APP 同步"
                val updated = widgetData.getString("node_updated", "--:--") ?: "--:--"

                setTextViewText(R.id.tv_node_name, name)
                setTextViewText(R.id.tv_node_status, status)
                setTextViewText(R.id.tv_node_cpu, cpuText)
                setProgressBar(R.id.pb_node_cpu, 100, cpuInt, false)
                setTextViewText(R.id.tv_node_ram, ramText)
                setProgressBar(R.id.pb_node_ram, 100, ramInt, false)
                setTextViewText(R.id.tv_node_speed, speed)
                setTextViewText(R.id.tv_node_updated, updated)

                val statusColor = ContextCompat.getColor(
                    context,
                    if (online) R.color.sao_brand else R.color.sao_danger,
                )
                setTextColor(R.id.tv_node_status, statusColor)

                val uri = if (uuid.isNotEmpty()) {
                    Uri.parse("komari://node/$uuid")
                } else {
                    Uri.parse("komari://overview")
                }
                val openIntent = HomeWidgetLaunchIntent.getActivity(
                    context,
                    MainActivity::class.java,
                    uri,
                )
                setOnClickPendingIntent(R.id.widget_node_root, openIntent)
            }
            appWidgetManager.updateAppWidget(appWidgetId, views)
        }
    }
}
