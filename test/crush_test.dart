// The rules of "Save your lungs" (js/features/games.js crushStart … crushTap), without a screen: the world
// on a 360 x 600 stage, stepped and tapped by hand.
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:nafas/ui/crush_world.dart';
import 'package:nafas/ui/intro_art.dart' show lungLobes;

/// A Random that always draws [v], for the tests that need to know the draws.
class Fixed implements math.Random {
  Fixed(this.v);

  final double v;

  @override
  double nextDouble() => v;

  @override
  int nextInt(int max) => (v * max).floor();

  @override
  bool nextBool() => v >= .5;
}

void main() {
  late List<CrushBuzz> buzzes;

  CrushWorld world([math.Random? random]) {
    buzzes = [];
    return CrushWorld(random: random ?? math.Random(7), onBuzz: buzzes.add)
      ..resize(const Size(360, 600))
      ..start(best: 0);
  }

  /// Steps [w] [seconds] on, in frames of 1/20 s.
  void run(CrushWorld w, double seconds) {
    for (var t = 0.0; t < seconds - 1e-9; t += .05) {
      w.step(math.min(.05, seconds - t));
    }
  }

  CrushItem cig(double x, double y, {double v = 0}) => CrushItem(kind: 'cig', x: x, y: y, v: v, length: 70);

  test('the stage sets the lungs, the floor and the cigarettes\' size like the web app', () {
    final w = world();
    // s = min(360 * .84, 600 * .42, 400) / 200; the lungs sit 10 px above the bottom.
    expect(w.lungBox.s, closeTo(1.26, 1e-9));
    expect(w.lungBox.x, closeTo((360 - 200 * 1.26) / 2, 1e-9));
    expect(w.lungBox.y, closeTo(600 - 184 * 1.26 - 10, 1e-9));
    expect(w.floor, closeTo(w.lungBox.y + 58 * 1.26, 1e-9));
    expect(w.cigLength, closeTo(68.4, 1e-9));
    expect((world()..resize(const Size(800, 600))).cigLength, 104);
    expect((world()..resize(const Size(200, 600))).cigLength, 64);
    expect(w.dust, hasLength(22));
  });

  test('a new game: three hearts, level 1, its banner, the best so far', () {
    final w = CrushWorld(random: math.Random(1))
      ..resize(const Size(360, 600))
      ..start(best: 42);
    expect((w.running, w.score, w.crushed, w.hearts, w.level, w.combo), (true, 0, 0, 3, 1, 0));
    expect((w.banner, w.spawnIn, w.elapsed, w.best0), (1.4, .4, 0.0, 42));
    expect(w.items, isEmpty);
  });

  test('the first item comes after 0.4 s', () {
    final w = world();
    run(w, .39);
    expect(w.items, isEmpty);
    run(w, .02);
    expect(w.items, hasLength(1));
    expect(w.items.single.y, lessThan(0), reason: 'it starts above the stage');
  });

  test('a long frame counts at most 0.05 s', () {
    final w = world();
    w.step(1);
    expect(w.elapsed, closeTo(.05, 1e-12));
    w.step(.02);
    expect(w.elapsed, closeTo(.07, 1e-12));
  });

  test('a cigarette that reaches the lungs costs a heart and leaves tar', () {
    final w = world()..spawnIn = 99;
    w.items.add(cig(100, w.floor - 1, v: 100));
    w.step(.05);
    expect(w.items, isEmpty);
    expect(w.hearts, 2);
    expect(w.hit, closeTo(.9, 1e-9));
    expect(w.shake, closeTo(.3, 1e-9));
    expect(buzzes, [CrushBuzz.hurt]);
    expect(w.spots, hasLength(7));
    for (final s in w.spots) {
      expect(lungLobes.contains(Offset(s.x, s.y)), isTrue, reason: 'tar at (${s.x}, ${s.y}) is in a lobe');
      expect(s.r, inInclusiveRange(3, 9));
      expect(s.a, inInclusiveRange(.35, .75));
    }
    expect(w.parts.where((p) => p.smoke), hasLength(greaterThanOrEqualTo(18)), reason: 'a puff of smoke');
  });

  test('a water drop that gets through gives a heart back, never above 3', () {
    final w = world()..spawnIn = 99;
    w.items.add(CrushItem(kind: 'drop', x: 100, y: w.floor, v: 0, length: 70));
    w.step(.02);
    expect(w.hearts, 3);
    expect(w.texts.single.text, '+♥');
    w.hearts = 1;
    w.items.add(CrushItem(kind: 'drop', x: 200, y: w.floor, v: 0, length: 70));
    w.step(.02);
    expect(w.hearts, 2);
    expect(buzzes, isEmpty);
  });

  test('three hearts lost ends the game', () {
    final w = world()..spawnIn = 99;
    w.items.addAll([cig(60, w.floor), cig(160, w.floor), cig(260, w.floor)]);
    w.step(.02);
    expect(w.hearts, 0);
    expect(w.running, isFalse);
    expect(buzzes, [CrushBuzz.hurt, CrushBuzz.hurt, CrushBuzz.hurt, CrushBuzz.over]);
    final at = w.elapsed;
    w.step(.05);
    w.tap(const Offset(100, 100));
    expect((w.elapsed, buzzes.length), (at, 4), reason: 'a world that is over stands still');
  });

  test('a tap crushes the nearest cigarette for a point', () {
    final w = world()..spawnIn = 99;
    final far = cig(100, 100), near = cig(130, 100);
    w.items.addAll([far, near]);
    w.tap(const Offset(120, 100));
    expect(w.items, [far]);
    expect((w.score, w.crushed, w.combo, w.comboTime), (1, 1, 1, 1.5));
    expect(buzzes, [CrushBuzz.crush]);
    expect((w.texts.single.text, w.texts.single.big), ('+1', false));
    // Out of reach: .62 of the cigarette's length.
    w.tap(Offset(100 + 70 * .62 + 1, 100));
    expect(w.items, [far]);
    w.tap(Offset(100 + 70 * .62 - 1, 100));
    expect(w.items, isEmpty);
  });

  test('a pack takes three taps and gives 5 points and 20 cigarettes', () {
    final w = world()..spawnIn = 99;
    final pack = CrushItem(kind: 'pack', x: 100, y: 100, v: 0, length: 70, hp: 3);
    w.items.add(pack);
    w.tap(const Offset(100, 100));
    expect((pack.hp, pack.wobble, w.score), (2, 1.0, 0));
    w.tap(const Offset(100, 100));
    expect((pack.hp, w.score), (1, 0));
    expect(buzzes, [CrushBuzz.crack, CrushBuzz.crack]);
    w.tap(const Offset(100, 100));
    expect(w.items, isEmpty);
    expect((w.score, w.crushed), (5, 20));
    expect(buzzes.last, CrushBuzz.crush);
    expect((w.texts.last.text, w.texts.last.big), ('+5', true));
  });

  test('quick crushes build a combo: 2 points from the 5th, 3 from the 10th', () {
    final w = world()..spawnIn = 99;
    final gains = <int>[];
    for (var k = 0; k < 11; k++) {
      w.items.add(cig(100, 100));
      final before = w.score;
      w.tap(const Offset(100, 100));
      gains.add(w.score - before);
      w.step(.05);
    }
    expect(gains, [1, 1, 1, 1, 2, 2, 2, 2, 2, 3, 3]);
    expect(w.combo, 11);
  });

  test('the combo ends 1.5 s after the last crush', () {
    final w = world()..spawnIn = 99;
    w.items.add(cig(100, 100));
    w.tap(const Offset(100, 100));
    run(w, 1.45);
    expect(w.combo, 1);
    run(w, .1);
    expect((w.combo, w.comboTime), (0, 0.0));
    w.items.add(cig(100, 100));
    w.tap(const Offset(100, 100));
    expect(w.combo, 1, reason: 'a new run of crushes');
  });

  test('every 15 points is a new level, with its banner', () {
    final w = world()..spawnIn = 99;
    run(w, 1.5);
    expect(w.banner, 0);
    w.score = 14;
    w.items.add(cig(100, 100));
    w.tap(const Offset(100, 100));
    expect((w.score, w.level, w.banner), (15, 2, 1.4));
    expect(buzzes, [CrushBuzz.level]);
    w.score = 44;
    w.items.add(cig(100, 100));
    w.tap(const Offset(100, 100));
    expect(w.level, 4);
  });

  test('a tapped water drop is lost and breaks the combo', () {
    final w = world()..spawnIn = 99;
    w
      ..combo = 3
      ..comboTime = 1;
    w.items.add(CrushItem(kind: 'drop', x: 100, y: 100, v: 0, length: 70));
    w.tap(const Offset(110, 120));
    expect(w.items, isEmpty);
    expect((w.combo, w.score), (0, 0));
    expect(buzzes, isEmpty);
    // A drop is only in reach within 30 px.
    w.items.add(CrushItem(kind: 'drop', x: 100, y: 100, v: 0, length: 70));
    w.tap(const Offset(100, 131));
    expect(w.items, hasLength(1));
  });

  test('a miss only puffs', () {
    final w = world()..spawnIn = 99;
    w.tap(const Offset(50, 50));
    expect(w.parts, hasLength(4));
    expect(w.parts.every((p) => p.color == const Color.fromRGBO(255, 255, 255, .5) && !p.smoke), isTrue);
    expect((w.score, w.combo), (0, 0));
    expect(buzzes, isEmpty);
  });

  test('packs come from level 2, and items come faster and fall faster with the level, up to the caps', () {
    // A draw of .2 is between the drop's .12 and the pack's .24.
    final low = world(Fixed(.2))..spawnIn = 0;
    low.step(.01);
    expect(low.items.single.kind, 'cig');
    final two = world(Fixed(.2))
      ..level = 2
      ..spawnIn = 0;
    two.step(.01);
    expect((two.items.single.kind, two.items.single.hp), ('pack', 3));
    final drop = world(Fixed(.05))..spawnIn = 0;
    drop.step(.01);
    expect((drop.items.single.kind, drop.items.single.v), ('drop', 600 * .2));
    // With draws of .5 the random spreads give 1: speed and interval are the rules themselves.
    for (final (level, speed, interval) in [(1, .15, 1.1), (5, .33, .78), (9, .5, .46), (11, .5, .36), (20, .5, .36)]) {
      final w = world(Fixed(.5))
        ..level = level
        ..spawnIn = 0;
      w.step(.01);
      final it = w.items.single;
      expect(it.kind, 'cig');
      expect(it.v, closeTo(600 * speed, 1e-9), reason: 'speed at level $level');
      expect(w.spawnIn, closeTo(interval, 1e-9), reason: 'interval at level $level');
    }
    final pack = world(Fixed(.2))
      ..level = 5
      ..spawnIn = 0;
    pack.step(.01);
    expect(pack.items.single.v, closeTo(600 * .33 * (.85 + .2 * .3) * .62, 1e-9), reason: 'packs fall slower');
  });
}
