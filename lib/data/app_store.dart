/// The app's state: the person's profile and what happened since they quit, saved under
/// 'nafas.v1' in the web app's exact JSON (its store.js), and the app's language.
library;

import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/core.dart';
import '../core/model.dart';
import '../core/reminders.dart';
import 'local_store.dart';

class AppStore extends ChangeNotifier {
  /// Loads the saved state from [store]. [deviceLangs] are the phone's languages (BCP 47);
  /// [clock] gives the time in ms (tests).
  AppStore(this._store, {required this._deviceLangs, this._clock}) {
    _load();
  }

  static const key = 'nafas.v1';

  /// The games' best scores, kept apart from the state (move.js BEST).
  static const gamesKey = 'nafas.games';

  /// The reminder settings (lib/core/reminders.dart), apart from the profile so that nafas.v1 stays as it was.
  static const remindersKey = 'nafas.reminders';

  final LocalStore _store;
  final List<String> _deviceLangs;
  final int Function()? _clock;

  Profile? _profile;
  final List<Event> _events = [];

  /// The language picked before there is a profile (on the intro), or kept after a reset.
  String? _pickedLang;

  /// Null until onboarding is done (or after a reset).
  Profile? get profile => _profile;

  /// Oldest first, as added. Change them through addEvent and removeEvent.
  List<Event> get events => UnmodifiableListView(_events);

  /// How many workouts were done (move.js moves).
  int get workouts => _events.where((e) => e.type == 'move').length;

  /// The best score of each game (move.js bests): only the games', and only counts (finite numbers from
  /// 0); anything else saved, or what cannot be read, is no best.
  Map<String, num> get bests {
    Object? raw;
    try {
      raw = jsonDecode(_store.getItem(gamesKey) ?? 'null');
    } on FormatException {
      raw = null;
    }
    return {
      if (raw is Map)
        for (final g in games)
          if (raw[g] case final num n when n.isFinite && n >= 0) g: n,
    };
  }

  /// Keeps [score] as the best of [game] when it beats the one saved (move.js setBest); the other bests
  /// are written back with it.
  Future<void> setBest(String game, num score) async {
    final b = bests;
    final old = b[game];
    if (old != null && old >= score) return;
    b[game] = score;
    final write = _store.setItem(gamesKey, jsonEncode(b));
    notifyListeners();
    try {
      await write;
    } on FileSystemException catch (e) {
      debugPrint('Nafas could not save: $e');
    }
  }

  /// Whether to remind, and when: as saved, each field that cannot be read at its default.
  ReminderPrefs get reminders {
    try {
      return ReminderPrefs.fromJson(jsonDecode(_store.getItem(remindersKey) ?? 'null'));
    } on FormatException {
      return const ReminderPrefs();
    }
  }

  /// Saves the reminder settings and tells listeners (the reminders on the phone follow).
  Future<void> setReminders(ReminderPrefs r) async {
    final write = _store.setItem(remindersKey, jsonEncode(r.toJson()));
    notifyListeners();
    try {
      await write;
    } on FileSystemException catch (e) {
      debugPrint('Nafas could not save: $e');
    }
  }

  /// The language chosen in the settings (or on the intro), else the phone's.
  String get lang => _profile?.lang ?? _pickedLang ?? detectLang(_deviceLangs);

  /// The phone's languages (BCP 47), best first.
  List<String> get deviceLangs => _deviceLangs;

  /// Changes the app's language to [code] (one of core's langs; others are ignored). With a profile
  /// it is saved in it; before onboarding it is kept in memory until the profile is made.
  Future<void> pickLang(String code) async {
    if (!langs.contains(code)) return;
    final p = _profile;
    if (p != null) return setProfile(p.copyWith(lang: () => code));
    _pickedLang = code;
    notifyListeners();
  }

  int now() => _clock?.call() ?? DateTime.now().millisecondsSinceEpoch;

  /// As the web app loaded: a profile that fails the checks is left out (its events stay),
  /// bad events are left out. Loading never writes: what is stored stays until the next change.
  void _load() {
    Object? raw;
    try {
      raw = jsonDecode(_store.getItem(key) ?? 'null');
    } on FormatException {
      raw = null;
    }
    if (raw is! Map) return;
    final p = raw['profile'];
    if (p is Map && validateProfile(p).isEmpty) _profile = cleanProfile(p.cast<String, Object?>(), now: now());
    final e = raw['events'];
    if (e is List) _events.addAll(e.map(cleanEvent).whereType<Event>());
  }

  /// Writes the state. When it cannot be written the app goes on with it in memory, as the web app did.
  Future<void> save() async {
    try {
      await _store.setItem(
        key,
        jsonEncode({
          'profile': _profile?.toJson(),
          'events': [for (final e in _events) e.toJson()],
        }),
      );
    } on FileSystemException catch (e) {
      debugPrint('Nafas could not save: $e');
    }
  }

  /// Sets the profile, dated now (the web app dated every change of it).
  Future<void> setProfile(Profile p) {
    _profile = p.copyWith(updatedAt: now());
    notifyListeners();
    return save();
  }

  Future<void> addEvent(Event e) {
    _events.add(e);
    notifyListeners();
    return save();
  }

  /// Adds what happens now: a craving beaten, a slip, the daily promise... (base.js addEvent). It is
  /// there at once, as in the web app, and saved on the way.
  Event record(String type, {int? count, String? trigger, String? kind}) {
    final e = Event(id: uid(), type: type, at: now(), count: count, trigger: trigger, kind: kind);
    addEvent(e);
    return e;
  }

  /// Notes what set off the event [id] (the trigger window after a craving beaten); an event removed
  /// meanwhile is left alone.
  Future<void> setTrigger(String id, String trigger) {
    final i = _events.indexWhere((e) => e.id == id);
    if (i < 0) return Future.value();
    final e = _events[i];
    _events[i] = Event(id: e.id, type: e.type, at: e.at, count: e.count, trigger: trigger, kind: e.kind);
    notifyListeners();
    return save();
  }

  /// Starts the counter again from now (base.js restart): a restart event, the quit time now, and what
  /// is reached from then on celebrated again.
  /// Both change at once (one save), so nothing in between sees the restart with the old quit time.
  Future<void> restart() {
    final at = now();
    _events.add(Event(id: uid(), type: 'restart', at: at));
    final p = _profile!.copyWith(quitAt: at);
    return setProfile(p.copyWith(seen: unlocked(computeStats(p, _events, at))));
  }

  /// Removes the event [id] and gives it back (to undo), or null when there is none.
  Future<Event?> removeEvent(String id) async {
    final i = _events.indexWhere((e) => e.id == id);
    if (i < 0) return null;
    final e = _events.removeAt(i);
    notifyListeners();
    await save();
    return e;
  }

  /// Gives back an event removed with [removeEvent] (the journal's Undo): as the web app, it goes at the end
  /// and then every event is put in time order, those at the same time keeping their order.
  Future<void> putBack(Event e) {
    _events.add(e);
    final order = [for (var i = 0; i < _events.length; i++) (i, _events[i])]
      ..sort((a, b) => a.$2.at != b.$2.at ? a.$2.at.compareTo(b.$2.at) : a.$1.compareTo(b.$1));
    _events
      ..clear()
      ..addAll([for (final (_, e) in order) e]);
    notifyListeners();
    return save();
  }

  /// The backup the settings copy (me.js export): the profile and the events as the web app wrote them,
  /// which parseImport reads back.
  String backup() => jsonEncode({
    'app': 'nafas',
    'version': 1,
    'profile': _profile?.toJson(),
    'events': [for (final e in _events) e.toJson()],
  });

  /// Puts a backup read by parseImport in place of the profile and the events (me.js import): the
  /// profile dated now, in its own language or else the app's.
  Future<void> restore(Profile p, List<Event> events) {
    final keep = lang;
    _profile = p.copyWith(lang: () => p.lang ?? keep, updatedAt: now());
    _events
      ..clear()
      ..addAll(events);
    notifyListeners();
    return save();
  }

  /// Forgets the profile, the events and the reminder settings. Other saved things (games, community) stay,
  /// as in the web app.
  Future<void> reset() async {
    _pickedLang = lang; // the intro that follows stays in the app's language
    _profile = null;
    _events.clear();
    notifyListeners();
    try {
      await _store.removeItem(key);
      await _store.removeItem(remindersKey);
    } on FileSystemException catch (e) {
      debugPrint('Nafas could not save: $e');
    }
  }
}
