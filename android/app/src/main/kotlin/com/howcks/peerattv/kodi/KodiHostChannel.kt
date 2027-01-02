package com.howcks.peerattv.kodi

import android.app.Activity
import com.howcks.peerattv.PeerattNativeDiagnostics
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugin.common.MethodCall
import io.flutter.plugin.common.MethodChannel
import io.flutter.plugin.common.MethodChannel.MethodCallHandler

/** Canal nativo usado somente para iniciar o host Kodi Isolado. */
class KodiHostChannel private constructor(
    private val activity: Activity,
    private val channel: MethodChannel,
) : MethodCallHandler {

    companion object {
        const val CHANNEL_NAME = "com.howcks.peerattv/kodi"

        fun register(
            activity: Activity,
            flutterEngine: FlutterEngine,
        ): KodiHostChannel {
            val channel = MethodChannel(
                flutterEngine.dartExecutor.binaryMessenger,
                CHANNEL_NAME,
            )
            return KodiHostChannel(activity, channel).also {
                channel.setMethodCallHandler(it)
            }
        }
    }

    override fun onMethodCall(call: MethodCall, result: MethodChannel.Result) {
        when (call.method) {
            "getDiagnostics" -> {
                try {
                    result.success(PeerattNativeDiagnostics.readDiagnostics(activity))
                } catch (error: Exception) {
                    result.error(
                        "diagnostics_read_failed",
                        error.message ?: "Falha ao ler os diagnósticos.",
                        null,
                    )
                }
                return
            }
            "clearDiagnostics" -> {
                PeerattNativeDiagnostics.clear(activity)
                result.success(true)
                return
            }
            "startKodiHost" -> {
                // Continue below with the real launch operation.
            }
            else -> {
                result.notImplemented()
                return
            }
        }

        try {
            PeerattNativeDiagnostics.initialize(activity)
            KodiHostLauncher(activity).start()
            PeerattNativeDiagnostics.record(
                activity,
                "info",
                "startKodiHost",
                "Activity Kodi solicitada pelo Flutter.",
            )
            result.success(true)
        } catch (error: KodiRuntimeUnavailableException) {
            PeerattNativeDiagnostics.record(
                activity,
                "error",
                "startKodiHost",
                error.message ?: error.code,
            )
            result.error(error.code, error.message, null)
        } catch (error: Exception) {
            val message = error.message ?: "Falha inesperada ao iniciar o Kodi."
            PeerattNativeDiagnostics.record(
                activity,
                "error",
                "startKodiHost",
                message,
            )
            result.error("kodi_start_failed", message, null)
        }
    }

    fun dispose() {
        channel.setMethodCallHandler(null)
    }
}
