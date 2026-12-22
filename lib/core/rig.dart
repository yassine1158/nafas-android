/// The exercise figure: a drawn person with joints, posed by time for each move. A port of the web
/// app's rig.js, shape for shape (test/rig_test.dart): front view for side-to-side moves, side view
/// (facing right) for forward moves; legs, and arms pressed on a wall, are solved from where the feet
/// and hands go. Box breathing draws a square traced one side every 4 s instead.
library;

import 'dart:math' as math;

/// The drawing's box (rig.js VIEWBOX '0 0 200 250').
const rigWidth = 200.0, rigHeight = 250.0;

/// One SVG element of the drawing, with the values rig.js writes for it.
sealed class RigShape {
  const RigShape();
}

/// A line with round ends (`<line>`).
final class RigLine extends RigShape {
  const RigLine(this.x1, this.y1, this.x2, this.y2, this.width, this.color);

  final double x1, y1, x2, y2, width;
  final String color;
}

/// A filled circle (`<circle>`).
final class RigDot extends RigShape {
  const RigDot(this.cx, this.cy, this.r, this.color);

  final double cx, cy, r;
  final String color;
}

/// A filled ellipse (`<ellipse>`).
final class RigOval extends RigShape {
  const RigOval(this.cx, this.cy, this.rx, this.ry, this.color);

  final double cx, cy, rx, ry;
  final String color;
}

/// A filled rectangle with round corners (`<rect>`).
final class RigRect extends RigShape {
  const RigRect(this.x, this.y, this.w, this.h, this.rx, this.color);

  final double x, y, w, h, rx;
  final String color;
}

/// A path (`<path>`): [fill] null when the element has none (SVG fills it black: only lines have
/// none), 'none' for no fill; [dash] the first dash and gap of stroke-dasharray.
final class RigPath extends RigShape {
  const RigPath(this.d,
      {this.fill, this.stroke, this.width = 0, this.roundCap = false, this.roundJoin = false, this.dash});

  final String d;
  final String? fill, stroke;
  final double width;
  final bool roundCap, roundJoin;
  final (double, double)? dash;
}

/// The figure for [exercise] at [t] seconds into its loop (svg(id, t)); null is the move's still
/// moment, for reduced motion and for the get-ready seconds. A move it doesn't know draws box breathing.
List<RigShape> rigShapes(String exercise, double? t) {
  final m = _moves[exercise] ?? _moves['box']!;
  if (m.box) return _square(t);
  return [if (m.wall) ..._wall, ..._draw(m.at(t ?? m.still))];
}

typedef _P = (double, double);

const _torso = 60.0, _uarm = 33.0, _farm = 30.0, _thigh = 46.0, _shin = 46.0;
const _ground = 232.0;

const _skin = '#e9b48e', _skin2 = '#c98d69', _hair = '#2b211c', _shirt = '#7fe3c8', _shirt2 = '#4fb99c';
const _shorts = '#3d7fd0', _shorts2 = '#2a5fa6', _shoe = '#f3f6f5', _shoe2 = '#c9d4d2', _sole = '#21403c';
const _ink = '#2a1d18', _lip = '#a8574a';

double _rad(double d) => d * math.pi / 180;

/// The direction of a limb at angle [a] (degrees): 0 points down, positive turns clockwise on screen.
_P _dir(double a) => (-math.sin(_rad(a)), math.cos(_rad(a)));
_P _add(_P p, _P v, [double k = 1]) => (p.$1 + v.$1 * k, p.$2 + v.$2 * k);
_P _lerp(_P a, _P b, double k) => (a.$1 + (b.$1 - a.$1) * k, a.$2 + (b.$2 - a.$2) * k);
double _wave(double t, double per, [double ph = 0]) => math.sin(2 * math.pi * t / per + ph);
double _ease(double t, double per) => (1 - math.cos(2 * math.pi * t / per)) / 2;

/// Math.hypot as V8 computes it (scaled to the larger side, Kahan sum), so the joints land where the
/// web app put them.
double _hypot(double x, double y) {
  final ax = x.abs(), ay = y.abs();
  final max = math.max(ax, ay);
  if (max == 0) return 0;
  var sum = 0.0, compensation = 0.0;
  for (final v in [ax, ay]) {
    final n = v / max;
    final summand = n * n - compensation;
    final preliminary = sum + summand;
    compensation = (preliminary - sum) - summand;
    sum = preliminary;
  }
  return math.sqrt(sum) * max;
}

/// JavaScript's Math.round: to the nearest whole number, halves up (-2.5 gives -2).
double _round(double x) {
  final r = x.roundToDouble();
  return r - x == -.5 ? r + 1 : r;
}

/// rig.js f1: one decimal.
double _f1(double n) => _round(n * 10) / 10;

/// A number as JavaScript writes it into a path: 100, not 100.0; 0, not -0.0.
String _n(double v) => v == 0 ? '0' : (v == v.truncateToDouble() ? v.toInt().toString() : v.toString());
String _pt(_P p) => '${_n(_f1(p.$1))} ${_n(_f1(p.$2))}';

RigLine _seg(_P a, _P b, double w, String c) => RigLine(_f1(a.$1), _f1(a.$2), _f1(b.$1), _f1(b.$2), w, c);
RigDot _dot(_P p, double r, String c) => RigDot(_f1(p.$1), _f1(p.$2), r, c);

/// Two-bone solve from [a] towards [b]: the middle joint on the side that [pick] prefers, and where the
/// end gets to (short of [b] when it is out of reach).
({_P joint, _P end}) _ik(_P a, _P b, double l1, double l2, bool Function(_P, _P) pick) {
  final dx = b.$1 - a.$1, dy = b.$2 - a.$2;
  final d = math.max((l1 - l2).abs() + .01, math.min(l1 + l2 - .01, _hypot(dx, dy)));
  final base = math.atan2(dy, dx), al = math.acos((l1 * l1 + d * d - l2 * l2) / (2 * l1 * d));
  final j1 = (a.$1 + l1 * math.cos(base + al), a.$2 + l1 * math.sin(base + al));
  final j2 = (a.$1 + l1 * math.cos(base - al), a.$2 + l1 * math.sin(base - al));
  final joint = pick(j1, j2) ? j1 : j2;
  final k = _hypot(dx, dy) > l1 + l2 ? (l1 + l2) / _hypot(dx, dy) : 1.0;
  return (joint: joint, end: k < 1 ? (a.$1 + dx * k, a.$2 + dy * k) : b);
}

/// Where the body is: [side] for the side view; [p] the hips, [t] the body's tilt and [head] the head's
/// own (degrees), [sh] the shoulders raised; [arms] (upper arm, forearm) angles, or [hands] held at
/// points; [feet] where the feet go.
class _Pose {
  const _Pose({
    required this.side,
    this.p = (100, 142),
    this.t = 0,
    this.head = 0,
    this.sh = 0,
    this.arms = const [],
    this.hands,
    required this.feet,
  });

  final bool side;
  final _P p;
  final double t, head, sh;
  final List<(double, double)> arms;
  final List<_P>? hands;
  final List<_P> feet;

  _Pose copy({_P? p, double? t, double? head, double? sh, List<(double, double)>? arms, List<_P>? hands,
          List<_P>? feet}) =>
      _Pose(
        side: side,
        p: p ?? this.p,
        t: t ?? this.t,
        head: head ?? this.head,
        sh: sh ?? this.sh,
        arms: arms ?? this.arms,
        hands: hands ?? this.hands,
        feet: feet ?? this.feet,
      );
}

const _standF = _Pose(side: false, arms: [(10, 8), (10, 8)], feet: [(88, _ground), (112, _ground)]);
const _standS = _Pose(side: true, arms: [(6, 12), (-4, 10)], feet: [(98, _ground), (104, _ground)]);

/// A move: the still moment for reduced motion, its pose at a time, and whether it has the wall or is
/// box breathing.
class _Move {
  const _Move(this.still, this.at, {this.wall = false, this.box = false});

  final double still;
  final _Pose Function(double t) at;
  final bool wall, box;
}

_Pose _jacks(double t) {
  final u = _ease(t, 1);
  return _standF.copy(
    p: (100, 142 + 2 * u),
    arms: [(12 + 158 * u, 8 - 4 * u), (12 + 158 * u, 8 - 4 * u)],
    feet: [(89 - 22 * u, _ground), (111 + 22 * u, _ground)],
  );
}

_Pose _arms(double t) {
  final a = 86 + 12 * _wave(t, 1.1);
  return _standF.copy(arms: [(a, 0), (a, 0)], sh: -1 - _wave(t, 1.1, 1.6));
}

_Pose _side(double t) {
  final s = _wave(t, 8), r = math.max(0.0, s), l = math.max(0.0, -s);
  return _standF.copy(
    t: 17 * s,
    head: 6 * s,
    arms: [(14 + 152 * r, 8 + 22 * r), (14 + 152 * l, 8 + 22 * l)],
    feet: [(84, _ground), (116, _ground)],
  );
}

_Pose _shoulders(double t) => _standF.copy(
      sh: -5 - 5 * _wave(t, 1.6),
      arms: [(9 + 2 * _wave(t, 1.6, 1.6), 6), (9 + 2 * _wave(t, 1.6, 1.6), 6)],
    );

_Pose _opener(double t) {
  final u = _ease(t, 3.2);
  return _standS.copy(t: -6 * u, head: -12 * u, arms: [(-12 - 46 * u, 6), (-6 - 46 * u, 6)]);
}

_Pose _march(double t) {
  final s = _wave(t, 1.1), n = math.max(0.0, s), f = math.max(0.0, -s);
  return _standS.copy(
    p: (100, 142 - 2 * (n + f)),
    arms: [(-30 * s, 80), (30 * s, 80)],
    feet: [(100 + 16 * n, _ground - 36 * n), (102 + 16 * f, _ground - 36 * f)],
  );
}

_Pose _knees(double t) {
  final s = _wave(t, 1.8), n = math.max(0.0, s), f = math.max(0.0, -s);
  return _standS.copy(
    p: (100, 142 - 3 * (n + f)),
    arms: [(38, 70), (32, 70)],
    feet: [(102 + 22 * n, _ground - 60 * n), (102 + 22 * f, _ground - 60 * f)],
  );
}

_Pose _squat(double t) {
  final u = _ease(t, 2.4);
  return _standS.copy(
    p: (100 - 16 * u, 142 + 40 * u),
    t: 30 * u,
    head: -14 * u,
    arms: [(18 + 72 * u, 4), (14 + 72 * u, 4)],
    feet: [(104, _ground), (100, _ground)],
  );
}

_Pose _wallpush(double t) {
  final th = 22 + 9 * _ease(t, 2.2);
  const ft = (50.0, _ground);
  final p = (ft.$1 + 90 * math.sin(_rad(th)), ft.$2 - 90 * math.cos(_rad(th)));
  return _standS.copy(
    p: p,
    t: th,
    head: -th * .6,
    hands: [(170, 98), (170, 102)],
    feet: [(54, _ground), (50, _ground)],
  );
}

_Pose _still(double t) => _standF;

final _moves = <String, _Move>{
  'jacks': const _Move(.5, _jacks),
  'arms': const _Move(.3, _arms),
  'side': const _Move(2, _side),
  'shoulders': const _Move(.4, _shoulders),
  'opener': const _Move(1.6, _opener),
  'march': const _Move(.28, _march),
  'knees': const _Move(.45, _knees),
  'squat': const _Move(1.2, _squat),
  'wallpush': const _Move(1.1, _wallpush, wall: true),
  'box': const _Move(0, _still, box: true),
};

/// Everything about one pose, in drawing order (rig.js draw).
List<RigShape> _draw(_Pose p) {
  final side = p.side;
  final up = (math.sin(_rad(p.t)), -math.cos(_rad(p.t)));
  final down = (-up.$1, -up.$2);
  final right = (math.cos(_rad(p.t)), math.sin(_rad(p.t)));
  final hip = p.p, s = _add(hip, up, _torso);
  final sh = p.sh;
  final top = _add(s, down, 5 - sh);
  final shoulders =
      side ? [_add(top, right, -2), _add(top, right, 1)] : [_add(top, right, -21), _add(top, right, 21)];
  final hips = side ? [hip, hip] : [_add(hip, right, -10), _add(hip, right, 10)];
  final out = <RigShape>[];
  // Arms: [shoulder, elbow, wrist] for the left or near one (0) and the right or far one (1).
  final arms = [
    for (final i in [0, 1])
      () {
        final s0 = shoulders[i];
        final hands = p.hands;
        if (hands != null) {
          final r = _ik(s0, hands[i], _uarm, _farm, (a, b) => a.$2 > b.$2);
          return [s0, r.joint, r.end];
        }
        final (a, e) = p.arms[i];
        final abs = side ? p.t - a : (i == 0 ? p.t + a : p.t - a);
        final el = _add(s0, _dir(abs), _uarm);
        final fa = side ? abs - e : (i == 0 ? abs + e : abs - e);
        return [s0, el, _add(el, _dir(fa), _farm)];
      }(),
  ];
  final legs = [
    for (final i in [0, 1])
      () {
        final h = hips[i], ft = p.feet[i];
        final r = _ik(
            h,
            ft,
            _thigh,
            _shin,
            side
                ? (a, b) => a.$1 > b.$1
                : i == 0
                    ? (a, b) => a.$1 < b.$1
                    : (a, b) => a.$1 > b.$1);
        return [h, r.joint, r.end];
      }(),
  ];
  List<RigShape> limbArm(List<_P> a, bool far) {
    final sk = far ? _skin2 : _skin, sh2 = far ? _shirt2 : _shirt;
    return [
      _seg(a[0], a[1], 13, sk),
      _seg(a[1], a[2], 11, sk),
      _dot(a[2], 6.2, sk),
      _seg(a[0], _lerp(a[0], a[1], .5), 16, sh2),
    ];
  }

  List<RigShape> limbLeg(List<_P> g, bool far, int i) {
    final sk = far ? _skin2 : _skin, sr = far ? _shorts2 : _shorts, so = far ? _shoe2 : _shoe;
    final ank = g[2];
    final legs3 = [_seg(g[0], g[1], 17, sk), _seg(g[1], g[2], 14, sk), _seg(g[0], _lerp(g[0], g[1], .6), 20, sr)];
    if (!side) {
      final x = ank.$1 + (i == 0 ? -2 : 2);
      return [
        ...legs3,
        RigOval(_f1(x), _f1(ank.$2 + 2), 9.5, 6.5, so),
        RigPath('M${_n(_f1(x - 8.5))} ${_n(_f1(ank.$2 + 5.5))}H${_n(_f1(x + 8.5))}',
            stroke: _sole, width: 2.4, roundCap: true),
      ];
    }
    var v = (g[2].$1 - g[1].$1, g[2].$2 - g[1].$2);
    if (ank.$2 >= _ground - 1) v = (0, 1);
    var n = _hypot(v.$1, v.$2);
    if (n == 0) n = 1;
    final fw = (v.$2 / n, -v.$1 / n), dn = (v.$1 / n, v.$2 / n);
    final heel = _add(ank, fw, -3), toe = _add(ank, fw, 13);
    return [...legs3, _seg(heel, toe, 11, so), _seg(_add(heel, dn, 4.5), _add(toe, dn, 4.5), 3, _sole)];
  }

  // The shadow on the floor.
  out.add(RigOval(_f1((p.feet[0].$1 + p.feet[1].$1) / 2), _ground + 9, 46, 6, 'rgba(0,0,0,.28)'));
  if (side) {
    out
      ..addAll(limbArm(arms[1], true))
      ..addAll(limbLeg(legs[1], true, 1));
  } else {
    out
      ..addAll(limbLeg(legs[0], false, 0))
      ..addAll(limbLeg(legs[1], false, 1));
  }
  // Shorts across the hips.
  out.add(side ? _dot(hip, 14, _shorts) : _seg(_add(hips[0], up, 3), _add(hips[1], up, 3), 26, _shorts));
  if (side) out.addAll(limbLeg(legs[0], false, 0));
  // Torso: a shirt shaped wider at the chest.
  final w1 = side ? (-11.0, 13.0) : (-24.0, 24.0), w2 = side ? (-11.0, 10.0) : (-18.0, 18.0);
  final a1 = _add(_add(s, right, w1.$1), down, 3), a2 = _add(_add(s, right, w1.$2), down, side ? 8 : 3);
  final b2 = _add(_add(hip, right, w2.$2), up, 6), b1 = _add(_add(hip, right, w2.$1), up, 6);
  out.add(RigPath('M${_pt(a1)}Q${_pt(_add(s, up, 3))} ${_pt(a2)}L${_pt(b2)}Q${_pt(_add(hip, down, 1))} ${_pt(b1)}Z',
      fill: _shirt, stroke: _shirt, width: 7, roundJoin: true));
  if (!side) {
    out.add(RigPath(
        'M${_pt(_add(_add(s, right, -8), down, 2))}Q${_pt(_add(s, down, 9))} ${_pt(_add(_add(s, right, 8), down, 2))}',
        fill: 'none',
        stroke: _shirt2,
        width: 2.5,
        roundCap: true));
  }
  out.addAll(limbArm(arms[0], false));
  if (!side) out.addAll(limbArm(arms[1], false));
  // Neck and head.
  final hu = (math.sin(_rad(p.t + p.head)), -math.cos(_rad(p.t + p.head)));
  final hr = (-hu.$2, hu.$1);
  final neckTop = _add(s, hu, 9), head = _add(s, hu, 24);
  _P at(double r, double u) => _add(_add(head, hr, r), hu, u);
  out.add(_seg(_add(s, down, 2), neckTop, 11, _skin2));
  if (side) {
    out
      ..add(_dot(at(-3, 2.5), 17.5, _hair))
      ..add(_dot(at(2, -1), 15.5, _skin))
      ..add(_dot(at(15.5, -2), 3.2, _skin))
      ..add(RigPath('M${_pt(at(-12, 14))}Q${_pt(at(6, 21))} ${_pt(at(16, 8))}L${_pt(at(-2, 6))}Z', fill: _hair))
      ..add(_dot(at(-2, -1), 3.4, _skin2))
      ..add(_dot(at(8.5, 2), 1.8, _ink))
      ..add(_seg(at(6, 6), at(11, 6.5), 1.8, _hair))
      ..add(_seg(at(9.5, -7), at(13, -6.5), 1.6, _lip));
  } else {
    out
      ..add(_dot(_add(head, hr, -15.5), 3.6, _skin2))
      ..add(_dot(_add(head, hr, 15.5), 3.6, _skin2))
      ..add(_dot(_add(head, hu, 2.5), 17.5, _hair))
      ..add(_dot(_add(head, hu, -1.5), 15.5, _skin));
    for (final k in [-1.0, 1.0]) {
      out
        ..add(_dot(at(5.5 * k, 1), 1.9, _ink))
        ..add(_seg(at(3 * k, 5), at(8 * k, 5.3), 1.7, _hair));
    }
    out
      ..add(RigPath('M${_pt(at(-4, -6))}Q${_pt(_add(head, hu, -9))} ${_pt(at(4, -6))}',
          fill: 'none', stroke: _lip, width: 1.6, roundCap: true))
      ..add(RigPath(
          'M${_pt(at(-15, 4))}Q${_pt(at(-4, 15))} ${_pt(at(9, 8))}Q${_pt(at(14, 12))} ${_pt(at(15, 4))}'
          'Q${_pt(_add(head, hu, 22))} ${_pt(at(-15, 4))}Z',
          fill: _hair));
  }
  return out;
}

/// The wall that wall push-ups lean on (rig.js WALL), and its foot on the floor at GROUND + 9.
const _wallLight = 'rgba(255,255,255,.16)';
const _wall = <RigShape>[
  RigRect(176, 18, 12, _ground - 9, 3, _wallLight),
  RigPath('M176 241H196', stroke: _wallLight, width: 3),
];

/// Box breathing: a square traced one side every 4 s, with a dot on the current spot; at null the
/// whole square, the dot at its start.
List<RigShape> _square(double? t) {
  const x = 36.0, y = 61.0, s = 128.0, per = 4 * s;
  final d = (t ?? 16).remainder(16) / 16 * per;
  final k = math.min(1.0, d.remainder(s) / s);
  final side = math.min(3, (d / s).floor());
  const c = [(x, y + s), (x, y), (x + s, y), (x + s, y + s)];
  final a = c[side], b = c[(side + 1) % 4];
  final dotAt = (a.$1 + (b.$1 - a.$1) * k, a.$2 + (b.$2 - a.$2) * k);
  const path = 'M36 189V61H164V189Z';
  return [
    const RigPath(path, fill: 'rgba(127,227,200,.07)', stroke: 'rgba(255,255,255,.14)', width: 8, roundJoin: true),
    RigPath(path,
        fill: 'none',
        stroke: '#7fe3c8',
        width: 8,
        roundCap: true,
        roundJoin: true,
        dash: (_f1(t == null ? per : d), per)),
    _dot(dotAt, 11, '#fff'),
    _dot(dotAt, 18, 'rgba(255,255,255,.16)'),
  ];
}
