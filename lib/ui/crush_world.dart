/// "Save your lungs" without the screen (js/features/games.js crushStart … crushTap): cigarettes fall
/// towards the lungs and a tap crushes them. A pack takes 3 taps, a water drop that gets through gives a
/// heart back, quick crushes in a row build a combo, and every 15 points is a new level. Three cigarettes
/// in, and it is over. Places are in the stage's own pixels, never mirrored.
library;

import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'intro_art.dart' show lungLobes;

/// What the game asks the phone to feel (games.js buzz): a crush and a pack's crack are light, a new level
/// stronger, smoke in the lungs and the end strongest.
enum CrushBuzz { crush, crack, level, hurt, over }

/// A falling cigarette (`cig`), pack (`pack`) or water drop (`drop`), [length] being the cigarette's length
/// the pack's size comes from.
class CrushItem {
  CrushItem({
    required this.kind,
    required this.x,
    required this.y,
    required this.v,
    this.r = 0,
    this.vr = 0,
    required this.length,
    this.hp = 1,
  });

  final String kind;

  /// Where it is, how fast it falls (px/s), its turn and how fast that turns (rad, rad/s), and how much a
  /// tapped pack still shakes (1 to 0).
  double x, y, v, r, vr, length, wobble = 0;

  /// The taps a pack still takes.
  int hp;
}

/// A crumb, a splash or a puff of smoke.
class CrushPart {
  CrushPart({
    required this.x,
    required this.y,
    required this.vx,
    required this.vy,
    required this.life,
    required this.color,
    required this.smoke,
    required this.s,
  });

  double x, y, vx, vy, life;
  final Color color;
  final bool smoke;

  /// Its radius.
  final double s;
}

/// "+1", "+5" or "+♥", rising where it was won.
class CrushText {
  CrushText({required this.x, required this.y, required this.text, required this.color, required this.big});

  double x, y, life = 1;
  final String text;
  final Color color;
  final bool big;
}

/// A spot of tar on the lungs, in the lungs' own 200 x 190 box.
class CrushSpot {
  const CrushSpot({required this.x, required this.y, required this.r, required this.a});

  final double x, y, r, a;
}

/// A speck of dust drifting up the stage, [x] and [y] as parts of its width and height.
class CrushDust {
  CrushDust({required this.x, required this.y, required this.r, required this.v});

  double x, y;
  final double r, v;
}

/// The world of one game: what falls, what was crushed, and the lungs.
class CrushWorld {
  CrushWorld({required this._random, this.onBuzz});

  final math.Random _random;

  /// Called for what the phone should feel; [CrushBuzz.over] once, when the game ends.
  final void Function(CrushBuzz buzz)? onBuzz;

  static const _pointsPerLevel = 15;

  double _w = 0, _h = 0;
  bool running = false;
  int score = 0, crushed = 0, hearts = 3, level = 1, combo = 0;

  /// What is left of the combo's 1.5 s, of the red flash, of the shake and of the level's banner; the
  /// game's time, and the time to the next item.
  double comboTime = 0, hit = 0, shake = 0, banner = 0, elapsed = 0, spawnIn = 0;

  /// The best score before this game.
  num best0 = 0;

  final items = <CrushItem>[];
  final parts = <CrushPart>[];
  final texts = <CrushText>[];
  final spots = <CrushSpot>[];
  final dust = <CrushDust>[];

  Size get size => Size(_w, _h);

  double _rnd(double a, double b) => a + _random.nextDouble() * (b - a);

  /// The stage is now [size]; what is on it keeps its place (crushSize).
  void resize(Size size) {
    _w = size.width;
    _h = size.height;
    if (dust.isEmpty) {
      for (var k = 0; k < 22; k++) {
        dust.add(CrushDust(x: _random.nextDouble(), y: _random.nextDouble(), r: _rnd(.6, 2), v: _rnd(.01, .04)));
      }
    }
  }

  /// A new game against [best] (crushStart).
  void start({required num best}) {
    items.clear();
    parts.clear();
    texts.clear();
    spots.clear();
    running = true;
    score = crushed = combo = 0;
    hearts = 3;
    level = 1;
    elapsed = hit = shake = comboTime = 0;
    spawnIn = .4;
    banner = 1.4;
    best0 = best;
  }

  /// The game stops where it is (crushStop).
  void stop() => running = false;

  /// The lungs' place: their scale [s] (of a 200 px wide drawing) and top left corner.
  ({double s, double x, double y}) get lungBox {
    final s = math.min(math.min(_w * .84, _h * .42), 400) / 200;
    return (s: s, x: (_w - 200 * s) / 2, y: _h - 184 * s - 10);
  }

  /// Where a falling item reaches the lungs.
  double get floor {
    final lb = lungBox;
    return lb.y + 58 * lb.s;
  }

  double get cigLength => math.max(64, math.min(104, _w * .19));

  void _burst(double x, double y, Color color, int n, {bool smoke = false, double speed = 240}) {
    for (var k = 0; k < n; k++) {
      final vx = (_random.nextDouble() - .5) * speed;
      final vy = smoke ? -30 - _random.nextDouble() * 50 : -_random.nextDouble() * speed;
      final life = .45 + _random.nextDouble() * .5;
      final s = smoke ? 5 + _random.nextDouble() * 8 : 2 + _random.nextDouble() * 3.5;
      parts.add(CrushPart(x: x, y: y, vx: vx, vy: vy, life: life, color: color, smoke: smoke, s: s));
    }
  }

  /// Tar that sticks to the lungs each time smoke gets in: up to 7 spots inside the lobes, in 80 tries.
  void _addTar() {
    for (var n = 0, tries = 0; n < 7 && tries < 80; tries++) {
      final x = _rnd(20, 180), y = _rnd(50, 176);
      if (lungLobes.contains(Offset(x, y))) {
        spots.add(CrushSpot(x: x, y: y, r: _rnd(3, 9), a: _rnd(.35, .75)));
        n++;
      }
    }
  }

  void _spawn() {
    final length = cigLength, roll = _random.nextDouble();
    final kind = roll < .12
        ? 'drop'
        : level >= 2 && roll < .24
            ? 'pack'
            : 'cig';
    final base = _h * math.min(.5, .15 + .045 * (level - 1)) * _rnd(.85, 1.15);
    final x = _w * _rnd(.12, .88);
    final r = kind == 'cig' ? _rnd(-.7, .7) : _rnd(-.15, .15);
    final vr = kind == 'cig' ? _rnd(-.8, .8) : 0.0;
    items.add(CrushItem(
      kind: kind,
      x: x,
      y: -length * .6,
      v: switch (kind) { 'drop' => _h * .2, 'pack' => base * .62, _ => base },
      r: r,
      vr: vr,
      length: length,
      hp: kind == 'pack' ? 3 : 1,
    ));
    spawnIn = math.max(.36, 1.1 - .08 * (level - 1)) * _rnd(.7, 1.3);
  }

  /// [dt] seconds on (crushFrame), at most 1/20 s at once.
  void step(double dt) {
    if (!running) return;
    dt = math.min(.05, dt);
    elapsed += dt;
    spawnIn -= dt;
    if (spawnIn <= 0) _spawn();
    final bottom = floor;
    final gone = <CrushItem>{};
    for (final it in items) {
      it.y += it.v * dt;
      it.r += it.vr * dt;
      it.wobble = math.max(0, it.wobble - dt * 3);
      if (it.kind == 'cig' && _random.nextDouble() < dt * 6) {
        // smoke from the burning end
        final a = it.length / 2 + it.length * .06;
        parts.add(CrushPart(
          x: it.x - math.cos(it.r) * a,
          y: it.y - math.sin(it.r) * a,
          vx: _rnd(-8, 8),
          vy: -26,
          life: .8,
          color: const Color(0xFFC9D6D3),
          smoke: true,
          s: 3 + _random.nextDouble() * 4,
        ));
      }
      if (it.y < bottom) continue;
      gone.add(it);
      if (it.kind == 'drop') {
        if (hearts < 3) hearts++;
        _burst(it.x, bottom, const Color(0xFF8FD8FF), 14);
        texts.add(CrushText(x: it.x, y: bottom - 20, text: '+♥', color: const Color(0xFF8FD8FF), big: false));
      } else {
        hearts--;
        hit = 1;
        shake = .35;
        combo = 0;
        onBuzz?.call(CrushBuzz.hurt);
        _burst(it.x, bottom, const Color(0xFF7D8583), 18, smoke: true);
        _addTar();
      }
    }
    items.removeWhere(gone.contains);
    for (final p in parts) {
      p.x += p.vx * dt;
      p.y += p.vy * dt;
      p.vy += (p.smoke ? -20 : 360) * dt;
      p.life -= dt;
    }
    parts.removeWhere((p) => p.life <= 0);
    for (final x in texts) {
      x.y -= 46 * dt;
      x.life -= dt * .9;
    }
    texts.removeWhere((x) => x.life <= 0);
    hit = math.max(0, hit - dt * 2);
    shake = math.max(0, shake - dt);
    banner = math.max(0, banner - dt);
    comboTime = math.max(0, comboTime - dt);
    if (comboTime == 0) combo = 0;
    for (final d in dust) {
      d.y -= d.v * dt;
      if (d.y < 0) {
        d.y = 1;
        d.x = _random.nextDouble();
      }
    }
    if (hearts <= 0) {
      running = false;
      onBuzz?.call(CrushBuzz.over);
    }
  }

  /// A finger at [p] (crushTap): the nearest item in reach takes the tap; none, and the air puffs.
  void tap(Offset p) {
    if (!running) return;
    CrushItem? target;
    var best = double.infinity;
    for (final it in items) {
      final d = math.sqrt(math.pow(it.x - p.dx, 2) + math.pow(it.y - p.dy, 2));
      final reach = switch (it.kind) { 'drop' => 30.0, 'pack' => it.length * .6, _ => it.length * .62 };
      if (d < reach && d < best) {
        best = d;
        target = it;
      }
    }
    final hit = target;
    if (hit == null) return _burst(p.dx, p.dy, const Color.fromRGBO(255, 255, 255, .5), 4, speed: 90);
    if (hit.kind == 'drop') {
      items.remove(hit);
      _burst(hit.x, hit.y, const Color(0xFF8FD8FF), 10);
      combo = 0;
      return;
    }
    final pack = hit.kind == 'pack';
    if (pack && --hit.hp > 0) {
      hit.wobble = 1;
      onBuzz?.call(CrushBuzz.crack);
      _burst(hit.x, hit.y, const Color(0xFFF4F1EA), 5);
      return;
    }
    items.remove(hit);
    combo = comboTime > 0 ? combo + 1 : 1;
    comboTime = 1.5;
    final int points = pack ? 5 : 1 + math.min(2, combo ~/ 5);
    final before = level;
    score += points;
    crushed += pack ? 20 : 1;
    level = 1 + score ~/ _pointsPerLevel;
    if (level > before) {
      banner = 1.4;
      onBuzz?.call(CrushBuzz.level);
    } else {
      onBuzz?.call(CrushBuzz.crush);
    }
    texts.add(CrushText(
      x: hit.x,
      y: hit.y - 18,
      text: '+$points',
      color: points > 1 ? const Color(0xFFFFD36B) : const Color(0xFFFFFFFF),
      big: points > 1,
    ));
    _burst(hit.x, hit.y, const Color(0xFFF3EEE4), pack ? 18 : 10);
    _burst(hit.x, hit.y, pack ? const Color(0xFFD23B42) : const Color(0xFFE0913A), 8);
  }
}
