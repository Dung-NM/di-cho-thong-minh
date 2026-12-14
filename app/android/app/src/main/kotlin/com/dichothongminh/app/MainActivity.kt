package com.dichothongminh.app

import android.Manifest
import android.content.Intent
import android.content.pm.PackageManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.provider.Settings
import android.view.View
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private companion object {
        const val ASK_CODE = 8001
    }

    private val reminders by lazy { Reminders(applicationContext) }
    private var channel: MethodChannel? = null
    private var asking: MethodChannel.Result? = null

    /** App được mở bằng cách bấm thông báo, và phần Dart chưa xử lý. */
    private var opened = false

    override fun onCreate(savedInstanceState: Bundle?) {
        // Mở lại từ danh sách app gần đây thì Android đưa lại đúng lệnh cũ: không tính là vừa bấm thông báo.
        opened = savedInstanceState == null && intent.flags and Intent.FLAG_ACTIVITY_LAUNCHED_FROM_HISTORY == 0 && intent.action == Reminders.ACTION_OPEN
        super.onCreate(savedInstanceState)
        reminders.createFamilyChannel()
        // Gõ bằng bàn phím rời thì Android tô viền quanh cả màn hình, vì nó coi app là một ô đang chọn.
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            findViewById<View>(FLUTTER_VIEW_ID)?.defaultFocusHighlightEnabled = false
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        if (intent.action != Reminders.ACTION_OPEN) return
        opened = true
        channel?.invokeMethod("opened", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, Reminders.DART_CHANNEL).apply {
            setMethodCallHandler { call, result ->
                when (call.method) {
                    "turnOn" -> {
                        reminders.turnOn()
                        result.success(null)
                    }
                    "turnOff" -> {
                        opened = false
                        reminders.turnOff()
                        result.success(null)
                    }
                    "status" -> result.success(mapOf("allowed" to reminders.allowed, "canAsk" to canAsk, "offered" to reminders.offered))
                    "markOffered" -> {
                        reminders.offered = true
                        result.success(null)
                    }
                    "enable" -> enable(result)
                    "takeOpened" -> {
                        result.success(opened)
                        opened = false
                    }
                    else -> result.notImplemented()
                }
            }
        }
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        channel?.setMethodCallHandler(null)
        channel = null
        super.cleanUpFlutterEngine(flutterEngine)
    }

    /** Android còn cho hiện hộp hỏi quyền. Từ chối hai lần thì chỉ bật lại được trong cài đặt. */
    private val canAsk: Boolean
        get() = Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU &&
            checkSelfPermission(Manifest.permission.POST_NOTIFICATIONS) != PackageManager.PERMISSION_GRANTED &&
            (!reminders.asked || shouldShowRequestPermissionRationale(Manifest.permission.POST_NOTIFICATIONS))

    /** Hỏi quyền nếu còn được hỏi, không thì mở cài đặt thông báo của app. */
    private fun enable(result: MethodChannel.Result) {
        if (asking != null) return result.success(null) // hộp hỏi đang mở
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU && canAsk) {
            reminders.asked = true
            asking = result
            return requestPermissions(arrayOf(Manifest.permission.POST_NOTIFICATIONS), ASK_CODE)
        }
        val settings = if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
            Intent(Settings.ACTION_APP_NOTIFICATION_SETTINGS).putExtra(Settings.EXTRA_APP_PACKAGE, packageName)
        } else {
            Intent(Settings.ACTION_APPLICATION_DETAILS_SETTINGS, Uri.fromParts("package", packageName, null))
        }
        startActivity(settings)
        result.success(null)
    }

    override fun onRequestPermissionsResult(requestCode: Int, permissions: Array<out String>, grantResults: IntArray) {
        super.onRequestPermissionsResult(requestCode, permissions, grantResults)
        if (requestCode != ASK_CODE) return
        asking?.success(null)
        asking = null
    }
}
