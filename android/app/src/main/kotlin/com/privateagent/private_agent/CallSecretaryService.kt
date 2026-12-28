package com.privateagent.private_agent

import android.content.Context
import android.net.Uri
import android.os.Build
import android.os.Handler
import android.os.Looper
import android.provider.ContactsContract
import android.speech.tts.TextToSpeech
import android.telecom.Call
import android.telecom.CallScreeningService
import java.util.Locale

/**
 * Telefon sekreteri: gelen aramayı yakalar ve ayarlara göre arayanı sesli duyurur.
 * Aramayı engellemez; açma/reddetme kullanıcının komutuyla TelecomManager üzerinden yapılır.
 * Android, üçüncü taraf uygulamaların arama sesine konuşmasına izin vermez.
 */
class CallSecretaryService : CallScreeningService() {
    private var tts: TextToSpeech? = null

    override fun onScreenCall(details: Call.Details) {
        // Aramaya hiçbir şekilde dokunma: normal çalsın.
        respondToCall(details, CallResponse.Builder().build())
        if (Build.VERSION.SDK_INT >= 29 && details.callDirection != Call.Details.DIRECTION_INCOMING) return

        val prefs = getSharedPreferences("FlutterSharedPreferences", Context.MODE_PRIVATE)
        if (!prefs.getBoolean("flutter.call_sec_enabled", false)) return
        val number = details.handle?.schemeSpecificPart ?: ""
        val name = lookupName(number)
        val mode = prefs.getString("flutter.call_sec_mode", "all") ?: "all"
        val selected = (prefs.getString("flutter.call_sec_selected", "") ?: "")
            .split(',').map { digits(it) }.filter { it.isNotEmpty() }
        val delaySec = prefs.getLong("flutter.call_sec_delay", 0L)
        val voiceOnly = prefs.getBoolean("flutter.call_sec_voice_only", true)

        val nd = digits(number)
        val match = when (mode) {
            "unknown" -> name == null
            "selected" -> selected.any { it.isNotEmpty() && nd.endsWith(it.takeLast(10)) }
            "busy" -> isDnd()
            else -> true
        }
        CommBridge.emit("callIncoming", mapOf(
            "number" to number,
            "name" to (name ?: ""),
            "known" to (name != null),
            "handled" to match,
            "mode" to mode
        ))
        if (!match || !voiceOnly) return
        val who = name ?: if (number.isBlank()) "Gizli numara" else "Kayıtlı olmayan bir numara"
        Handler(Looper.getMainLooper()).postDelayed({ speak("Efendim, $who arıyor. Açmamı mı, reddetmemi mi istersiniz?") },
            delaySec.coerceIn(0, 30) * 1000)
    }

    private fun isDnd(): Boolean {
        val nm = getSystemService(Context.NOTIFICATION_SERVICE) as android.app.NotificationManager
        return nm.currentInterruptionFilter != android.app.NotificationManager.INTERRUPTION_FILTER_ALL
    }

    private fun digits(s: String) = s.filter { it.isDigit() }

    private fun lookupName(number: String): String? {
        if (number.isBlank()) return null
        return try {
            val uri = Uri.withAppendedPath(ContactsContract.PhoneLookup.CONTENT_FILTER_URI, Uri.encode(number))
            contentResolver.query(uri, arrayOf(ContactsContract.PhoneLookup.DISPLAY_NAME), null, null, null)?.use {
                if (it.moveToFirst()) it.getString(0) else null
            }
        } catch (_: Exception) { null }
    }

    private fun speak(text: String) {
        tts?.shutdown()
        tts = TextToSpeech(applicationContext) { st ->
            if (st == TextToSpeech.SUCCESS) {
                tts?.language = Locale("tr", "TR")
                tts?.speak(text, TextToSpeech.QUEUE_FLUSH, null, "callsec")
            }
        }
    }

    override fun onDestroy() {
        tts?.shutdown()
        super.onDestroy()
    }
}
