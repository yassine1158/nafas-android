/// The rules of the two quizzes (js/features/games.js quizStart … quizRight): ten questions drawn from
/// a shuffle, 15 s for each, and only the first answer counts. "What's in a cigarette" (chem) asks where
/// a chemical is also found, among four; "True or false" (tf) asks about a myth.
library;

import 'dart:math' as math;

import 'core.dart';

/// A copy of [list] in a random order (games.js shuffle: Fisher-Yates from the end).
List<T> _shuffled<T>(List<T> list, math.Random random) {
  final a = [...list];
  for (var i = a.length - 1; i > 0; i--) {
    final j = random.nextInt(i + 1);
    final x = a[i];
    a[i] = a[j];
    a[j] = x;
  }
  return a;
}

/// One round of [game] ('chem' or 'tf').
class Quiz {
  Quiz(this.game, {required this._random, required this.best0}) {
    _deck = _shuffled(game == 'chem' ? chems : [for (final (id, _) in myths) id], _random).take(quizLen).toList();
    _prep();
  }

  final String game;

  /// The best score before this round (a new record is one above it).
  final num best0;
  final math.Random _random;
  late final List<String> _deck;

  int _index = 0, _score = 0, _streak = 0;
  String? _answer;
  double _left = quizSec.toDouble();
  List<String> _options = const [];

  /// The questions: chemicals (chem) or myth ids (tf).
  List<String> get deck => _deck;

  /// The question on screen; [deck]'s length once the round is over.
  int get index => _index;
  int get score => _score;

  /// Right answers in a row.
  int get streak => _streak;

  /// What was chosen for this question ('__time' when the time ran out), or null.
  String? get answer => _answer;

  /// Seconds left to answer.
  double get left => _left;

  /// What to choose from: chem, the answer and three others in a random order; tf, 'true' and 'false'.
  List<String> get options => _options;
  bool get finished => _index >= _deck.length;

  bool isRight(String v) =>
      game == 'chem' ? v == _deck[_index] : v == '${myths.firstWhere((m) => m.$1 == _deck[_index]).$2}';

  /// Answers [v] (quizAnswer): a right one scores and adds to the streak, any other breaks it. Only the
  /// first answer to a question counts.
  void choose(String v) {
    if (_answer != null || finished) return;
    _answer = v;
    if (isRight(v)) {
      _score++;
      _streak++;
    } else {
      _streak = 0;
    }
  }

  /// [dt] seconds go by (quizTick); at 0 the time answers, wrong.
  void tick(double dt) {
    if (_answer != null || finished) return;
    _left -= dt;
    if (_left <= 0) choose('__time');
  }

  /// The next question, with its 15 s and options (quizPrep), or the end.
  void next() {
    _index++;
    if (!finished) _prep();
  }

  void _prep() {
    _answer = null;
    _left = quizSec.toDouble();
    if (game == 'chem') {
      final c = _deck[_index];
      _options = _shuffled([c, ..._shuffled(chems.where((x) => x != c).toList(), _random).take(3)], _random);
    } else {
      _options = const ['true', 'false'];
    }
  }
}

/// [s] with its first letter a capital in [lang] (games.js cap, toLocaleUpperCase): in Turkish and
/// Azerbaijani i becomes İ and ı becomes I.
String capFirst(String s, String lang) {
  if (s.isEmpty) return s;
  final first = s[0];
  final turkic = lang == 'tr' || lang == 'az';
  final up = turkic && first == 'i'
      ? 'İ'
      : turkic && first == 'ı'
          ? 'I'
          : first.toUpperCase();
  return up + s.substring(1);
}
