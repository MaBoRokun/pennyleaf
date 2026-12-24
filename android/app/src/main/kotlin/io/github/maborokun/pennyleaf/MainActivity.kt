package io.github.maborokun.pennyleaf

import android.os.Build
import android.view.WindowManager
import io.flutter.embedding.android.FlutterFragmentActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

// local_auth shows its prompt in a fragment, so a plain FlutterActivity fails.
class MainActivity : FlutterFragmentActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "pennyleaf/privacy")
            .setMethodCallHandler { call, result ->
                if (call.method == "setHidden") {
                    setHidden(call.arguments as Boolean)
                    result.success(null)
                } else {
                    result.notImplemented()
                }
            }
    }

    /** Hides the app's content in the recent apps list. */
    private fun setHidden(hidden: Boolean) {
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            setRecentsScreenshotEnabled(!hidden)
        } else if (hidden) {
            // Older versions only offer this flag, which also blocks screenshots.
            window.addFlags(WindowManager.LayoutParams.FLAG_SECURE)
        } else {
            window.clearFlags(WindowManager.LayoutParams.FLAG_SECURE)
        }
    }
}
