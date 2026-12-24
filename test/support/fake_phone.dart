// A phone for the tests: it keeps what Nafas asked of it (notifications, the widget's card, the icon's
// shortcuts) and lets a test tap from outside (the widget, a shortcut, a notification).
import 'dart:async';

import 'package:flutter/services.dart' show PlatformException;
import 'package:nafas/data/phone.dart';

class FakePhone implements Phone {
  FakePhone({this.allowed = true, this.answer = true, this.canPin = true, this.launchTo, Set<String>? failing})
    : failing = failing ?? {};

  /// Notifications are allowed for Nafas.
  bool allowed;

  /// What the person answers to the phone's own question.
  bool answer;
  bool canPin;

  /// Where the tap that started the app asked to go.
  String? launchTo;

  /// The calls that fail, as a phone may: 'schedule', 'widget', 'shortcuts'.
  final Set<String> failing;

  final _opens = StreamController<String>.broadcast();
  var scheduled = <Notice>[];
  var scheduleCalls = 0, asks = 0, settingsOpened = 0, pins = 0, launches = 0;
  String? channel, channelNote;
  final cards = <String>[];
  List<IconShortcut>? shortcuts;

  /// A tap from outside, asking for [to].
  void emit(String to) => _opens.add(to);

  void _fail(String call) {
    if (failing.contains(call)) throw PlatformException(code: 'failed', message: '$call failed');
  }

  @override
  Future<String?> launch() async {
    launches++;
    final to = launchTo;
    launchTo = null;
    return to;
  }

  @override
  Stream<String> get opens => _opens.stream;

  @override
  Future<bool> notificationsAllowed() async => allowed;

  @override
  Future<bool> askNotifications() async {
    asks++;
    return allowed = answer;
  }

  @override
  Future<void> schedule(List<Notice> notices, {required String channel, required String channelNote}) async {
    _fail('schedule');
    scheduleCalls++;
    scheduled = List.of(notices);
    this.channel = channel;
    this.channelNote = channelNote;
  }

  @override
  Future<void> openNotificationSettings() async => settingsOpened++;

  @override
  Future<void> saveWidget(String card) async {
    _fail('widget');
    cards.add(card);
  }

  @override
  Future<bool> canPinWidget() async => canPin;

  @override
  Future<void> pinWidget() async => pins++;

  @override
  Future<void> setShortcuts(List<IconShortcut> list) async {
    _fail('shortcuts');
    shortcuts = List.of(list);
  }
}
