package fr.cafelatte

import android.content.ClipData
import android.content.ClipboardManager
import android.os.PersistableBundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.UUID

class MainActivity : FlutterActivity() {
    private val clipboard by lazy { getSystemService(CLIPBOARD_SERVICE) as ClipboardManager }
    private val markerKey = "fr.cafelatte.event"
    private lateinit var channel: MethodChannel
    private val listener = ClipboardManager.OnPrimaryClipChangedListener {
        channel.invokeMethod("changed", null)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "fr.cafelatte/event-clipboard")
        channel.setMethodCallHandler { call, result ->
            try {
                when (call.method) {
                    "write" -> {
                        val marker = UUID.randomUUID().toString()
                        val clip = ClipData.newPlainText("Café Latte", call.arguments as String)
                        clip.description.extras = PersistableBundle().apply { putString(markerKey, marker) }
                        clipboard.setPrimaryClip(clip)
                        result.success(marker)
                    }
                    "marker" -> result.success(clipboard.primaryClipDescription?.extras?.getString(markerKey))
                    else -> result.notImplemented()
                }
            } catch (e: SecurityException) {
                result.error("clipboard", e.message, null)
            }
        }
        clipboard.addPrimaryClipChangedListener(listener)
    }

    override fun cleanUpFlutterEngine(flutterEngine: FlutterEngine) {
        clipboard.removePrimaryClipChangedListener(listener)
        channel.setMethodCallHandler(null)
        super.cleanUpFlutterEngine(flutterEngine)
    }
}
