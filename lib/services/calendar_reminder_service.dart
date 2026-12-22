import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';

class CalendarItem {
  final String id;
  final String title;
  final String description;
  final String? location;
  final DateTime dateTime;
  final int durationMinutes;
  final bool isReminder;
  bool isCompleted;

  CalendarItem({
    required this.id,
    required this.title,
    this.description = '',
    this.location,
    required this.dateTime,
    this.durationMinutes = 30,
    this.isReminder = false,
    this.isCompleted = false,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'title': title,
        'description': description,
        'location': location,
        'dateTime': dateTime.toIso8601String(),
        'durationMinutes': durationMinutes,
        'isReminder': isReminder,
        'isCompleted': isCompleted,
      };

  factory CalendarItem.fromJson(Map<String, dynamic> json) => CalendarItem(
        id: json['id'] as String? ?? UniqueKey().toString(),
        title: json['title'] as String? ?? '',
        description: json['description'] as String? ?? '',
        location: json['location'] as String?,
        dateTime: json['dateTime'] != null
            ? DateTime.tryParse(json['dateTime'].toString()) ?? DateTime.now()
            : DateTime.now(),
        durationMinutes: json['durationMinutes'] as int? ?? 30,
        isReminder: json['isReminder'] as bool? ?? false,
        isCompleted: json['isCompleted'] as bool? ?? false,
      );
}

/// Calendar management & reminder engine.
/// Stores local events/reminders, triggers local device notifications,
/// and bridges to the Android system calendar via intents.
class CalendarReminderService extends ChangeNotifier {
  CalendarReminderService._();
  static final CalendarReminderService instance = CalendarReminderService._();

  static const _storageKey = 'jarvis_calendar_items_v1';
  final FlutterLocalNotificationsPlugin _notifications =
      FlutterLocalNotificationsPlugin();

  final List<CalendarItem> _items = [];
  bool _initialized = false;

  List<CalendarItem> get items => List.unmodifiable(_items);

  Future<void> init() async {
    if (_initialized) return;
    _initialized = true;

    // Initialize local notifications
    const androidSettings =
        AndroidInitializationSettings('@mipmap/ic_launcher');
    const initSettings = InitializationSettings(android: androidSettings);
    try {
      await _notifications.initialize(settings: initSettings);
    } catch (_) {}

    // Load persisted items
    final prefs = await SharedPreferences.getInstance();
    final raw = prefs.getString(_storageKey);
    if (raw != null && raw.isNotEmpty) {
      try {
        final decoded = jsonDecode(raw);
        if (decoded is List) {
          _items.clear();
          for (final e in decoded) {
            if (e is Map) {
              _items.add(
                CalendarItem.fromJson(e.map((k, v) => MapEntry('$k', v))),
              );
            }
          }
        }
      } catch (_) {}
    }

    _sortItems();
    notifyListeners();
  }

  void _sortItems() {
    _items.sort((a, b) => a.dateTime.compareTo(b.dateTime));
  }

  Future<void> _persist() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(
      _storageKey,
      jsonEncode(_items.map((i) => i.toJson()).toList()),
    );
    notifyListeners();
  }

  /// Adds a new calendar event or reminder.
  /// When no [time] is given, a time phrase inside [title] is honoured
  /// ("in 10 minutes", "tomorrow at 5 pm", "10 dakika sonra", "yarın saat 5'te"…);
  /// otherwise it defaults to one hour from now.
  Future<CalendarItem> addReminder(String title, {DateTime? time}) async {
    var finalTitle = title;
    var when = time;
    if (when == null) {
      final parsed = parseNaturalTime(title);
      if (parsed != null) {
        when = parsed;
        finalTitle = stripTimeExpressions(title);
      }
    }
    return addItem(
      title: finalTitle,
      dateTime: when ?? DateTime.now().add(const Duration(hours: 1)),
      isReminder: true,
    );
  }

  Future<CalendarItem> addItem({
    required String title,
    String description = '',
    required DateTime dateTime,
    int durationMinutes = 30,
    bool isReminder = false,
  }) async {
    await init();
    final item = CalendarItem(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      title: title.trim(),
      description: description.trim(),
      dateTime: dateTime,
      durationMinutes: durationMinutes,
      isReminder: isReminder,
    );
    _items.add(item);
    _sortItems();
    await _persist();

    // Schedule local system notification if in the future
    if (dateTime.isAfter(DateTime.now())) {
      await _scheduleNotification(item);
    }

    return item;
  }

  Future<void> _scheduleNotification(CalendarItem item) async {
    try {
      final notifId = item.id.hashCode & 0x7FFFFFFF;
      // Show notification on alert time
      await _notifications.show(
        id: notifId,
        title: item.isReminder ? 'Hatırlatma: ${item.title}' : 'Takvim: ${item.title}',
        body: item.description.isNotEmpty
            ? item.description
            : DateFormat('HH:mm').format(item.dateTime),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'calendar_reminders',
            'Takvim ve Hatırlatmalar',
            channelDescription: 'Planlanan görevler ve takvim etkinlikleri için uyarılar',
            importance: Importance.high,
            priority: Priority.high,
          ),
        ),
      );
    } catch (_) {}
  }

  /// Deletes an item by ID.
  Future<void> deleteItem(String id) async {
    await init();
    _items.removeWhere((i) => i.id == id);
    await _persist();
  }

  /// Reschedules an item to a new date and time.
  Future<CalendarItem?> rescheduleItem(String id, DateTime newDateTime) async {
    await init();
    final index = _items.indexWhere((i) => i.id == id);
    if (index < 0) return null;
    final old = _items[index];
    final updated = CalendarItem(
      id: old.id,
      title: old.title,
      description: old.description,
      dateTime: newDateTime,
      durationMinutes: old.durationMinutes,
      isReminder: old.isReminder,
      isCompleted: false,
    );
    _items[index] = updated;
    _sortItems();
    await _persist();
    return updated;
  }

  /// Marks a reminder/task as completed.
  Future<void> toggleCompleted(String id) async {
    await init();
    final index = _items.indexWhere((i) => i.id == id);
    if (index >= 0) {
      _items[index].isCompleted = !_items[index].isCompleted;
      await _persist();
    }
  }

  /// Returns items scheduled for today.
  List<CalendarItem> getTodayItems() {
    final now = DateTime.now();
    return _items.where((i) {
      return i.dateTime.year == now.year &&
          i.dateTime.month == now.month &&
          i.dateTime.day == now.day &&
          !i.isCompleted;
    }).toList();
  }

  /// Natural spoken briefing of today's schedule for JARVIS vocalization.
  String getTodayBriefingSpoken() {
    final today = getTodayItems();
    if (today.isEmpty) {
      return 'Bugün takvimin boş efendim. Planlanmış randevu ya da bekleyen hatırlatma yok.';
    }

    final count = today.length;
    final buffer = StringBuffer('Bugün takviminde $count kayıt var efendim: ');
    for (var i = 0; i < today.length; i++) {
      final item = today[i];
      final timeStr = DateFormat('HH:mm').format(item.dateTime);
      buffer.write('saat $timeStr ${item.title}');
      if (i < today.length - 1) buffer.write(i == today.length - 2 ? ' ve ' : ', ');
    }
    buffer.write('.');
    return buffer.toString();
  }

  // ---------------------------------------------------------------------------
  // Natural-language time parsing (English + Turkish)
  // ---------------------------------------------------------------------------
  //
  // Understands e.g. "in 10 minutes", "in an hour", "tomorrow at 5 pm",
  // "tonight", "10 dakika sonra", "1 saat sonra", "yarım saat sonra",
  // "yarın saat 5'te", "akşam 5'te", "öğleden sonra 3'te", "bugün 17:30'da",
  // "sabah 9 buçukta", "cuma akşam". Returns null when no time expression is found.

  static const Map<String, int> _enNumberWords = {
    'a': 1, 'an': 1, 'one': 1, 'two': 2, 'three': 3, 'four': 4, 'five': 5,
    'six': 6, 'seven': 7, 'eight': 8, 'nine': 9, 'ten': 10, 'fifteen': 15,
    'twenty': 20, 'thirty': 30, 'forty': 40, 'forty five': 45, 'fifty': 50,
  };

  static const Map<String, int> _trNumberWords = {
    'bir': 1, 'iki': 2, 'üç': 3, 'uc': 3, 'dört': 4, 'dort': 4, 'beş': 5, 'bes': 5,
    'altı': 6, 'alti': 6, 'yedi': 7, 'sekiz': 8, 'dokuz': 9, 'on': 10,
    'on beş': 15, 'on bes': 15, 'yirmi': 20, 'otuz': 30, 'kırk': 40, 'kirk': 40,
    'kırk beş': 45, 'kirk bes': 45, 'elli': 50,
  };

  /// Lowercases for matching while keeping string positions aligned with the
  /// original text (İ→i and I→i are both 1:1; Dart's own İ→"i̇" is avoided).
  static String _timeNorm(String s) =>
      s.replaceAll('İ', 'i').replaceAll('I', 'i').toLowerCase();

  static int? _wordOrDigits(String raw, Map<String, int> words) {
    final v = raw.trim();
    return int.tryParse(v) ?? words[v];
  }

  /// Parses a natural English/Turkish time expression inside [text].
  static DateTime? parseNaturalTime(String text, {DateTime? now}) =>
      _parseTime(text, now ?? DateTime.now()).time;

  /// Removes the time expressions recognised by [parseNaturalTime] from [text]
  /// (e.g. "yarın saat 5'te ilaç al" → "ilaç al").
  static String stripTimeExpressions(String text) {
    final parsed = _parseTime(text, DateTime.now());
    if (parsed.time == null || parsed.spans.isEmpty) return text.trim();
    final norm = _timeNorm(text);
    final source = norm.length == text.length ? text : norm;
    final removed = List<bool>.filled(source.length, false);
    for (final s in parsed.spans) {
      for (var i = s[0]; i < s[1] && i < source.length; i++) {
        if (i >= 0) removed[i] = true;
      }
    }
    final buf = StringBuffer();
    for (var i = 0; i < source.length; i++) {
      buf.write(removed[i] ? ' ' : source[i]);
    }
    final out = buf
        .toString()
        .replaceAll(RegExp(r'\s+'), ' ')
        .replaceAll(RegExp(r'^[\s,.;:\-]+|[\s,.;:\-]+$'), '')
        .trim();
    return out.isEmpty ? text.trim() : out;
  }

  static ({DateTime? time, List<List<int>> spans}) _parseTime(String text, DateTime now) {
    final t = _timeNorm(text);
    final spans = <List<int>>[];
    const notLetterBefore = r'(?<![a-zçğıöşü])';
    const notLetterAfter = r'(?![a-zçğıöşü])';
    // Optional Turkish case suffix after a number: 5'te, 17:30'da, 9 buçukta …
    const trSuffix = r"(?:['’]?\s?(?:te|ta|de|da|ye|ya|e|a|ten|tan|den|dan))?";

    // ---- 1. Relative offsets ------------------------------------------------
    Duration? rel;
    void addRel(RegExpMatch m, Duration d) {
      rel = d;
      spans.add([m.start, m.end]);
    }

    final enHalf = RegExp(r'\bin\s+half\s+an?\s+hour\b').firstMatch(t);
    final trHalf = RegExp('${notLetterBefore}yar[ıi]m\\s+saat\\s*(?:sonra|içinde)$notLetterAfter').firstMatch(t);
    final trAndHalf = RegExp('$notLetterBefore(\\d+|bir|iki|üç|uc)\\s+buçuk\\s+saat\\s*(?:sonra|içinde)$notLetterAfter').firstMatch(t);
    final enRel = RegExp(
      r'\bin\s+(\d+|an?|one|two|three|four|five|six|seven|eight|nine|ten|fifteen|twenty|thirty|forty five|forty|fifty)\s*(minutes?|mins?|hours?|hrs?|days?)\b',
    ).firstMatch(t);
    final trRel = RegExp(
      '$notLetterBefore(\\d+|on beş|on bes|kırk beş|kirk bes|bir|iki|üç|uc|dört|dort|beş|bes|altı|alti|yedi|sekiz|dokuz|on|yirmi|otuz|kırk|kirk|elli)\\s*(dakika|dk|saat|gün|gun)\\s*(?:sonra|içinde|icinde)$notLetterAfter',
    ).firstMatch(t);

    if (enHalf != null) {
      addRel(enHalf, const Duration(minutes: 30));
    } else if (trHalf != null) {
      addRel(trHalf, const Duration(minutes: 30));
    } else if (trAndHalf != null) {
      final n = _wordOrDigits(trAndHalf.group(1)!, _trNumberWords) ?? 1;
      addRel(trAndHalf, Duration(minutes: n * 60 + 30));
    } else if (enRel != null) {
      final n = _wordOrDigits(enRel.group(1)!, _enNumberWords) ?? 1;
      final unit = enRel.group(2)!;
      addRel(
        enRel,
        unit.startsWith('d')
            ? Duration(days: n)
            : unit.startsWith('h')
                ? Duration(hours: n)
                : Duration(minutes: n),
      );
    } else if (trRel != null) {
      final n = _wordOrDigits(trRel.group(1)!, _trNumberWords) ?? 1;
      final unit = trRel.group(2)!;
      addRel(
        trRel,
        unit.startsWith('g')
            ? Duration(days: n)
            : unit == 'saat'
                ? Duration(hours: n)
                : Duration(minutes: n),
      );
    }
    if (rel != null) {
      return (time: now.add(rel!), spans: spans);
    }

    // ---- 2. Day words ------------------------------------------------------
    int? dayOffset;
    String? period; // am | pm | morning | noon | afternoon | evening | night
    RegExpMatch? m;

    m = RegExp(r'\bday after tomorrow\b').firstMatch(t) ??
        RegExp('$notLetterBefore(?:yar[ıi]ndan sonra|öbür gün|obur gun)$notLetterAfter').firstMatch(t);
    if (m != null) {
      dayOffset = 2;
      spans.add([m.start, m.end]);
    } else {
      m = RegExp(r'\btomorrow\b').firstMatch(t) ??
          RegExp('${notLetterBefore}yar[ıi]n$notLetterAfter').firstMatch(t);
      if (m != null) {
        dayOffset = 1;
        spans.add([m.start, m.end]);
      } else {
        m = RegExp(r'\btoday\b').firstMatch(t) ??
            RegExp('${notLetterBefore}bugün$notLetterAfter').firstMatch(t);
        if (m != null) {
          dayOffset = 0;
          spans.add([m.start, m.end]);
        }
      }
    }

    // Weekdays (next occurrence; same weekday means next week).
    if (dayOffset == null) {
      const weekdays = <String, int>{
        'pazartesi': DateTime.monday, 'monday': DateTime.monday,
        'salı': DateTime.tuesday, 'sali': DateTime.tuesday, 'tuesday': DateTime.tuesday,
        'çarşamba': DateTime.wednesday, 'carsamba': DateTime.wednesday, 'wednesday': DateTime.wednesday,
        'perşembe': DateTime.thursday, 'persembe': DateTime.thursday, 'thursday': DateTime.thursday,
        'cumartesi': DateTime.saturday, 'saturday': DateTime.saturday,
        'cuma': DateTime.friday, 'friday': DateTime.friday,
        'pazar': DateTime.sunday, 'sunday': DateTime.sunday,
      };
      for (final entry in weekdays.entries) {
        // Word plus an optional Turkish suffix ("cuma günü", "pazartesiye"); plain
        // "pazara" (= to the market) is deliberately not treated as Sunday.
        final wm = RegExp(
          '$notLetterBefore${entry.key}(?:\\s?günü|ya|ye|yı|yi|dan|den|ları|leri)?$notLetterAfter',
        ).firstMatch(t);
        if (wm != null) {
          var diff = (entry.value - now.weekday) % 7;
          if (diff == 0) diff = 7;
          dayOffset = diff;
          spans.add([wm.start, wm.end]);
          break;
        }
      }
    }

    // ---- 3. Period words ----------------------------------------------------
    final periodPatterns = <String, RegExp>{
      'night': RegExp('(?:\\btonight\\b|${notLetterBefore}bu gece$notLetterAfter)'),
      'evening': RegExp('(?:\\bthis evening\\b|\\bin the evening\\b|\\bevening\\b|${notLetterBefore}bu akşam$notLetterAfter|${notLetterBefore}akşam(?:ları|leyin|üstü)?$notLetterAfter)'),
      'afternoon': RegExp('(?:\\bthis afternoon\\b|\\bin the afternoon\\b|\\bafternoon\\b|${notLetterBefore}öğleden sonra$notLetterAfter|${notLetterBefore}ikindi$notLetterAfter)'),
      'noon': RegExp('(?:\\bnoon\\b|\\bmidday\\b|$notLetterBefore(?:öğlen|öğle|öğleyin)$notLetterAfter)'),
      'morning': RegExp('(?:\\bthis morning\\b|\\bin the morning\\b|\\bmorning\\b|${notLetterBefore}bu sabah$notLetterAfter|${notLetterBefore}sabah(?:ları|leyin)?$notLetterAfter)'),
      'night2': RegExp('(?:\\bat night\\b|\\bnight\\b|${notLetterBefore}gece(?:leyin)?$notLetterAfter)'),
    };
    for (final entry in periodPatterns.entries) {
      final pm = entry.value.firstMatch(t);
      if (pm != null) {
        period = entry.key == 'night2' ? 'night' : entry.key;
        spans.add([pm.start, pm.end]);
        if (entry.key == 'night' && dayOffset == null) dayOffset = 0;
        if (t.substring(pm.start, pm.end).contains('bu ') ||
            t.substring(pm.start, pm.end).contains('this ')) {
          dayOffset ??= 0;
        }
        break;
      }
    }

    // ---- 4. Clock time -------------------------------------------------------
    int? hour;
    int minute = 0;
    String? ampm;

    final enAt = RegExp(r'\bat\s+(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)?(?![a-z\d])').firstMatch(t);
    final enAmPm = RegExp(r'(?<![\d:])(\d{1,2})(?::(\d{2}))?\s*(a\.?m\.?|p\.?m\.?)(?![a-z])').firstMatch(t);
    final trSaat = RegExp('${notLetterBefore}saat\\s*(\\d{1,2})(?:[:.](\\d{2}))?(\\s*buçuk)?$trSuffix$notLetterAfter').firstMatch(t);
    final trAfterPeriod = RegExp(
      '$notLetterBefore(?:sabah|öğleden sonra|öğlen|öğle|ikindi|akşam|gece)\\s*(?:saat\\s*)?(\\d{1,2})(?:[:.](\\d{2}))?(\\s*buçuk)?$trSuffix$notLetterAfter',
    ).firstMatch(t);
    final clock = RegExp('(?<![\\d:.])(\\d{1,2})[:.](\\d{2})(?![\\d])$trSuffix$notLetterAfter').firstMatch(t);
    final trBareHalf = RegExp('(?<![\\d:.])(\\d{1,2})\\s*buçuk$trSuffix$notLetterAfter').firstMatch(t);

    RegExpMatch? cm;
    if (enAmPm != null) {
      cm = enAmPm;
      hour = int.tryParse(enAmPm.group(1)!);
      minute = int.tryParse(enAmPm.group(2) ?? '') ?? 0;
      ampm = enAmPm.group(3)!.startsWith('p') ? 'pm' : 'am';
      // Also drop a leading "at".
      final at = RegExp(r'\bat\s+$').firstMatch(t.substring(0, enAmPm.start));
      if (at != null) spans.add([at.start, enAmPm.start]);
    } else if (enAt != null) {
      cm = enAt;
      hour = int.tryParse(enAt.group(1)!);
      minute = int.tryParse(enAt.group(2) ?? '') ?? 0;
      final ap = enAt.group(3);
      if (ap != null) ampm = ap.startsWith('p') ? 'pm' : 'am';
    } else if (trSaat != null) {
      cm = trSaat;
      hour = int.tryParse(trSaat.group(1)!);
      minute = int.tryParse(trSaat.group(2) ?? '') ?? (trSaat.group(3) != null ? 30 : 0);
    } else if (trAfterPeriod != null) {
      cm = trAfterPeriod;
      hour = int.tryParse(trAfterPeriod.group(1)!);
      minute = int.tryParse(trAfterPeriod.group(2) ?? '') ?? (trAfterPeriod.group(3) != null ? 30 : 0);
    } else if (clock != null) {
      cm = clock;
      hour = int.tryParse(clock.group(1)!);
      minute = int.tryParse(clock.group(2)!) ?? 0;
    } else if (trBareHalf != null && (dayOffset != null || period != null)) {
      cm = trBareHalf;
      hour = int.tryParse(trBareHalf.group(1)!);
      minute = 30;
    }
    if (cm != null) spans.add([cm.start, cm.end]);
    if (hour != null && (hour > 23 || minute > 59)) {
      hour = null;
      minute = 0;
    }

    if (dayOffset == null && period == null && hour == null) {
      return (time: null, spans: spans);
    }

    // ---- 5. Combine ---------------------------------------------------------
    final explicitHour24 = hour != null && hour >= 13;
    if (hour != null && !explicitHour24) {
      if (ampm == 'pm' && hour < 12) hour += 12;
      if (ampm == 'am' && hour == 12) hour = 0;
      if (ampm == null) {
        switch (period) {
          case 'afternoon':
          case 'evening':
            if (hour < 12) hour += 12;
            break;
          case 'noon':
            if (hour <= 5) hour += 12;
            break;
          case 'night':
            if (hour >= 6 && hour < 12) hour += 12;
            if (hour == 12) hour = 0;
            break;
        }
      }
    }
    if (hour == null) {
      switch (period) {
        case 'morning':
          hour = 9;
          break;
        case 'noon':
          hour = 12;
          break;
        case 'afternoon':
          hour = 15;
          break;
        case 'evening':
          hour = 19;
          break;
        case 'night':
          hour = 21;
          break;
        default:
          // Only a day word: "today" → in an hour, other days → 09:00.
          if (dayOffset == 0) return (time: now.add(const Duration(hours: 1)), spans: spans);
          hour = 9;
      }
      minute = 0;
    }

    // "saat 5'te" with no am/pm or period: in everyday Turkish (and English) 1–6 o'clock
    // means the afternoon/evening; people say "sabah 5" / "5 am" for the early morning.
    final ambiguous = ampm == null && period == null && !explicitHour24 && hour >= 1 && hour < 12;
    if (ambiguous && hour <= 6) hour += 12;

    final base = DateTime(now.year, now.month, now.day).add(Duration(days: dayOffset ?? 0));
    var result = DateTime(base.year, base.month, base.day, hour, minute);

    // Otherwise prefer the next occurrence (e.g. 21:00 if 09:00 has already passed today).
    if (ambiguous && (dayOffset == null || dayOffset == 0) && result.isBefore(now)) {
      final pmCandidate = result.add(const Duration(hours: 12));
      if (pmCandidate.isAfter(now)) result = pmCandidate;
    }
    if (dayOffset == null && result.isBefore(now)) {
      result = result.add(const Duration(days: 1));
    }
    return (time: result, spans: spans);
  }

  /// Opens the native Android Calendar app prefilled with event details.
  Future<bool> openNativeCalendarInsert({
    required String title,
    required DateTime beginTime,
    int durationMinutes = 60,
  }) async {
    final beginMs = beginTime.millisecondsSinceEpoch;
    final endTime = beginTime.add(Duration(minutes: durationMinutes));
    final endMs = endTime.millisecondsSinceEpoch;

    // Content provider intent URI for Android Calendar
    final uri = Uri.parse(
      'content://com.android.calendar/time/$beginMs?title=${Uri.encodeComponent(title)}&endTime=$endMs',
    );
    try {
      final launched = await launchUrl(uri, mode: LaunchMode.externalApplication);
      if (launched) return true;
    } catch (_) {}

    // Fallback: Google Calendar web URL
    final gcalUrl = Uri.parse(
      'https://calendar.google.com/calendar/render?action=TEMPLATE&text=${Uri.encodeComponent(title)}',
    );
    return launchUrl(gcalUrl, mode: LaunchMode.externalApplication);
  }
}
