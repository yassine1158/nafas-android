// The quizzes' rules (js/features/games.js quizStart … quizAnswer): 10 questions from a shuffle, 15 s
// each, the chem answer among three others, and only the first answer counts.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:nafas/core/core.dart';
import 'package:nafas/core/quiz.dart';

void main() {
  final mythIds = [for (final (id, _) in myths) id];
  bool truth(String id) => myths.firstWhere((m) => m.$1 == id).$2;
  Quiz quiz(String game, int seed) => Quiz(game, random: math.Random(seed), best0: 0);

  test('a round has 10 different questions', () {
    for (var seed = 1; seed <= 20; seed++) {
      final chem = quiz('chem', seed);
      expect(chem.deck, hasLength(quizLen));
      expect(chem.deck.toSet(), hasLength(quizLen));
      expect(chems, containsAll(chem.deck));
      final tf = quiz('tf', seed);
      expect(tf.deck, hasLength(quizLen));
      expect(tf.deck.toSet(), hasLength(quizLen));
      expect(mythIds, containsAll(tf.deck));
      expect((chem.index, chem.score, chem.streak, chem.answer, chem.left, chem.finished),
          (0, 0, 0, null, 15.0, false));
    }
    // A new shuffle each time, not the first ten in the list.
    expect({for (var seed = 1; seed <= 20; seed++) quiz('chem', seed).deck.join(',')}.length, greaterThan(10));
    expect({for (var seed = 1; seed <= 20; seed++) quiz('tf', seed).deck.first}.length, greaterThan(3));
  });

  test('chem options hold the answer and three others, all different', () {
    final firsts = <String>{};
    for (var seed = 1; seed <= 20; seed++) {
      final q = quiz('chem', seed);
      for (var i = 0; i < quizLen; i++) {
        expect(q.options, hasLength(4));
        expect(q.options.toSet(), hasLength(4));
        expect(q.options, contains(q.deck[q.index]));
        expect(chems, containsAll(q.options));
        firsts.add(q.options.first == q.deck[q.index] ? 'answer' : 'other');
        q
          ..choose(q.deck[q.index])
          ..next();
      }
    }
    expect(firsts, {'answer', 'other'}, reason: 'the answer is not always first');
    final tf = quiz('tf', 4);
    expect(tf.options, ['true', 'false']);
  });

  test('a right answer scores and builds the streak; a wrong one breaks it', () {
    final q = quiz('tf', 3);
    String right() => '${truth(q.deck[q.index])}';
    String wrong() => '${!truth(q.deck[q.index])}';
    expect((q.isRight(right()), q.isRight(wrong())), (true, false));
    q.choose(right());
    expect((q.answer, q.score, q.streak), (right(), 1, 1));
    q
      ..next()
      ..choose(right());
    expect((q.score, q.streak), (2, 2));
    q
      ..next()
      ..choose(wrong());
    expect((q.score, q.streak), (2, 0));
    q
      ..next()
      ..choose(right());
    expect((q.score, q.streak), (3, 1));

    final c = quiz('chem', 3);
    final other = c.options.firstWhere((o) => o != c.deck[0]);
    expect((c.isRight(c.deck[0]), c.isRight(other)), (true, false));
    c.choose(other);
    expect((c.score, c.streak), (0, 0));
  });

  test('time running out answers for you, wrong', () {
    final q = quiz('chem', 5)..tick(14.9);
    expect(q.answer, isNull);
    expect(q.left, closeTo(.1, 1e-9));
    q.tick(.1);
    expect(q.answer, '__time');
    expect(q.isRight('__time'), isFalse);
    expect((q.score, q.streak), (0, 0));
    final t = quiz('tf', 5)..tick(40);
    expect(t.answer, '__time');
  });

  test('only the first answer counts', () {
    final q = quiz('tf', 2);
    final right = '${truth(q.deck[0])}', wrong = '${!truth(q.deck[0])}';
    q
      ..choose(wrong)
      ..choose(right)
      ..tick(20);
    expect((q.answer, q.score, q.streak), (wrong, 0, 0));
  });

  test('next gives 15 s and new options', () {
    final q = quiz('chem', 9)
      ..tick(6)
      ..choose('x');
    expect(q.left, closeTo(9, 1e-9));
    q.next();
    expect((q.index, q.answer, q.left), (1, null, 15.0));
    expect(q.options, contains(q.deck[1]));
    expect(q.options, isNot(contains(q.deck[0])));
    for (var i = 1; i < quizLen; i++) {
      expect(q.finished, isFalse);
      q
        ..choose(q.deck[q.index])
        ..next();
    }
    expect((q.finished, q.index, q.score), (true, quizLen, quizLen - 1));
    final tf = quiz('tf', 9)
      ..choose('true')
      ..next();
    expect(tf.options, ['true', 'false']);
    expect(tf.left, 15.0);
  });

  test("capFirst uses the language's capitals", () {
    expect(capFirst('içinde', 'tr'), 'İçinde');
    expect(capFirst('ılık', 'tr'), 'Ilık');
    expect(capFirst('içinde', 'en'), 'Içinde');
    expect(capFirst('acetone', 'fr'), 'Acetone');
    expect(capFirst('äther', 'de'), 'Äther');
    expect(capFirst('أسيتون', 'ar'), 'أسيتون');
    expect(capFirst('', 'en'), '');
  });
}
