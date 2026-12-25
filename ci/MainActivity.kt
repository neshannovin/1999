package com.shavix.shavix

import android.content.Intent
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private var pending: MethodChannel.Result? = null
    override fun configureFlutterEngine(engine: FlutterEngine) {
        super.configureFlutterEngine(engine)
        MethodChannel(engine.dartExecutor.binaryMessenger, "shavix/ava").setMethodCallHandler { call, result ->
            if (call.method != "open") result.notImplemented()
            else if (pending != null) result.error("busy", "آوا باز است", null)
            else {
                pending = result
                try {
                    startActivityForResult(Intent(this, dev.ava.voice.Main::class.java)
                        .putExtra("lesson", call.arguments as String), 8113)
                } catch (e: Exception) {
                    pending = null
                    result.error("launch", e.message, null)
                }
            }
        }
    }

    override fun onActivityResult(requestCode: Int, resultCode: Int, data: Intent?) {
        if (requestCode != 8113) return super.onActivityResult(requestCode, resultCode, data)
        val callback = pending
        pending = null
        callback?.success(data?.getStringExtra("pair"))
    }
}
