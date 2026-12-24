/// Keeps what Nafas shows outside its screen in step with the app: the reminders to come, the home screen
/// widget's card and the icon's shortcuts, in the app's language. Each is sent again only when it changed,
/// and a phone that fails one of them does not stop the others.
library;

import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../core/formats.dart';
import '../core/model.dart';
import '../core/reminders.dart';
import '../i18n/i18n.dart';
import 'app_store.dart';
import 'phone.dart';
import 'widget_card.dart';

/// The notifications for [plan], in [lang].
List<Notice> noticesFor(List<Reminder> plan, Profile p, I18n i18n, Formats f, String lang) {
  String t(String key, [Map<String, Object?>? vars]) => i18n.t(lang, key, vars);
  return [
    for (final r in plan)
      switch (r.kind) {
        ReminderKind.pledge => Notice(
          id: r.id,
          at: r.at,
          title: t('pledge.title'),
          body: t('rem.p.${r.key}', {
            if (r.days case final d?) 'days': '${f.fmtInt(d, lang)} ${i18n.dayWord(lang, d)}',
          }),
          to: 'pledge',
        ),
        ReminderKind.step => Notice(
          id: r.id,
          at: r.at,
          title: t('rem.step', {'time': t('ms.${r.key}')}),
          body: t('ms.${r.key}.t'),
          to: 'health',
        ),
        ReminderKind.goal => Notice(
          id: r.id,
          at: r.at,
          title: t('rem.goal', {'name': p.goal?.name ?? ''}),
          body: t('rem.goal.b'),
          to: 'money',
        ),
      },
  ];
}

/// A reminder due sooner than this is left out: the phone would show it late, or refuse a time gone by.
const _soonest = 60000;

class OutsideSync with WidgetsBindingObserver {
  OutsideSync({required this.store, required this.phone, required this.i18n, required this.formats});

  final AppStore store;
  final Phone phone;
  final I18n i18n;
  final Formats formats;

  Timer? _soon;
  Future<void>? _running;
  var _again = false, _done = false;

  // What the phone has: null until sent.
  List<Notice>? _notices;
  (String, String)? _channel;
  String? _card;
  List<IconShortcut>? _shortcuts;

  /// Syncs now, 300 ms after the app's state changes (more changes in between wait with it), and each time
  /// the person comes back to the app.
  void start() {
    store.addListener(_changed);
    WidgetsBinding.instance.addObserver(this);
    unawaited(sync());
  }

  void _changed() {
    _soon?.cancel();
    _soon = Timer(const Duration(milliseconds: 300), () => unawaited(sync()));
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) unawaited(sync());
  }

  /// Sends what changed. A call while one runs makes it run once more, with what is true then.
  Future<void> sync() {
    if (_running case final r?) {
      _again = true;
      return r;
    }
    return _running = _loop().whenComplete(() => _running = null);
  }

  Future<void> _loop() async {
    do {
      _again = false;
      await _once();
    } while (_again && !_done);
  }

  Future<void> _once() async {
    final now = store.now(), p = store.profile, lang = store.lang;
    String t(String key) => i18n.t(lang, key);

    final plan = planReminders(p, store.events, now, store.reminders);
    final notices = p == null
        ? const <Notice>[]
        : [
            for (final n in noticesFor(plan, p, i18n, formats, lang))
              if (n.at >= now + _soonest) n,
          ];
    final channel = (t('rem.t'), t('rem.ch'));
    if (!listEquals(notices, _notices) || channel != _channel) {
      await _try('schedule', () async {
        await phone.schedule(notices, channel: channel.$1, channelNote: channel.$2);
        _notices = notices;
        _channel = channel;
      });
    }

    final card = jsonEncode(
      widgetCard(profile: p, events: store.events, now: now, i18n: i18n, formats: formats, lang: lang),
    );
    if (card != _card) {
      await _try('widget', () async {
        await phone.saveWidget(card);
        _card = card;
      });
    }

    final shortcuts = p == null
        ? const <IconShortcut>[]
        : [IconShortcut('sos', t('home.sos')), IconShortcut('pledge', t('pledge.title'))];
    if (!listEquals(shortcuts, _shortcuts)) {
      await _try('shortcuts', () async {
        await phone.setShortcuts(shortcuts);
        _shortcuts = shortcuts;
      });
    }
  }

  /// A phone can refuse (too many shortcut changes, a home screen without widgets): the app goes on, and the
  /// next sync tries again.
  Future<void> _try(String what, Future<void> Function() send) async {
    try {
      await send();
    } catch (e) {
      debugPrint('Nafas could not update the $what: $e');
    }
  }

  void dispose() {
    _done = true;
    _soon?.cancel();
    store.removeListener(_changed);
    WidgetsBinding.instance.removeObserver(this);
  }
}
