package com.howcks.peerattv.kodi

import android.app.Activity
import android.content.ActivityNotFoundException
import android.content.ComponentName
import android.content.Intent
import android.content.pm.PackageManager
import com.howcks.peerattv.PeerattNativeDiagnostics

class KodiRuntimeUnavailableException(val code: String, message: String) :
    Exception(message)

/**
 * Abre somente a Activity do Kodi que será mergeada no próprio APK.
 *
 * O Splash oficial descompacta os assets antes de abrir o player nativo.
 * Não usa package name externo nem intent implícito: sem o payload nativo
 * oficial, a operação falha explicitamente em vez de abrir outro aplicativo.
 */
class KodiHostLauncher(private val activity: Activity) {
    fun start() {
        PeerattNativeDiagnostics.initialize(activity)
        try {
            Class.forName(RUNTIME_ACTIVITY)
        } catch (error: ClassNotFoundException) {
            throw runtimeMissing()
        } catch (error: LinkageError) {
            throw runtimeMissing()
        }

        val component = ComponentName(activity.packageName, RUNTIME_ACTIVITY)
        try {
            activity.packageManager.getActivityInfo(component, 0)
        } catch (error: PackageManager.NameNotFoundException) {
            throw runtimeMissing()
        }

        try {
            activity.startActivity(Intent().setComponent(component))
        } catch (error: ActivityNotFoundException) {
            throw runtimeMissing()
        } catch (error: SecurityException) {
            throw KodiRuntimeUnavailableException(
                "kodi_start_blocked",
                "O Android bloqueou a abertura do runtime Kodi.",
            )
        }
    }

    private fun runtimeMissing() = KodiRuntimeUnavailableException(
        "kodi_runtime_missing",
        "O runtime Kodi oficial não está empacotado neste APK.",
    )

    companion object {
        const val RUNTIME_ACTIVITY = "com.howcks.peerattv.Splash"
    }
}
