package io.github.monsiu.custom_rr

import io.flutter.embedding.android.FlutterActivity
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodChannel
import java.io.BufferedReader
import java.io.InputStreamReader

class MainActivity : FlutterActivity() {
    // Read-only build properties the Treble/GSI check needs; nothing else is exposed.
    private val trebleProps = listOf(
        "ro.treble.enabled",
        "ro.product.cpu.abi",
        "ro.product.cpu.abilist64",
        "ro.build.ab_update",
        "ro.boot.slot_suffix",
        "ro.boot.dynamic_partitions",
        "ro.build.system_root_image",
        "ro.vndk.version",
        "ro.vendor.build.version.sdk",
        "ro.product.first_api_level",
        "ro.board.first_api_level",
        "ro.build.version.sdk",
    )

    override fun configureFlutterEngine(flutterEngine: FlutterEngine) {
        super.configureFlutterEngine(flutterEngine)
        MethodChannel(flutterEngine.dartExecutor.binaryMessenger, "custom_rr/treble")
            .setMethodCallHandler { call, result ->
                if (call.method == "props") {
                    Thread {
                        val props = readProps()
                        runOnUiThread { result.success(props) }
                    }.start()
                } else {
                    result.notImplemented()
                }
            }
    }

    private fun readProps(): Map<String, String> {
        val out = HashMap<String, String>()
        for (key in trebleProps) {
            try {
                val process = ProcessBuilder("getprop", key).redirectErrorStream(true).start()
                val value = BufferedReader(InputStreamReader(process.inputStream)).use { it.readLine() ?: "" }
                process.waitFor()
                out[key] = value.trim()
            } catch (_: Exception) {
                out[key] = ""
            }
        }
        return out
    }
}
