// The Android phone: reminders through the notifications plugin (on its channel, as the phone answers it here),
// and the widget, the icon's shortcuts and what a tap from outside opened through the app's own channel.
import 'package:flutter/services.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/data/android_phone.dart';
import 'package:nafas/data/phone.dart';

const notes = MethodChannel('dexterous.com/flutter/local_notifications');
const app = MethodChannel('nafas/app');

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final messenger = TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  /// Every call the app made to the phone, on both channels, in order.
  late List<MethodCall> calls;

  /// What the phone answers, by method; a missing method answers null.
  late Map<String, Object? Function(MethodCall)> answers;

  setUp(() {
    AndroidFlutterLocalNotificationsPlugin.registerWith();
    calls = [];
    answers = {'initialize': (_) => true};
    for (final channel in [notes, app]) {
      messenger.setMockMethodCallHandler(channel, (c) async {
        calls.add(c);
        return answers[c.method]?.call(c);
      });
    }
  });
  tearDown(() {
    for (final channel in [notes, app]) {
      messenger.setMockMethodCallHandler(channel, null);
    }
  });

  List<String> methods() => [for (final c in calls) c.method];
  List<MethodCall> named(String method) => [
    for (final c in calls)
      if (c.method == method) c,
  ];

  /// The phone calls the app, as Android does.
  Future<void> fromPhone(MethodChannel channel, String method, [Object? arguments]) => messenger.handlePlatformMessage(
    channel.name,
    channel.codec.encodeMethodCall(MethodCall(method, arguments)),
    (_) {},
  );

  /// A tap on a notification while the app runs.
  Future<void> tap(int id, String to) => fromPhone(notes, 'didReceiveNotificationResponse', {
    'notificationId': id,
    'payload': to,
    'notificationResponseType': NotificationResponseType.selectedNotification.index,
  });

  final soon = DateTime.now().millisecondsSinceEpoch;
  Notice notice(int id, int inMs, [String to = 'pledge']) =>
      Notice(id: id, at: soon + inMs, title: 'Title $id', body: 'Body $id', to: to);
  const day = 24 * 3600000;

  group('notifications', () {
    test('start with the Nafas icon', () async {
      await AndroidPhone.start();
      expect(named('initialize').single.arguments['defaultIcon'], 'ic_stat_nafas');
    });

    test('a phone that cannot start them still runs the app', () async {
      answers['initialize'] = (_) => throw PlatformException(code: 'INVALID_ICON');
      expect(await AndroidPhone.start(), isA<AndroidPhone>());
    });

    test("schedule names the channel in the app's language, clears what was set, then sets each notice", () async {
      final phone = await AndroidPhone.start();
      calls.clear();
      await phone.schedule([notice(1, day), notice(100, 2 * day, 'health')], channel: 'Rappels', channelNote: 'Note');
      expect(methods(), [
        'createNotificationChannel',
        'cancelAll',
        'canScheduleExactNotifications',
        'zonedSchedule',
        'zonedSchedule',
      ]);
      final channel = named('createNotificationChannel').single.arguments as Map;
      expect([channel['id'], channel['name'], channel['description']], ['reminders', 'Rappels', 'Note']);
      final [first, second] = [for (final c in named('zonedSchedule')) c.arguments as Map];
      expect([first['id'], first['title'], first['body'], first['payload']], [1, 'Title 1', 'Body 1', 'pledge']);
      expect(second['payload'], 'health');
      expect(
        DateTime.parse(first['scheduledDateTimeISO8601'] as String).millisecondsSinceEpoch,
        soon + day,
        reason: 'the very moment the planner chose',
      );
      final p = first['platformSpecifics'] as Map;
      expect([p['channelId'], p['channelName'], p['channelDescription']], ['reminders', 'Rappels', 'Note']);
      expect(p['importance'], Importance.defaultImportance.value);
      expect([p['colorRed'], p['colorGreen'], p['colorBlue']], [0x18, 0x46, 0xD1]);
      expect(p['style'], AndroidNotificationStyle.bigText.index, reason: 'a long body shows whole');
      expect((p['styleInformation'] as Map)['bigText'], 'Body 1');
    });

    test('on time where the phone allows it without asking (Android 8 to 11), else within the hour', () async {
      final phone = await AndroidPhone.start();
      answers['canScheduleExactNotifications'] = (_) => true;
      await phone.schedule([notice(1, day)], channel: 'Reminders', channelNote: '');
      answers['canScheduleExactNotifications'] = (_) => false;
      await phone.schedule([notice(1, day)], channel: 'Reminders', channelNote: '');
      expect(
        [for (final c in named('zonedSchedule')) (c.arguments['platformSpecifics'] as Map)['scheduleMode']],
        ['exactAllowWhileIdle', 'inexactAllowWhileIdle'],
      );
    });

    test('a notice due within the minute is left out', () async {
      final phone = await AndroidPhone.start();
      await phone.schedule([notice(1, 30000), notice(2, 120000)], channel: 'Reminders', channelNote: '');
      expect([for (final c in named('zonedSchedule')) c.arguments['id']], [2]);
    });

    test('one notice that fails does not stop the others, and the call says so', () async {
      final phone = await AndroidPhone.start();
      answers['zonedSchedule'] = (c) => c.arguments['id'] == 2 ? throw PlatformException(code: 'boom') : null;
      await expectLater(
        phone.schedule([notice(1, day), notice(2, 2 * day), notice(3, 3 * day)], channel: 'R', channelNote: ''),
        throwsA(isA<PlatformException>()),
        reason: 'so that the next sync tries again',
      );
      expect([for (final c in named('zonedSchedule')) c.arguments['id']], [1, 2, 3]);
    });

    test('allowed: not when the app is blocked, nor when only the reminders are', () async {
      final phone = await AndroidPhone.start();
      // As the phone describes a channel.
      Map<String, Object?> channel(int importance) => {
        'id': 'reminders',
        'name': 'Reminders',
        'importance': importance,
        'showBadge': true,
        'bypassDnd': false,
        'playSound': true,
        'enableLights': false,
        'enableVibration': true,
        'ledColor': 0,
        'audioAttributesUsage': AudioAttributesUsage.notification.value,
      };
      final cases = [
        (false, <Object?>[], false),
        (true, [channel(Importance.none.value)], false),
        (true, [channel(Importance.defaultImportance.value)], true),
        (true, <Object?>[], true),
      ];
      for (final (enabled, channels, allowed) in cases) {
        answers['areNotificationsEnabled'] = (_) => enabled;
        answers['getNotificationChannels'] = (_) => channels;
        expect(await phone.notificationsAllowed(), allowed, reason: 'enabled $enabled, channels $channels');
      }
    });

    test("the question is the phone's own; its settings page opens from the app", () async {
      final phone = await AndroidPhone.start();
      answers['requestNotificationsPermission'] = (_) => true;
      expect(await phone.askNotifications(), isTrue);
      answers['requestNotificationsPermission'] = (_) => null;
      expect(await phone.askNotifications(), isFalse);
      await phone.openNotificationSettings();
      expect(named('openAppNotificationSettings'), hasLength(1));
    });
  });

  group('what a tap from outside opens', () {
    test('the notification that started the app, once', () async {
      answers['getNotificationAppLaunchDetails'] = (_) => {
        'notificationLaunchedApp': true,
        'notificationResponse': {
          'notificationId': 1,
          'payload': 'pledge',
          'notificationResponseType': NotificationResponseType.selectedNotification.index,
        },
      };
      final phone = await AndroidPhone.start();
      expect(await phone.launch(), 'pledge');
      expect(await phone.launch(), isNull);
    });

    test('else what the widget or a shortcut asked', () async {
      answers['getNotificationAppLaunchDetails'] = (_) => {'notificationLaunchedApp': false};
      answers['take'] = (_) => 'sos';
      final phone = await AndroidPhone.start();
      expect(await phone.launch(), 'sos');
    });

    test('nothing, even when the phone fails to say', () async {
      answers['getNotificationAppLaunchDetails'] = (_) => throw PlatformException(code: 'boom');
      answers['take'] = (_) => throw MissingPluginException();
      final phone = await AndroidPhone.start();
      expect(await phone.launch(), isNull);
    });

    test('a tap while the app runs', () async {
      final phone = await AndroidPhone.start();
      final opened = <String>[];
      phone.opens.listen(opened.add);
      await phone.launch();
      await tap(100, 'health');
      expect(opened, ['health']);
    });

    test('a tap before the app could open it waits for the launch', () async {
      final phone = await AndroidPhone.start();
      final opened = <String>[];
      phone.opens.listen(opened.add);
      await tap(200, 'money');
      expect(opened, isEmpty);
      expect(await phone.launch(), 'money');
      expect(opened, isEmpty, reason: 'once');
    });

    test('the activity says a widget or shortcut was tapped: the app takes it', () async {
      final phone = await AndroidPhone.start();
      final opened = <String>[];
      phone.opens.listen(opened.add);
      await fromPhone(app, 'open');
      expect(named('take'), isEmpty, reason: 'before the launch, the launch takes it');
      await phone.launch();
      answers['take'] = (_) => 'sos';
      await fromPhone(app, 'open');
      await pumpEventQueue();
      expect(opened, ['sos']);
    });
  });

  group('the widget and the shortcuts', () {
    test('go to the activity', () async {
      final phone = await AndroidPhone.start();
      calls.clear();
      await phone.saveWidget('{"v":1}');
      answers['canPin'] = (_) => true;
      expect(await phone.canPinWidget(), isTrue);
      answers['canPin'] = (_) => null;
      expect(await phone.canPinWidget(), isFalse);
      await phone.pinWidget();
      await phone.setShortcuts(const [IconShortcut('sos', 'I want to smoke'), IconShortcut('pledge', 'Promise')]);
      expect(methods(), ['widget', 'canPin', 'canPin', 'pin', 'shortcuts']);
      expect(calls.first.arguments, '{"v":1}');
      expect(calls.last.arguments, [
        {'id': 'sos', 'label': 'I want to smoke'},
        {'id': 'pledge', 'label': 'Promise'},
      ]);
    });

    test('a refusal reaches the caller, which tries again later', () async {
      final phone = await AndroidPhone.start();
      answers['widget'] = (_) => throw MissingPluginException();
      await expectLater(phone.saveWidget('{}'), throwsA(isA<MissingPluginException>()));
    });
  });
}
