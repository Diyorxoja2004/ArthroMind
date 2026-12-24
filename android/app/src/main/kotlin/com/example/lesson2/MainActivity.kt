package com.example.lesson2

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.File

class MainActivity : FlutterActivity() {
    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "arthromind/storage")
            .setMethodCallHandler { call, result ->
                if (call.method != "getStorageDirectory") {
                    result.notImplemented()
                } else {
                    try {
                        val folder = File(applicationContext.filesDir, "arthromind")
                        if (folder.exists() || folder.mkdirs()) {
                            result.success(folder.absolutePath)
                        } else {
                            result.error("STORAGE_INIT_FAILED", "Unable to create private directory", null)
                        }
                    } catch (error: Exception) {
                        result.error("STORAGE_INIT_FAILED", error.message, null)
                    }
                }
            }
    }
}