package com.privateagent.private_agent

import android.app.Activity
import android.app.ActivityManager
import android.app.KeyguardManager
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.content.pm.PackageInfo
import android.content.pm.PackageManager
import android.hardware.biometrics.BiometricManager
import android.hardware.biometrics.BiometricPrompt
import android.net.ConnectivityManager
import android.net.NetworkCapabilities
import android.os.BatteryManager
import android.os.Build
import android.os.CancellationSignal
import android.os.PowerManager
import android.provider.Settings
import io.flutter.plugin.common.MethodChannel

/**
 * Aşama 7: SENTINEL, IDENTITY, OFFLINE CORE ve pil koruma için cihazdan
 * okunan bilgiler. Hiçbir ayarı değiştirmez, yalnızca okur. Kimlik doğrulama
 * Android'in kendi penceresiyle (parmak izi / yüz / ekran kilidi) yapılır;
 * JARVIS parmak izini ya da PIN'i hiç görmez.
 */
object DeviceBridge {
    const val CONFIRM_REQUEST = 7312
    var pendingConfirm: MethodChannel.Result? = null

    fun info(ctx: Context): Map<String, Any?> {
        val out = HashMap<String, Any?>()
        out["sdk"] = Build.VERSION.SDK_INT
        out["release"] = Build.VERSION.RELEASE
        out["securityPatch"] = Build.VERSION.SECURITY_PATCH
        out["model"] = Build.MODEL
        try {
            val km = ctx.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
            out["deviceSecure"] = km.isDeviceSecure
        } catch (_: Exception) {}
        try {
            out["adbEnabled"] = Settings.Global.getInt(ctx.contentResolver, Settings.Global.ADB_ENABLED, 0) == 1
            out["devOptions"] = Settings.Global.getInt(ctx.contentResolver, Settings.Global.DEVELOPMENT_SETTINGS_ENABLED, 0) == 1
        } catch (_: Exception) {}
        try {
            out["canInstallUnknown"] = ctx.packageManager.canRequestPackageInstalls()
        } catch (_: Exception) {}
        try {
            val bm = ctx.getSystemService(Context.BATTERY_SERVICE) as BatteryManager
            out["battery"] = bm.getIntProperty(BatteryManager.BATTERY_PROPERTY_CAPACITY)
            val st = ctx.registerReceiver(null, IntentFilter(Intent.ACTION_BATTERY_CHANGED))
            val plugged = st?.getIntExtra(BatteryManager.EXTRA_PLUGGED, 0) ?: 0
            out["charging"] = plugged != 0
            out["batteryTemp"] = (st?.getIntExtra(BatteryManager.EXTRA_TEMPERATURE, 0) ?: 0) / 10.0
        } catch (_: Exception) {}
        try {
            val pm = ctx.getSystemService(Context.POWER_SERVICE) as PowerManager
            out["powerSave"] = pm.isPowerSaveMode
        } catch (_: Exception) {}
        try {
            val am = ctx.getSystemService(Context.ACTIVITY_SERVICE) as ActivityManager
            val mi = ActivityManager.MemoryInfo()
            am.getMemoryInfo(mi)
            out["totalRam"] = mi.totalMem
            out["availRam"] = mi.availMem
            out["lowRam"] = mi.lowMemory
            out["cores"] = Runtime.getRuntime().availableProcessors()
            out["appHeapMax"] = Runtime.getRuntime().maxMemory()
            out["appHeapUsed"] = Runtime.getRuntime().totalMemory() - Runtime.getRuntime().freeMemory()
        } catch (_: Exception) {}
        try {
            val cm = ctx.getSystemService(Context.CONNECTIVITY_SERVICE) as ConnectivityManager
            val caps = cm.getNetworkCapabilities(cm.activeNetwork)
            out["online"] = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_INTERNET) == true
            out["validated"] = caps?.hasCapability(NetworkCapabilities.NET_CAPABILITY_VALIDATED) == true
            out["metered"] = cm.isActiveNetworkMetered
        } catch (_: Exception) {}
        return out
    }

    /** JARVIS'in kendi izinleri: verilmiş olanlar ve özel erişimler. */
    fun permissions(ctx: Context): Map<String, Any?> {
        val granted = ArrayList<String>()
        try {
            val pi: PackageInfo = if (Build.VERSION.SDK_INT >= 33) {
                ctx.packageManager.getPackageInfo(ctx.packageName, PackageManager.PackageInfoFlags.of(PackageManager.GET_PERMISSIONS.toLong()))
            } else {
                @Suppress("DEPRECATION")
                ctx.packageManager.getPackageInfo(ctx.packageName, PackageManager.GET_PERMISSIONS)
            }
            val req = pi.requestedPermissions ?: emptyArray()
            val flags = pi.requestedPermissionsFlags ?: IntArray(0)
            for (i in req.indices) {
                if (i < flags.size && (flags[i] and android.content.pm.PackageInfo.REQUESTED_PERMISSION_GRANTED) != 0) {
                    granted.add(req[i])
                }
            }
        } catch (_: Exception) {}
        val pkg = ctx.packageName
        val acc = try {
            (Settings.Secure.getString(ctx.contentResolver, Settings.Secure.ENABLED_ACCESSIBILITY_SERVICES) ?: "").contains(pkg)
        } catch (_: Exception) { false }
        val notif = try {
            (Settings.Secure.getString(ctx.contentResolver, "enabled_notification_listeners") ?: "").contains(pkg)
        } catch (_: Exception) { false }
        val overlay = try { Settings.canDrawOverlays(ctx) } catch (_: Exception) { false }
        return mapOf("granted" to granted, "accessibility" to acc, "notificationListener" to notif, "overlay" to overlay)
    }

    /**
     * Android'in kendi kimlik doğrulama penceresi. API 30+: biyometrik ya da
     * ekran kilidi; 28–29: biyometrik, yoksa ekran kilidi; 26–27: ekran kilidi.
     * Sonuç: ok, cancel, unavailable, error.
     */
    fun authenticate(activity: Activity, title: String, subtitle: String, result: MethodChannel.Result) {
        val km = activity.getSystemService(Context.KEYGUARD_SERVICE) as KeyguardManager
        if (!km.isDeviceSecure) { result.success("unavailable"); return }
        if (Build.VERSION.SDK_INT >= 30) {
            val prompt = BiometricPrompt.Builder(activity)
                .setTitle(title)
                .setSubtitle(subtitle)
                .setAllowedAuthenticators(BiometricManager.Authenticators.BIOMETRIC_STRONG or BiometricManager.Authenticators.DEVICE_CREDENTIAL)
                .build()
            runPrompt(activity, prompt, result)
            return
        }
        if (Build.VERSION.SDK_INT >= 28 && activity.packageManager.hasSystemFeature(PackageManager.FEATURE_FINGERPRINT)) {
            @Suppress("DEPRECATION")
            val prompt = BiometricPrompt.Builder(activity)
                .setTitle(title)
                .setSubtitle(subtitle)
                .setDeviceCredentialAllowed(true)
                .build()
            runPrompt(activity, prompt, result)
            return
        }
        @Suppress("DEPRECATION")
        val intent = km.createConfirmDeviceCredentialIntent(title, subtitle)
        if (intent == null) { result.success("unavailable"); return }
        if (pendingConfirm != null) { result.success("error"); return }
        pendingConfirm = result
        @Suppress("DEPRECATION")
        activity.startActivityForResult(intent, CONFIRM_REQUEST)
    }

    private fun runPrompt(activity: Activity, prompt: BiometricPrompt, result: MethodChannel.Result) {
        var answered = false
        fun answer(v: String) {
            if (answered) return
            answered = true
            activity.runOnUiThread { result.success(v) }
        }
        try {
            prompt.authenticate(CancellationSignal(), activity.mainExecutor, object : BiometricPrompt.AuthenticationCallback() {
                override fun onAuthenticationSucceeded(r: BiometricPrompt.AuthenticationResult?) = answer("ok")
                override fun onAuthenticationError(code: Int, msg: CharSequence?) {
                    answer(if (code == BiometricPrompt.BIOMETRIC_ERROR_USER_CANCELED || code == BiometricPrompt.BIOMETRIC_ERROR_CANCELED) "cancel" else "error")
                }
                // Tek başarısız deneme pencereyi kapatmaz; Android yeniden dener.
                override fun onAuthenticationFailed() {}
            })
        } catch (e: Exception) {
            answer("error")
        }
    }

    fun onActivityResult(requestCode: Int, resultCode: Int): Boolean {
        if (requestCode != CONFIRM_REQUEST) return false
        pendingConfirm?.success(if (resultCode == Activity.RESULT_OK) "ok" else "cancel")
        pendingConfirm = null
        return true
    }
}
