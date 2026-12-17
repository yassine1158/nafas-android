/// The app's state: the person's profile and what happened since they quit, saved under
/// 'nafas.v1' in the web app's exact JSON (its store.js), and the app's language.
library;

import 'dart:collection';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../core/core.dart';
import '../core/model.dart';
import 'local_store.dart';

class AppStore extends ChangeNotifier {
  /// Loads the saved state from [store]. [deviceLangs] are the phone's languages (BCP 47);
  /// [clock] gives the time in ms (tests).
  AppStore(this._store, {required this._deviceLangs, this._clock}) {
    _load();
  }

  static const key = 'nafas.v1';

  final LocalStore _store;
  final List<String> _deviceLangs;
  final int Function()? _clock;

  Profile? _profile;
  final List<Event> _events = [];

  /// Null until onboarding is done (or after a reset).
  Profile? get profile => _profile;

  /// Oldest first, as added. Change them through addEvent and removeEvent.
  List<Event> get events => UnmodifiableListView(_events);

  /// The language chosen in the settings, else the phone's.
  String get lang => _profile?.lang ?? detectLang(_deviceLangs);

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
      await _store.setItem(key, jsonEncode({'profile': _profile?.toJson(), 'events': [for (final e in _events) e.toJson()]}));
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

  /// Removes the event [id] and gives it back (to undo), or null when there is none.
  Future<Event?> removeEvent(String id) async {
    final i = _events.indexWhere((e) => e.id == id);
    if (i < 0) return null;
    final e = _events.removeAt(i);
    notifyListeners();
    await save();
    return e;
  }

  /// Forgets the profile and the events. Other saved things (games, community) stay, as in the web app.
  Future<void> reset() async {
    _profile = null;
    _events.clear();
    notifyListeners();
    try {
      await _store.removeItem(key);
    } on FileSystemException catch (e) {
      debugPrint('Nafas could not save: $e');
    }
  }
}
