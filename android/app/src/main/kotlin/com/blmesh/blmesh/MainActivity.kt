package com.blmesh.blmesh

import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.os.Build
import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel

class MainActivity : FlutterActivity() {
    private val CHANNEL = "com.blmesh/mesh_service"
    private var methodChannel: MethodChannel? = null

    private val meshReceiver = object : BroadcastReceiver() {
        override fun onReceive(context: Context?, intent: Intent?) {
            if (intent?.action == MeshForegroundService.ACTION_MESH_PACKET_RECEIVED) {
                val data = intent.getByteArrayExtra(MeshForegroundService.EXTRA_PACKET_DATA)
                if (data != null) {
                    methodChannel?.invokeMethod("onPacketReceived", data)
                }
            }
        }
    }

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        methodChannel = MethodChannel(flutterEngine.dartExecutor.binaryMessenger, CHANNEL)
        
        if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.TIRAMISU) {
            registerReceiver(meshReceiver, IntentFilter(MeshForegroundService.ACTION_MESH_PACKET_RECEIVED), Context.RECEIVER_NOT_EXPORTED)
        } else {
            registerReceiver(meshReceiver, IntentFilter(MeshForegroundService.ACTION_MESH_PACKET_RECEIVED))
        }

        methodChannel?.setMethodCallHandler { call, result ->
            when (call.method) {
                "startService" -> {
                    val intent = Intent(this, MeshForegroundService::class.java)
                    if (Build.VERSION.SDK_INT >= Build.VERSION_CODES.O) {
                        startForegroundService(intent)
                    } else {
                        startService(intent)
                    }
                    result.success(null)
                }
                "stopService" -> {
                    val intent = Intent(this, MeshForegroundService::class.java)
                    stopService(intent)
                    result.success(null)
                }
                else -> result.notImplemented()
            }
        }
    }

    override fun onDestroy() {
        unregisterReceiver(meshReceiver)
        super.onDestroy()
    }
}
