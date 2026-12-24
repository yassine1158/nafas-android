/// The Android phone: the reminders through flutter_local_notifications, and the home screen widget, the icon's
/// shortcuts and what a tap from outside opened through the app's own channel to MainActivity.
library;

import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

import 'phone.dart';

class AndroidPhone implements Phone {
  AndroidPhone._(this._notes);

  /// MainActivity: `take` (what a tap on the widget or a shortcut asked, once), `widget`, `canPin`, `pin` and
  /// `shortcuts`; it calls `open` when such a tap comes while the app runs.
  static const _app = MethodChannel('nafas/app');
  static const _channelId = 'reminders';

  /// The app's blue, for the notification's icon and name.
  static const _blue = Color(0xFF1846D1);

  /// A notice due sooner is left out: the phone could show it late, after the moment it speaks of.
  static const _soonest = 60000;

  final FlutterLocalNotificationsPlugin _notes;
  final _opens = StreamController<String>.broadcast();
  var _launched = false;

  /// A notification tapped before the app could open it: the launch hands it over.
  String? _early;

  /// Starts the notifications. A phone where that fails still runs the app, without them.
  static Future<AndroidPhone> start() async {
    final phone = AndroidPhone._(FlutterLocalNotificationsPlugin());
    try {
      await phone._notes.initialize(
        settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_nafas')),
        onDidReceiveNotificationResponse: phone._tapped,
      );
    } catch (e) {
      debugPrint('Nafas could not start its notifications: $e');
    }
    _app.setMethodCallHandler(phone._called);
    return phone;
  }

  AndroidFlutterLocalNotificationsPlugin? get _android =>
      _notes.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();

  void _tapped(NotificationResponse r) {
    final to = r.payload;
    if (to == null || to.isEmpty) return;
    if (_launched) {
      _opens.add(to);
    } else {
      _early = to;
    }
  }

  Future<void> _called(MethodCall call) async {
    // Before the launch, the launch takes it.
    if (call.method != 'open' || !_launched) return;
    if (await _take() case final to?) _opens.add(to);
  }

  Future<String?> _take() async {
    try {
      return await _app.invokeMethod<String>('take');
    } catch (e) {
      debugPrint('Nafas could not ask what the tap was for: $e');
      return null;
    }
  }

  @override
  Future<String?> launch() async {
    if (_launched) return null;
    _launched = true;
    String? to;
    try {
      final details = await _notes.getNotificationAppLaunchDetails();
      if (details != null && details.didNotificationLaunchApp) to = details.notificationResponse?.payload;
    } catch (e) {
      debugPrint('Nafas could not ask how it was started: $e');
    }
    if (to == null || to.isEmpty) to = _early;
    _early = null;
    return to ?? await _take();
  }

  @override
  Stream<String> get opens => _opens.stream;

  @override
  Future<bool> notificationsAllowed() async {
    final android = _android;
    if (android == null || await android.areNotificationsEnabled() != true) return false;
    // The person can also turn off the reminders alone, in the phone's settings.
    final channels = await android.getNotificationChannels() ?? const [];
    return !channels.any((c) => c.id == _channelId && c.importance == Importance.none);
  }

  @override
  Future<bool> askNotifications() async => await _android?.requestNotificationsPermission() ?? false;

  @override
  Future<void> schedule(List<Notice> notices, {required String channel, required String channelNote}) async {
    final android = _android;
    // Made again, the channel takes the app's language; the person's settings for it stay.
    await android?.createNotificationChannel(AndroidNotificationChannel(_channelId, channel, description: channelNote));
    // Also takes away the ones shown: the app, now open, tells what they told.
    await _notes.cancelAll();
    // Android 8 to 11 set an exact time without asking; on later phones the time comes within the hour, as
    // Nafas asks for no exact alarms (Google Play keeps those for alarm clocks and calendars).
    final exact = await android?.canScheduleExactNotifications() ?? false;
    final now = DateTime.now().millisecondsSinceEpoch;
    Object? failed;
    for (final n in notices) {
      if (n.at < now + _soonest) continue;
      try {
        await _notes.zonedSchedule(
          id: n.id,
          scheduledDate: tz.TZDateTime.fromMillisecondsSinceEpoch(tz.UTC, n.at),
          notificationDetails: NotificationDetails(
            android: AndroidNotificationDetails(
              _channelId,
              channel,
              channelDescription: channelNote,
              color: _blue,
              styleInformation: BigTextStyleInformation(n.body),
            ),
          ),
          androidScheduleMode: exact
              ? AndroidScheduleMode.exactAllowWhileIdle
              : AndroidScheduleMode.inexactAllowWhileIdle,
          title: n.title,
          body: n.body,
          payload: n.to,
        );
      } catch (e) {
        // One that fails leaves the others; the call fails after them, so that the next sync tries again.
        debugPrint('Nafas could not set reminder ${n.id}: $e');
        failed ??= e;
      }
    }
    if (failed != null) throw failed;
  }

  @override
  Future<void> openNotificationSettings() async => _android?.openAppNotificationSettings();

  @override
  Future<void> saveWidget(String card) => _app.invokeMethod<void>('widget', card);

  @override
  Future<bool> canPinWidget() async => await _app.invokeMethod<bool>('canPin') ?? false;

  @override
  Future<void> pinWidget() => _app.invokeMethod<void>('pin');

  @override
  Future<void> setShortcuts(List<IconShortcut> shortcuts) => _app.invokeMethod<void>('shortcuts', [
    for (final s in shortcuts) {'id': s.id, 'label': s.label},
  ]);
}
