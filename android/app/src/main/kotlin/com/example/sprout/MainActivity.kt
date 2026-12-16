package com.example.sprout

import android.graphics.Color
import android.content.Intent
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.util.TimeZone
import android.os.Build
import android.os.Bundle
import android.view.View
import io.flutter.embedding.android.FlutterActivity

class MainActivity : FlutterActivity() {
    private var widgets: MethodChannel? = null
    private fun takeAction(intent: Intent?): String? {
        val action = intent?.getStringExtra("sprout.shortcut")
        intent?.removeExtra("sprout.shortcut")
        return action?.takeIf { it in setOf("scan", "explore", "groceries") }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        widgets = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "sprout/kitchen")
        widgets?.setMethodCallHandler { call, result ->
            when (call.method) {
                "signKitchenRequest" -> {
                    val payload = call.arguments as? String
                    if (payload == null || payload.length > 4200000) {
                        result.error("input", "Invalid request", null)
                    } else {
                        Thread {
                            val proof = runCatching { KitchenProof.sign(payload) }.getOrNull()
                            runOnUiThread {
                                if (proof == null) result.error("attestation", "Device verification unavailable", null)
                                else result.success(proof)
                            }
                        }.start()
                    }
                }
                "zone" -> result.success(TimeZone.getDefault().id)
                "launch" -> result.success(takeAction(intent))
                "shopping" -> {
                    val count = (call.arguments as? Int) ?: 0
                    getSharedPreferences("widgets", MODE_PRIVATE).edit().putInt("remaining", count).apply()
                    GroceryWidget().refresh(this)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onNewIntent(intent: Intent) {
        super.onNewIntent(intent)
        setIntent(intent)
        if (intent.hasExtra("sprout.shortcut")) widgets?.invokeMethod("shortcut", null)
    }

    override fun onCreate(savedInstanceState: Bundle?) {
        super.onCreate(savedInstanceState)
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            window.statusBarColor = Color.TRANSPARENT
            window.navigationBarColor = Color.TRANSPARENT
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.R) {
            window.setDecorFitsSystemWindows(false)
        } else if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.LOLLIPOP) {
            @Suppress("DEPRECATION")
            window.decorView.systemUiVisibility = (
                View.SYSTEM_UI_FLAG_LAYOUT_STABLE or
                View.SYSTEM_UI_FLAG_LAYOUT_FULLSCREEN or
                View.SYSTEM_UI_FLAG_LAYOUT_HIDE_NAVIGATION
            )
        }
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.Q) {
            window.isStatusBarContrastEnforced = false
            window.isNavigationBarContrastEnforced = false
        }
    }
}
