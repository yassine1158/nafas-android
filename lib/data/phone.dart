/// What Nafas asks of the phone outside its own screen: notifications, the home screen widget, the icon's
/// shortcuts, and where a tap from outside (the widget, a shortcut, a notification) asks to go. On Android
/// it is AndroidPhone (lib/data/android_phone.dart); tests give their own.
library;

import 'package:flutter/widgets.dart';

/// A notification to show at [at] (ms).
@immutable
class Notice {
  const Notice({required this.id, required this.at, required this.title, required this.body, required this.to});

  final int id, at;
  final String title, body;

  /// What a tap opens: 'pledge' (the promise on Today), 'health' or 'money'.
  final String to;

  @override
  bool operator ==(Object other) =>
      other is Notice &&
      other.id == id &&
      other.at == at &&
      other.title == title &&
      other.body == body &&
      other.to == to;

  @override
  int get hashCode => Object.hash(id, at, title, body, to);

  @override
  String toString() => 'Notice($id, ${DateTime.fromMillisecondsSinceEpoch(at)}, $title, $body, $to)';
}

/// A shortcut on the app's icon: 'sos' or 'pledge', with its words.
@immutable
class IconShortcut {
  const IconShortcut(this.id, this.label);

  final String id, label;

  @override
  bool operator ==(Object other) => other is IconShortcut && other.id == id && other.label == label;

  @override
  int get hashCode => Object.hash(id, label);

  @override
  String toString() => 'IconShortcut($id, $label)';
}

abstract class Phone {
  /// Where the tap that started the app asked to go ('sos', 'pledge', 'home', 'health' or 'money'), once;
  /// null when it was not such a tap, and after the first call.
  Future<String?> launch();

  /// Where each later tap from outside asks to go, while the app runs.
  Stream<String> get opens;

  /// Nafas may show notifications.
  Future<bool> notificationsAllowed();

  /// Asks the person, when the phone has a question for it (Android 13 on); true when allowed.
  Future<bool> askNotifications();

  /// Replaces the notifications to come with [notices], on the channel named [channel] ([channelNote] says
  /// what it is for).
  Future<void> schedule(List<Notice> notices, {required String channel, required String channelNote});

  /// The phone's page of Nafas's notifications.
  Future<void> openNotificationSettings();

  /// Keeps [card] (lib/data/widget_card.dart, as JSON) for the home screen widget and redraws it.
  Future<void> saveWidget(String card);

  /// The home screen can take the widget from the app.
  Future<bool> canPinWidget();

  /// Asks the home screen to add the widget.
  Future<void> pinWidget();

  /// Replaces the icon's shortcuts.
  Future<void> setShortcuts(List<IconShortcut> shortcuts);
}

/// The phone, for the pages that ask it something (the reminders' switch, the widget button).
class PhoneScope extends InheritedWidget {
  const PhoneScope({super.key, required this.phone, required super.child});

  final Phone phone;

  static Phone? maybeOf(BuildContext context) => context.getInheritedWidgetOfExactType<PhoneScope>()?.phone;

  @override
  bool updateShouldNotify(PhoneScope oldWidget) => phone != oldWidget.phone;
}
