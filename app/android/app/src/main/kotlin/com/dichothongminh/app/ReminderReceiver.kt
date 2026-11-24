package com.dichothongminh.app

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.os.Handler
import android.os.Looper
import android.util.Log
import io.flutter.FlutterInjector
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.dart.DartExecutor
import io.flutter.plugin.common.MethodChannel

/** Nhận giờ hẹn, và những lúc phải hẹn lại: khởi động máy, cập nhật app, đổi giờ. */
class ReminderReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        val app = context.applicationContext
        val reminders = Reminders(app)
        if (!reminders.isOn) return
        if (intent.action != Reminders.ACTION_RING) return reminders.schedule()
        reminders.startToday()
        if (!reminders.allowed) return // không hiện được thì đừng dùng mất lượt của ngày trên máy chủ
        val pending = goAsync()
        BackgroundReminder.run(app, reminders) { pending.finish() }
    }
}

/** Chạy hàm remindMain của phần Dart mà không mở app. */
private object BackgroundReminder {
    /** Android cho tối đa 60 giây; phần Dart tự dừng chờ mạng trước mốc này nhiều. */
    private const val LIMIT_MS = 30_000L
    private var running = false

    fun run(app: Context, reminders: Reminders, finished: () -> Unit) {
        if (running) return finished()
        running = true
        val main = Handler(Looper.getMainLooper())
        var engine: FlutterEngine? = null
        var ended = false
        fun end() {
            if (ended) return
            ended = true
            running = false
            main.removeCallbacksAndMessages(null)
            // Đang ở giữa một lời gọi của chính máy chạy này nên để lượt sau mới tắt nó.
            main.post {
                engine?.destroy()
                finished()
            }
        }
        try {
            val started = FlutterEngine(app).also { engine = it }
            MethodChannel(started.dartExecutor.binaryMessenger, Reminders.DART_CHANNEL).setMethodCallHandler { call, result ->
                when (call.method) {
                    "show" -> {
                        reminders.show(call.argument<String>("title")!!, call.argument<String>("body")!!)
                        result.success(null)
                    }
                    "done" -> {
                        result.success(null)
                        end()
                    }
                    else -> result.notImplemented()
                }
            }
            main.postDelayed(::end, LIMIT_MS)
            started.dartExecutor.executeDartEntrypoint(DartExecutor.DartEntrypoint(FlutterInjector.instance().flutterLoader().findAppBundlePath(), "remindMain"))
        } catch (e: Exception) {
            Log.e("Reminders", "Không chạy được phần nhắc hạn", e)
            end()
        }
    }
}
