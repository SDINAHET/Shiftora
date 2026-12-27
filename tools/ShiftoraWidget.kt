package fr.shiftora.shiftora

import android.Manifest
import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.appwidget.AppWidgetManager
import android.appwidget.AppWidgetProvider
import android.content.BroadcastReceiver
import android.content.ComponentName
import android.content.Context
import android.content.Intent
import android.content.pm.PackageManager
import android.os.Build
import android.widget.RemoteViews
import org.json.JSONArray
import java.text.DateFormat
import java.util.Date

internal object ShiftoraSchedule {
    private const val PREFS = "shiftora_native_schedule"
    private const val CHANNEL = "shiftora_reminders"
    private fun prefs(c: Context) = c.getSharedPreferences(PREFS,Context.MODE_PRIVATE)
    fun sync(c: Context, times: List<Long>, enabled: Boolean, minutes: Int) {
        prefs(c).edit().putString("times",JSONArray(times.sorted()).toString()).putBoolean("enabled",enabled).putInt("minutes",minutes.coerceIn(5,120)).apply()
        refresh(c)
        schedule(c)
    }
    private fun times(c: Context): List<Long> = try {
        val a=JSONArray(prefs(c).getString("times","[]"))
        (0 until a.length()).map { a.getLong(it) }
    } catch (_: Exception) { emptyList() }
    private fun open(c: Context)=PendingIntent.getActivity(c,0,Intent(c,MainActivity::class.java),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    fun refresh(c: Context) {
        val manager=AppWidgetManager.getInstance(c)
        val next=times(c).firstOrNull { it>System.currentTimeMillis() }
        val text=if(next==null) "—" else DateFormat.getDateTimeInstance(DateFormat.MEDIUM,DateFormat.SHORT).format(Date(next))
        val views=RemoteViews(c.packageName,R.layout.shiftora_widget)
        views.setTextViewText(R.id.widget_next,text)
        views.setOnClickPendingIntent(R.id.widget_root,open(c))
        manager.updateAppWidget(ComponentName(c,ShiftoraWidget::class.java),views)
    }
    private fun alarm(c: Context)=PendingIntent.getBroadcast(c,42,Intent(c,ShiftoraReminder::class.java),PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)
    fun schedule(c: Context) {
        val manager=c.getSystemService(Context.ALARM_SERVICE) as AlarmManager
        manager.cancel(alarm(c))
        val now=System.currentTimeMillis()
        val p=prefs(c)
        if(!p.getBoolean("enabled",false))return
        val lead=p.getInt("minutes",30)*60_000L
        val target=times(c).map { it-lead }.firstOrNull { it>now+1000 } ?: return
        manager.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP,target,alarm(c))
    }
    fun notify(c: Context) {
        val p=prefs(c)
        val now=System.currentTimeMillis()
        val lead=p.getInt("minutes",30)*60_000L
        val next=times(c).firstOrNull { it>now && it-lead<=now+60000 }
        if(p.getBoolean("enabled",false)&&next!=null&&(Build.VERSION.SDK_INT<33||c.checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS)==PackageManager.PERMISSION_GRANTED)){
            val manager=c.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
            if(Build.VERSION.SDK_INT>=26)manager.createNotificationChannel(NotificationChannel(CHANNEL,"Shiftora",NotificationManager.IMPORTANCE_DEFAULT))
            val builder=if(Build.VERSION.SDK_INT>=26)Notification.Builder(c,CHANNEL) else Notification.Builder(c)
            manager.notify(42,builder.setSmallIcon(android.R.drawable.ic_lock_idle_alarm).setContentTitle("Shiftora").setContentText(DateFormat.getDateTimeInstance(DateFormat.MEDIUM,DateFormat.SHORT).format(Date(next))).setContentIntent(open(c)).setAutoCancel(true).build())
        }
        refresh(c)
        schedule(c)
    }
}
class ShiftoraWidget:AppWidgetProvider(){
    override fun onUpdate(context:Context,manager:AppWidgetManager,ids:IntArray){ShiftoraSchedule.refresh(context)}
}
class ShiftoraReminder:BroadcastReceiver(){
    override fun onReceive(context:Context,intent:Intent){ShiftoraSchedule.notify(context)}
}
class ShiftoraBoot:BroadcastReceiver(){
    override fun onReceive(context:Context,intent:Intent){ShiftoraSchedule.refresh(context);ShiftoraSchedule.schedule(context)}
}
