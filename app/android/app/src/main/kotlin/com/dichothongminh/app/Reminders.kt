package com.dichothongminh.app

import android.app.AlarmManager
import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.content.Context
import android.content.Intent
import android.os.Build
import java.util.Calendar

/** Hẹn giờ và hiện thông báo nhắc hết hạn (FR-09). Nội dung do phần Dart viết. */
class Reminders(private val context: Context) {
    companion object {
        /** Tên kênh nói chuyện với phần Dart, xem lib/data/phone_reminders.dart. */
        const val DART_CHANNEL = "com.dichothongminh.app/reminders"
        const val ACTION_RING = "com.dichothongminh.app.RING"
        const val ACTION_OPEN = "com.dichothongminh.app.OPEN_EXPIRING"
        private const val CHANNEL = "expiry"

        /** Kênh của thông báo đẩy; máy chủ ghi đúng tên này, xem backend/src/lib/push.js. */
        private const val FAMILY_CHANNEL = "family"
        private const val NOTIFICATION_ID = 1
        private const val ON = "on"
        private const val DONE_DAY = "doneDay"
    }

    private val prefs = context.getSharedPreferences("reminders", Context.MODE_PRIVATE)
    private val alarms get() = context.getSystemService(Context.ALARM_SERVICE) as AlarmManager
    private val notifications get() = context.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager

    private val ring: PendingIntent
        get() = PendingIntent.getBroadcast(context, 0, Intent(context, ReminderReceiver::class.java).setAction(ACTION_RING), PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE)

    /** Đang có người đăng nhập và ở trong một gia đình. */
    val isOn get() = prefs.getBoolean(ON, false)

    fun turnOn() {
        if (!isOn) {
            val now = Calendar.getInstance()
            // Vừa vào nhà sau giờ nhắc thì bắt đầu từ ngày mai, không nhắc ngay trước mặt.
            val done = if (now.get(Calendar.HOUR_OF_DAY) >= REMIND_HOUR) dayKey(now) else null
            prefs.edit().putBoolean(ON, true).putString(DONE_DAY, done).apply()
        }
        createChannel()
        schedule()
    }

    fun turnOff() {
        prefs.edit().putBoolean(ON, false).apply()
        alarms.cancel(ring)
        notifications.cancel(NOTIFICATION_ID)
    }

    /** Android quên giờ hẹn khi khởi động lại hoặc cập nhật app, nên những lúc đó cũng phải gọi. */
    fun schedule() {
        if (isOn) alarms.setAndAllowWhileIdle(AlarmManager.RTC_WAKEUP, nextReminder(Calendar.getInstance(), prefs.getString(DONE_DAY, null)), ring)
    }

    /** Tới giờ: tính là đã tới lượt hôm nay và hẹn luôn ngày mai, để có lỗi giữa chừng cũng không mất các ngày sau. */
    fun startToday() {
        prefs.edit().putString(DONE_DAY, dayKey(Calendar.getInstance())).commit()
        schedule()
    }

    /** Điện thoại có cho app hiện thông báo không. */
    val allowed: Boolean
        get() = notifications.areNotificationsEnabled() &&
            (Build.VERSION.SDK_INT < Build.VERSION_CODES.O || notifications.getNotificationChannel(CHANNEL)?.importance != NotificationManager.IMPORTANCE_NONE)

    /** App đã tự mời bật thông báo lần nào chưa; chỉ mời một lần. */
    var offered: Boolean
        get() = prefs.getBoolean("offered", false)
        set(v) = prefs.edit().putBoolean("offered", v).apply()

    /** Android đã từng hỏi quyền chưa. */
    var asked: Boolean
        get() = prefs.getBoolean("asked", false)
        set(v) = prefs.edit().putBoolean("asked", v).apply()

    private fun createChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(CHANNEL, "Nhắc hết hạn", NotificationManager.IMPORTANCE_DEFAULT)
        channel.description = "Mỗi sáng một thông báo, gộp mọi món sắp hết hạn"
        notifications.createNotificationChannel(channel)
    }

    /** Gọi khi mở app: Android phải có kênh trước khi Firebase hiện thông báo vào đó. */
    fun createFamilyChannel() {
        if (Build.VERSION.SDK_INT < Build.VERSION_CODES.O) return
        val channel = NotificationChannel(FAMILY_CHANNEL, "Việc trong nhà", NotificationManager.IMPORTANCE_HIGH)
        channel.description = "Khi bạn được giao món cần mua hoặc được mời vào gia đình"
        notifications.createNotificationChannel(channel)
    }

    fun show(title: String, body: String) {
        if (!isOn) return // vừa đăng xuất trong lúc đang hỏi máy chủ
        createChannel()
        val open = Intent(context, MainActivity::class.java).setAction(ACTION_OPEN).addFlags(Intent.FLAG_ACTIVITY_NEW_TASK)
        val builder = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) Notification.Builder(context, CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(context)
        notifications.notify(
            NOTIFICATION_ID,
            builder
                .setSmallIcon(R.drawable.ic_reminder)
                .setColor(0xFF0B6B3A.toInt())
                .setContentTitle(title)
                .setContentText(body)
                .setStyle(Notification.BigTextStyle().bigText(body))
                .setCategory(Notification.CATEGORY_REMINDER)
                .setContentIntent(PendingIntent.getActivity(context, 0, open, PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE))
                .setAutoCancel(true)
                .build(),
        )
    }
}
