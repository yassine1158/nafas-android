package com.nafas.app

import android.appwidget.AppWidgetManager
import android.content.ComponentName
import android.content.Intent
import android.os.Bundle
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    /** To the app (lib/data/android_phone.dart). */
    private var channel: MethodChannel? = null

    /** The page that a tap on the widget or on an icon shortcut asked for, until the app takes it. */
    private var asked: String? = null

    override fun onCreate(savedInstanceState: Bundle?) {
        // An old intent given again counts as a plain start, for the notifications plugin as for the app: the
        // page of a notification tapped days ago does not open again.
        if (!Launch.fresh(intent.flags, restored = savedInstanceState != null)) {
            intent = Intent(this, MainActivity::class.java).setAction(Intent.ACTION_MAIN)
        }
        asked = Launch.asked(intent.action, intent.getStringExtra(Launch.EXTRA_OPEN))
        super.onCreate(savedInstanceState)
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        channel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "nafas/app").apply {
            setMethodCallHandler(::answer)
        }
    }

    override fun onNewIntent(intent: Intent) {
        val start = this.intent
        // The plugins see the tap: the notifications plugin tells the app at once.
        super.onNewIntent(intent)
        // The activity keeps the intent it started with, so that asking later what started the app does not
        // give this tap again.
        setIntent(start)
        Launch.asked(intent.action, intent.getStringExtra(Launch.EXTRA_OPEN))?.let {
            asked = it
            channel?.invokeMethod("open", null)
        }
    }

    private fun answer(call: MethodCall, result: MethodChannel.Result) {
        try {
            when (call.method) {
                "take" -> result.success(asked).also { asked = null }
                "widget" -> {
                    NafasWidget.save(applicationContext, call.arguments as String)
                    result.success(null)
                }
                "canPin" -> result.success(AppWidgetManager.getInstance(this).isRequestPinAppWidgetSupported)
                "pin" -> result.success(AppWidgetManager.getInstance(this)
                    .requestPinAppWidget(ComponentName(this, NafasWidget::class.java), null, null))
                "shortcuts" -> {
                    val items = (call.arguments as List<*>).map {
                        val item = it as Map<*, *>
                        item["id"] as String to item["label"] as String
                    }
                    IconShortcuts.set(applicationContext, items)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        } catch (e: Exception) {
            // The app catches it, and tries again at its next sync.
            result.error("failed", e.message, null)
        }
    }
}
