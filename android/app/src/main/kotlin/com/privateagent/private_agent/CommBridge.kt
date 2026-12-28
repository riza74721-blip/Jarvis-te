package com.privateagent.private_agent

import android.app.Notification
import android.app.NotificationChannel
import android.app.NotificationManager
import android.app.PendingIntent
import android.app.RemoteInput
import android.content.BroadcastReceiver
import android.content.Context
import android.content.Intent
import android.content.IntentFilter
import android.media.AudioDeviceInfo
import android.media.AudioManager
import android.net.Uri
import android.os.Build
import android.os.Bundle
import android.os.Handler
import android.os.Looper
import io.flutter.plugin.common.MethodChannel
import java.util.concurrent.ConcurrentHashMap

/**
 * İletişim, çağrı sekreteri ve JARVIS LIVE için yerel köprü.
 * Kanal: com.privateagent/comm. Olaylar Dart'a "onEvent" ile gider.
 * Özel mesaj içerikleri Android günlüğüne YAZILMAZ.
 */
object CommBridge {
    var channel: MethodChannel? = null
    private val main = Handler(Looper.getMainLooper())

    /** Bildirimden gelen WhatsApp cevap eylemleri: "paket|başlık" → eylem. */
    val replyActions = ConcurrentHashMap<String, Notification.Action>()

    /** Kendi otomatik yazma/göndermemizin "kullanıcı yazdı" sayılmaması için. */
    @Volatile var suppressOwnerEventsUntil = 0L

    /** JARVIS LIVE açık mı ve ekran açık mı (ekran kapalıyken analiz yok). */
    @Volatile var liveEnabled = false
    @Volatile var screenOn = true
    @Volatile var excludedPackages: Set<String> = emptySet()

    /** Dart motoru kapalıyken gelen son olaylar (uygulama açılınca okunur). */
    private val backlog = java.util.concurrent.CopyOnWriteArrayList<Map<String, Any?>>()

    fun emit(type: String, data: Map<String, Any?>) {
        val payload = HashMap<String, Any?>(data)
        payload["type"] = type
        payload["at"] = System.currentTimeMillis()
        main.post {
            val ch = channel
            if (ch != null) {
                try { ch.invokeMethod("onEvent", payload) } catch (_: Exception) { keep(payload) }
            } else {
                keep(payload)
            }
        }
    }

    private fun keep(p: Map<String, Any?>) {
        if (p["type"] == "screen" || p["type"] == "screenPower") return // ekran olayları bekletilmez
        backlog.add(p)
        while (backlog.size > 50) backlog.removeAt(0)
    }

    fun drainBacklog(): List<Map<String, Any?>> {
        val l = backlog.toList()
        backlog.clear()
        return l
    }

    // ---------------------------------------------------------------- WhatsApp

    fun openWhatsAppChat(ctx: Context, phone: String, text: String?, pkg: String): Boolean {
        return try {
            var url = "https://api.whatsapp.com/send?phone=" + Uri.encode(phone)
            if (!text.isNullOrEmpty()) url += "&text=" + Uri.encode(text)
            val i = Intent(Intent.ACTION_VIEW, Uri.parse(url)).apply {
                setPackage(pkg)
                addFlags(Intent.FLAG_ACTIVITY_NEW_TASK or Intent.FLAG_ACTIVITY_CLEAR_TOP)
            }
            ctx.startActivity(i)
            true
        } catch (_: Exception) {
            false
        }
    }

    fun installed(ctx: Context, pkgs: List<String>): List<String> = pkgs.filter {
        try {
            ctx.packageManager.getPackageInfo(it, 0); true
        } catch (_: Exception) { false }
    }

    /** Bildirimdeki "Yanıtla" eylemiyle cevap gönderir (WhatsApp'ı açmadan). */
    fun replyViaNotification(ctx: Context, key: String, text: String): Boolean {
        val action = replyActions[key] ?: return false
        val inputs = action.remoteInputs ?: return false
        if (inputs.isEmpty()) return false
        val intent = Intent()
        val bundle = Bundle()
        for (ri in inputs) bundle.putCharSequence(ri.resultKey, text)
        RemoteInput.addResultsToIntent(inputs, intent, bundle)
        return try {
            suppressOwnerEventsUntil = System.currentTimeMillis() + 4000
            action.actionIntent.send(ctx, 0, intent)
            true
        } catch (_: Exception) {
            false
        }
    }

    // ---------------------------------------------------------------- Ses / kulaklık

    fun headsetConnected(ctx: Context): Boolean {
        val am = ctx.getSystemService(Context.AUDIO_SERVICE) as AudioManager
        val outs = am.getDevices(AudioManager.GET_DEVICES_OUTPUTS)
        return outs.any {
            it.type == AudioDeviceInfo.TYPE_BLUETOOTH_A2DP ||
                it.type == AudioDeviceInfo.TYPE_BLUETOOTH_SCO ||
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADSET ||
                it.type == AudioDeviceInfo.TYPE_WIRED_HEADPHONES ||
                it.type == AudioDeviceInfo.TYPE_USB_HEADSET ||
                (Build.VERSION.SDK_INT >= 31 && it.type == AudioDeviceInfo.TYPE_BLE_HEADSET)
        }
    }

    private var noisyReceiver: BroadcastReceiver? = null
    fun watchAudioRoute(ctx: Context) {
        if (noisyReceiver != null) return
        noisyReceiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context?, i: Intent?) {
                // Kulaklık çıkarıldı: özel konuşma hoparlöre geçmesin.
                emit("headsetRemoved", emptyMap())
            }
        }
        try {
            ctx.applicationContext.registerReceiver(noisyReceiver, IntentFilter(AudioManager.ACTION_AUDIO_BECOMING_NOISY))
        } catch (_: Exception) {}
        // Ekran kapalıyken LIVE analiz yapmaz.
        val screenReceiver = object : BroadcastReceiver() {
            override fun onReceive(c: Context?, i: Intent?) {
                screenOn = i?.action != Intent.ACTION_SCREEN_OFF
                emit("screenPower", mapOf("on" to screenOn))
            }
        }
        try {
            val f = IntentFilter().apply {
                addAction(Intent.ACTION_SCREEN_OFF)
                addAction(Intent.ACTION_SCREEN_ON)
            }
            ctx.applicationContext.registerReceiver(screenReceiver, f)
        } catch (_: Exception) {}
    }

    // ---------------------------------------------------------------- LIVE göstergesi

    private const val LIVE_CHANNEL = "jarvis_live"
    private const val LIVE_NOTIF_ID = 7301
    const val ACTION_LIVE_STOP = "com.privateagent.LIVE_STOP"
    const val ACTION_LIVE_PAUSE = "com.privateagent.LIVE_PAUSE30"

    fun showLiveIndicator(ctx: Context, text: String) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        if (Build.VERSION.SDK_INT >= 26 && nm.getNotificationChannel(LIVE_CHANNEL) == null) {
            nm.createNotificationChannel(NotificationChannel(LIVE_CHANNEL, "JARVIS LIVE", NotificationManager.IMPORTANCE_LOW))
        }
        val flags = PendingIntent.FLAG_UPDATE_CURRENT or PendingIntent.FLAG_IMMUTABLE
        val stop = PendingIntent.getBroadcast(ctx, 1, Intent(ACTION_LIVE_STOP).setPackage(ctx.packageName), flags)
        val pause = PendingIntent.getBroadcast(ctx, 2, Intent(ACTION_LIVE_PAUSE).setPackage(ctx.packageName), flags)
        val open = PendingIntent.getActivity(ctx, 3, Intent(ctx, MainActivity::class.java), flags)
        val b = if (Build.VERSION.SDK_INT >= 26) Notification.Builder(ctx, LIVE_CHANNEL) else @Suppress("DEPRECATION") Notification.Builder(ctx)
        val n = b.setSmallIcon(R.mipmap.ic_launcher)
            .setContentTitle("JARVIS LIVE açık")
            .setContentText(text)
            .setOngoing(true)
            .setContentIntent(open)
            .addAction(Notification.Action.Builder(null, "Tüm takibi durdur", stop).build())
            .addAction(Notification.Action.Builder(null, "30 dk duraklat", pause).build())
            .build()
        try { nm.notify(LIVE_NOTIF_ID, n) } catch (_: Exception) {}
    }

    fun hideLiveIndicator(ctx: Context) {
        val nm = ctx.getSystemService(Context.NOTIFICATION_SERVICE) as NotificationManager
        nm.cancel(LIVE_NOTIF_ID)
    }
}

/** LIVE bildirimindeki düğmeler. */
class LiveControlReceiver : BroadcastReceiver() {
    override fun onReceive(context: Context, intent: Intent) {
        when (intent.action) {
            CommBridge.ACTION_LIVE_STOP -> {
                CommBridge.liveEnabled = false
                CommBridge.hideLiveIndicator(context)
                context.getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
                    .edit().putBoolean("flutter.live_enabled", false).apply()
                CommBridge.emit("liveStop", emptyMap())
            }
            CommBridge.ACTION_LIVE_PAUSE -> {
                CommBridge.emit("livePause", mapOf("minutes" to 30))
            }
        }
    }
}
