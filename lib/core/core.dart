/// Nafas core: the app's logic, no widgets. A port of the web app's core.js, checked against it
/// (test/core_test.dart). Times are milliseconds since 1970; days are the phone's local days.
library;

import 'dart:convert';
import 'dart:math' as math;

import 'model.dart';

const int kMin = 60000, kHour = 3600000, kDay = 86400000;

/// The furthest time from 1970 the app takes, in ms (about 272,000 years): a Dart date stops at
/// 8.64e15 and throws beyond it, so a quit date or an event further away is refused.
const int kMaxTime = 8600000000000000;
bool _timeOk(Object? v) => isNum(v) && (v as num).abs() <= kMaxTime;

class Milestone {
  const Milestone(this.id, this.min, this.src);
  final String id;

  /// Minutes after the last cigarette.
  final int min;
  final String src;
}

/// Health milestones. Sources: WHO, NHS.
const milestoneDefs = [
  Milestone('m20', 20, 'WHO'),
  Milestone('h12', 720, 'WHO'),
  Milestone('h48', 2880, 'NHS'),
  Milestone('h72', 4320, 'NHS'),
  Milestone('w2', 20160, 'WHO'),
  Milestone('mo3', 129600, 'WHO'),
  Milestone('mo9', 388800, 'WHO'),
  Milestone('y1', 525600, 'WHO'),
  Milestone('y5', 2628000, 'WHO'),
  Milestone('y10', 5256000, 'WHO'),
  Milestone('y15', 7884000, 'WHO'),
];

class Badge {
  const Badge(this.id, this.kind, this.n);
  final String id;

  /// days | cigs | resisted
  final String kind;
  final int n;
}

final List<Badge> badgeDefs = [
  for (final n in [1, 3, 7, 14, 30, 90, 180, 365]) Badge('d$n', 'days', n),
  for (final n in [100, 500, 1000, 5000]) Badge('c$n', 'cigs', n),
  for (final n in [1, 10, 50]) Badge('r$n', 'resisted', n),
];

const eventTypes = ['craving', 'slip', 'restart', 'pledge', 'move'];

/// Sport corner: no-equipment routines as (exercise, seconds).
const exercises = ['jacks', 'march', 'squat', 'wallpush', 'arms', 'opener', 'side', 'box', 'shoulders', 'knees'];
const Map<String, List<(String, int)>> routines = {
  'craving': [('jacks', 30), ('march', 30), ('squat', 30), ('wallpush', 30), ('opener', 30), ('box', 30)],
  'lungs': [('arms', 30), ('opener', 40), ('side', 40), ('box', 60), ('shoulders', 30), ('box', 40)],
  'anywhere': [('shoulders', 30), ('arms', 20), ('side', 30), ('knees', 20), ('box', 20)],
  'morning': [('march', 40), ('arms', 30), ('squat', 40), ('knees', 40), ('wallpush', 40), ('side', 40), ('opener', 40), ('box', 30)],
};
int routineSec(String id) => (routines[id] ?? const <(String, int)>[]).fold(0, (a, x) => a + x.$2);

/// Games corner. Chemicals in cigarette smoke and where else they are found (American Lung Association).
const chems = ['ammonia', 'arsenic', 'cadmium', 'formaldehyde', 'acetone', 'co', 'butane', 'naphthalene', 'tar', 'nicotine', 'benzene', 'hexamine', 'methanol', 'toluene', 'acetic'];

/// Smoking myths and facts: (id, true?). Sources: WHO, NHS.
const myths = [('light', false), ('stress', false), ('late', false), ('shisha', false), ('secondhand', true), ('craving', false), ('weight', false), ('heal', true), ('ecig', false), ('filter', false), ('few', false), ('taste', true), ('help', true), ('cough', true)];
const quizLen = 10, quizSec = 15;

/// The games, in the Games page's order (move.js GAMES).
const games = ['crush', 'chem', 'tf'];
const triggers = ['coffee', 'meal', 'stress', 'alcohol', 'friends', 'bored', 'driving', 'morning'];

/// The reasons to quit offered as chips (saved as '@health' and so on; base.js PRESETS).
const reasonPresets = ['health', 'family', 'money', 'breath', 'sport', 'free', 'smell', 'kids'];

/// Minutes of life lost per cigarette (UCL 2024, Journal of Addiction): 17 for men, 22 for women, about 20 overall.
const lifeMinPerCig = 20;

/// Every ISO 4217 currency in circulation (2025), so any country can be picked.
final List<String> currencies = ('AED AFN ALL AMD AOA ARS AUD AWG AZN BAM BBD BDT BGN BHD BIF BMD BND BOB BRL BSD BTN BWP BYN BZD '
        'CAD CDF CHF CLP CNY COP CRC CUP CVE CZK DJF DKK DOP DZD EGP ERN ETB EUR FJD FKP GBP GEL GHS GIP GMD GNF GTQ GYD '
        'HKD HNL HTG HUF IDR ILS INR IQD IRR ISK JMD JOD JPY KES KGS KHR KMF KPW KRW KWD KYD KZT LAK LBP LKR LRD LSL LYD '
        'MAD MDL MGA MKD MMK MNT MOP MRU MUR MVR MWK MXN MYR MZN NAD NGN NIO NOK NPR NZD OMR PAB PEN PGK PHP PKR PLN PYG '
        'QAR RON RSD RUB RWF SAR SBD SCR SDG SEK SGD SHP SLE SOS SRD SSP STN SVC SYP SZL THB TJS TMT TND TOP TRY TTD TWD '
        'TZS UAH UGX USD UYU UZS VES VND VUV WST XAF XCD XCG XOF XPF YER ZAR ZMW ZWG')
    .split(' ');
const langs = ['aeb', 'ar', 'en', 'fr', 'es', 'de', 'it', 'tr', 'pt', 'aeb-latn'];

const _euro = ['AT', 'BE', 'CY', 'DE', 'EE', 'ES', 'FI', 'FR', 'GR', 'HR', 'IE', 'IT', 'LT', 'LU', 'LV', 'MT', 'NL', 'PT', 'SK', 'SI'];
const _cur = {
  'TN': 'TND', 'DZ': 'DZD', 'MA': 'MAD', 'LY': 'LYD', 'EG': 'EGP', 'SA': 'SAR', 'AE': 'AED', 'QA': 'QAR', 'KW': 'KWD', 'BH': 'BHD',
  'OM': 'OMR', 'JO': 'JOD', 'LB': 'LBP', 'IQ': 'IQD', 'SY': 'SYP', 'TR': 'TRY', 'IR': 'IRR', 'AF': 'AFN', 'IL': 'ILS',
  'US': 'USD', 'CA': 'CAD', 'MX': 'MXN', 'BR': 'BRL', 'AR': 'ARS', 'CL': 'CLP', 'CO': 'COP', 'PE': 'PEN',
  'GB': 'GBP', 'CH': 'CHF', 'NO': 'NOK', 'SE': 'SEK', 'DK': 'DKK', 'PL': 'PLN', 'CZ': 'CZK', 'HU': 'HUF', 'RO': 'RON',
  'BG': 'BGN', 'RU': 'RUB', 'UA': 'UAH', 'RS': 'RSD', 'IN': 'INR', 'PK': 'PKR', 'BD': 'BDT', 'LK': 'LKR', 'ID': 'IDR',
  'MY': 'MYR', 'SG': 'SGD', 'TH': 'THB', 'VN': 'VND', 'PH': 'PHP', 'CN': 'CNY', 'HK': 'HKD', 'TW': 'TWD', 'JP': 'JPY',
  'KR': 'KRW', 'AU': 'AUD', 'NZ': 'NZD', 'ZA': 'ZAR', 'NG': 'NGN', 'KE': 'KES', 'GH': 'GHS', 'ET': 'ETB', 'SD': 'SDG',
  'MR': 'MRU', 'SN': 'XOF', 'CI': 'XOF', 'ML': 'XOF', 'BF': 'XOF', 'NE': 'XOF', 'TG': 'XOF', 'BJ': 'XOF',
  'CM': 'XAF', 'GA': 'XAF', 'CG': 'XAF', 'TD': 'XAF', 'CF': 'XAF', 'GQ': 'XAF', 'GW': 'XOF',
  'YE': 'YER', 'PS': 'ILS', 'SO': 'SOS', 'DJ': 'DJF', 'KM': 'KMF', 'TZ': 'TZS', 'UG': 'UGX', 'RW': 'RWF', 'AO': 'AOA', 'MZ': 'MZN',
  'ZM': 'ZMW', 'ZW': 'ZWG', 'BW': 'BWP', 'NA': 'NAD', 'MG': 'MGA', 'MU': 'MUR', 'CD': 'CDF', 'GN': 'GNF', 'SL': 'SLE', 'LR': 'LRD',
  'GM': 'GMD', 'CV': 'CVE', 'BI': 'BIF', 'ER': 'ERN', 'SS': 'SSP', 'MW': 'MWK', 'LS': 'LSL', 'SZ': 'SZL', 'ST': 'STN', 'SC': 'SCR',
  'KZ': 'KZT', 'UZ': 'UZS', 'KG': 'KGS', 'TJ': 'TJS', 'TM': 'TMT', 'AZ': 'AZN', 'AM': 'AMD', 'GE': 'GEL', 'BY': 'BYN', 'MD': 'MDL',
  'AL': 'ALL', 'MK': 'MKD', 'BA': 'BAM', 'IS': 'ISK', 'NP': 'NPR', 'BT': 'BTN', 'MV': 'MVR', 'MM': 'MMK', 'KH': 'KHR', 'LA': 'LAK',
  'MN': 'MNT', 'MO': 'MOP', 'BN': 'BND', 'KP': 'KPW', 'PG': 'PGK', 'FJ': 'FJD', 'WS': 'WST', 'TO': 'TOP', 'VU': 'VUV', 'SB': 'SBD',
  'VE': 'VES', 'BO': 'BOB', 'PY': 'PYG', 'UY': 'UYU', 'EC': 'USD', 'SV': 'USD', 'PA': 'PAB', 'CR': 'CRC', 'NI': 'NIO', 'HN': 'HNL',
  'GT': 'GTQ', 'BZ': 'BZD', 'DO': 'DOP', 'HT': 'HTG', 'JM': 'JMD', 'CU': 'CUP', 'TT': 'TTD', 'BB': 'BBD', 'BS': 'BSD', 'GY': 'GYD',
  'SR': 'SRD', 'PR': 'USD', 'ME': 'EUR', 'XK': 'EUR', 'AD': 'EUR', 'MC': 'EUR', 'SM': 'EUR', 'VA': 'EUR', 'LI': 'CHF',
};

/// Cuts a string to n UTF-16 units, as JavaScript's slice did.
String _cut(String s, int n) => s.length > n ? s.substring(0, n) : s;

/// [s] cut to at most [n] UTF-16 units (what the web app's maxlength and slice counted), without
/// leaving half of a character at the end.
String cutUnits(String s, int n) {
  if (s.length <= n) return s;
  final last = s.codeUnitAt(n - 1);
  return s.substring(0, last >= 0xD800 && last <= 0xDBFF ? n - 1 : n);
}

class Stats {
  const Stats({
    required this.started,
    required this.msToStart,
    required this.elapsedMs,
    required this.d,
    required this.h,
    required this.m,
    required this.s,
    required this.cigsAvoided,
    required this.money,
    required this.slips,
    required this.slipCigs,
    required this.resisted,
    required this.cleanMs,
  });
  final bool started;
  final int msToStart, elapsedMs, d, h, m, s;
  final double cigsAvoided, money;
  final int slips, slipCigs, resisted, cleanMs;

  Map<String, Object?> toJson() => {
        'started': started, 'msToStart': msToStart, 'elapsedMs': elapsedMs, 'd': d, 'h': h, 'm': m, 's': s,
        'cigsAvoided': cigsAvoided, 'money': money, 'slips': slips, 'slipCigs': slipCigs, 'resisted': resisted, 'cleanMs': cleanMs,
      };
}

Stats computeStats(Profile p, List<Event> events, int now) {
  final started = now >= p.quitAt;
  final elapsedMs = started ? now - p.quitAt : 0;
  var slips = 0, slipCigs = 0, resisted = 0, lastSlip = p.quitAt;
  for (final e in events) {
    if (!(e.at >= p.quitAt)) continue;
    if (e.type == 'slip') {
      slips++;
      slipCigs += e.count != null && e.count! > 0 ? e.count! : 1;
      if (e.at > lastSlip && e.at <= now) lastSlip = e.at;
    } else if (e.type == 'craving') {
      resisted++;
    }
  }
  final cigsAvoided = math.max(0.0, (elapsedMs / kDay) * p.perDay - slipCigs);
  final money = cigsAvoided * (p.packPrice / p.perPack);
  return Stats(
    started: started,
    msToStart: started ? 0 : p.quitAt - now,
    elapsedMs: elapsedMs,
    d: elapsedMs ~/ kDay,
    h: (elapsedMs % kDay) ~/ kHour,
    m: (elapsedMs % kHour) ~/ kMin,
    s: (elapsedMs % kMin) ~/ 1000,
    cigsAvoided: cigsAvoided,
    money: money,
    slips: slips,
    slipCigs: slipCigs,
    resisted: resisted,
    cleanMs: started ? now - lastSlip : 0,
  );
}

class Recovery {
  const Recovery(this.done, this.total, this.fraction);
  final int done, total;
  final double fraction;
  Map<String, Object?> toJson() => {'done': done, 'total': total, 'fraction': fraction};
}

/// Share of the first-year milestones (20 min ... 1 year) passed, counting the current one partly.
Recovery recovery(int elapsedMs) {
  final firstYear = milestoneDefs.where((m) => m.min <= 525600).toList();
  final total = firstYear.length;
  var done = 0, prev = 0;
  var part = 0.0;
  for (final m in firstYear) {
    final end = m.min * kMin;
    if (elapsedMs >= end) {
      done++;
      prev = end;
      continue;
    }
    part = math.max(0.0, (elapsedMs - prev) / (end - prev));
    break;
  }
  return Recovery(done, total, done == total ? 1.0 : (done + part) / total);
}

class CalDay {
  const CalDay({required this.key, required this.date, required this.state, required this.today});
  final String key;
  final DateTime date;

  /// before | clean | slip | future
  final String state;
  final bool today;
  Map<String, Object?> toJson() => {'key': key, 'date': date.millisecondsSinceEpoch, 'state': state, 'today': today};
}

/// Weeks (Monday first) ending with the current week; each day: before | clean | slip | future.
List<List<CalDay>> calendar(Profile p, List<Event> events, int now, {int weeks = 12}) {
  final t = DateTime.fromMillisecondsSinceEpoch(now);
  final today = DateTime(t.year, t.month, t.day);
  final monday = DateTime(today.year, today.month, today.day - (today.weekday - 1));
  final day = _dayOf(p, events, today);
  final out = <List<CalDay>>[];
  for (var w = weeks - 1; w >= 0; w--) {
    out.add([for (var d = 0; d < 7; d++) day(DateTime(monday.year, monday.month, monday.day - w * 7 + d))]);
  }
  return out;
}

/// The [days] days ending today, oldest first, as the calendar shows them (before | clean | slip).
List<CalDay> lastDays(Profile p, List<Event> events, int now, {int days = 7}) {
  final t = DateTime.fromMillisecondsSinceEpoch(now);
  final today = DateTime(t.year, t.month, t.day);
  final day = _dayOf(p, events, today);
  return [for (var i = days - 1; i >= 0; i--) day(DateTime(today.year, today.month, today.day - i))];
}

/// A calendar day from its local midnight: future after [today], before the quit day, slip on a day with a
/// slip from the quit time on, else clean.
CalDay Function(DateTime date) _dayOf(Profile p, List<Event> events, DateTime today) {
  final q = DateTime.fromMillisecondsSinceEpoch(p.quitAt);
  final quitDay = DateTime(q.year, q.month, q.day).millisecondsSinceEpoch;
  final slipDays = {for (final e in events) if (e.type == 'slip' && e.at >= p.quitAt) dayKey(e.at)};
  final todayKey = dayKey(today.millisecondsSinceEpoch);
  return (date) {
    final key = dayKey(date.millisecondsSinceEpoch);
    final state = date.isAfter(today)
        ? 'future'
        : date.millisecondsSinceEpoch < quitDay
            ? 'before'
            : slipDays.contains(key)
                ? 'slip'
                : 'clean';
    return CalDay(key: key, date: date, state: state, today: key == todayKey);
  };
}

/// The words under the days since the quit time, as a key: "smoke-free" until a slip from then on, then
/// "on your way".
String daysLabelKey(Stats s) => s.slips > 0 ? 'home.ringOnWay' : 'home.ringLabel';

/// The badge that time alone brings next, and when: a number of days, or of cigarettes not smoked at
/// [p]'s pace (the ones smoked since made up first). Null when all of those are earned; cravings beaten
/// never come by time.
({Badge badge, int at})? nextBadgeAt(Profile p, Stats s) {
  ({Badge badge, int at})? best;
  for (final b in badges(s)) {
    if (b.earned) continue;
    final n = b.def.n;
    final at = switch (b.def.kind) {
      'days' => p.quitAt + n * kDay,
      'cigs' when p.perDay > 0 => p.quitAt + ((n + s.slipCigs) / p.perDay * kDay).ceil(),
      _ => null,
    };
    if (at != null && (best == null || at < best.at)) best = (badge: b.def, at: at);
  }
  return best;
}

class MilestoneState {
  const MilestoneState(this.def, this.progress, this.done);
  final Milestone def;
  final double progress;
  final bool done;
  String get id => def.id;
  Map<String, Object?> toJson() => {'id': def.id, 'min': def.min, 'src': def.src, 'progress': progress, 'done': done};
}

List<MilestoneState> milestones(int elapsedMs) {
  final out = <MilestoneState>[];
  for (final m in milestoneDefs) {
    final progress = math.min(1.0, math.max(0.0, elapsedMs / (m.min * kMin)));
    out.add(MilestoneState(m, progress, progress >= 1));
  }
  return out;
}

class NextMilestone {
  const NextMilestone(this.def, {required this.prevMin, required this.progress, required this.remainingMs});
  final Milestone def;
  final double prevMin, progress;
  final int remainingMs;
  Map<String, Object?> toJson() =>
      {'id': def.id, 'min': def.min, 'src': def.src, 'prevMin': prevMin, 'progress': progress, 'remainingMs': remainingMs};
}

/// Progress inside the current segment (from the previous milestone to the next one).
NextMilestone? nextMilestone(int elapsedMs) {
  var prev = 0;
  for (final m in milestoneDefs) {
    final end = m.min * kMin;
    if (elapsedMs < end) {
      return NextMilestone(m,
          prevMin: prev / kMin, progress: math.max(0.0, (elapsedMs - prev) / (end - prev)), remainingMs: end - elapsedMs);
    }
    prev = end;
  }
  return null;
}

class BadgeState {
  const BadgeState(this.def, {required this.earned, required this.progress});
  final Badge def;
  final bool earned;
  final double progress;
  String get id => def.id;
  Map<String, Object?> toJson() => {'id': def.id, 'kind': def.kind, 'n': def.n, 'earned': earned, 'progress': progress};
}

List<BadgeState> badges(Stats stats) {
  final val = {'days': stats.d.toDouble(), 'cigs': stats.cigsAvoided, 'resisted': stats.resisted.toDouble()};
  return [
    for (final b in badgeDefs) BadgeState(b, earned: val[b.kind]! >= b.n, progress: math.min(1.0, val[b.kind]! / b.n)),
  ];
}

String _pad(int n) => n.toString().padLeft(2, '0');

/// The local day of a time, as "2026-03-29".
String dayKey(int t) {
  final d = DateTime.fromMillisecondsSinceEpoch(t);
  return '${d.year}-${_pad(d.month)}-${_pad(d.day)}';
}

class DayRow {
  DayRow({required this.key, required this.date});
  final String key;
  final DateTime date;
  int resisted = 0, slips = 0;
  Map<String, Object?> toJson() => {'key': key, 'date': date.millisecondsSinceEpoch, 'resisted': resisted, 'slips': slips};
}

List<DayRow> dailySeries(List<Event> events, int now, {int days = 14}) {
  final t = DateTime.fromMillisecondsSinceEpoch(now);
  final out = <DayRow>[];
  final idx = <String, DayRow>{};
  for (var i = days - 1; i >= 0; i--) {
    final date = DateTime(t.year, t.month, t.day - i);
    final row = DayRow(key: dayKey(date.millisecondsSinceEpoch), date: date);
    idx[row.key] = row;
    out.add(row);
  }
  for (final e in events) {
    final row = idx[dayKey(e.at)];
    if (row == null) continue;
    if (e.type == 'craving') {
      row.resisted++;
    } else if (e.type == 'slip') {
      row.slips++;
    }
  }
  return out;
}

/// The app's language from the phone's languages (BCP 47 tags such as "ar-TN").
String detectLang(List<String> tags) {
  for (final l in tags) {
    final p = l.toLowerCase();
    if (p.startsWith('aeb') || p == 'ar-tn') return 'aeb';
    if (p.startsWith('ar')) return 'ar';
    for (final c in const ['en', 'fr', 'es', 'de', 'it', 'tr', 'pt']) {
      if (p == c || p.startsWith('$c-')) return c;
    }
  }
  return 'en';
}

/// The currency of the phone's region, else USD.
String guessCurrency(List<String> tags) {
  final two = RegExp(r'^[A-Z]{2}$');
  for (final l in tags) {
    final region = l.toUpperCase().split(RegExp(r'[-_]')).skip(1).where(two.hasMatch).firstOrNull;
    if (region == null) continue;
    if (_euro.contains(region)) return 'EUR';
    final c = _cur[region];
    if (c != null) return c;
  }
  return 'USD';
}

/// "7,5" → 7.5, "7.500" → 7.5, "1 200" → 1200. A comma is always a decimal mark. NaN when not a number.
double parseNum(Object? v) {
  if (v is num) return v.toDouble();
  var s = (v == null ? '' : '$v').replaceAll(RegExp("[\\s\u00a0\u202f']"), '').replaceAll(',', '.');
  if (s.isEmpty) return double.nan;
  final parts = s.split('.');
  if (parts.length > 2) s = '${parts.sublist(0, parts.length - 1).join()}.${parts.last}';
  if (!RegExp(r'^-?\d*\.?\d+$').hasMatch(s) && !RegExp(r'^-?\d+\.$').hasMatch(s)) return double.nan;
  if (s.endsWith('.')) s = s.substring(0, s.length - 1);
  if (s.startsWith('.')) s = '0$s';
  if (s.startsWith('-.')) s = '-0${s.substring(1)}';
  return double.parse(s);
}

/// The names of the profile fields that are missing or out of range (empty: the profile is good).
List<String> validateProfile(Object? p) {
  final m = p is Map ? p : null;
  bool inRange(Object? v, num lo, num hi) => isNum(v) && (v as num) >= lo && v <= hi;
  return [
    if (m == null || !_timeOk(m['quitAt'])) 'quitAt',
    if (m == null || !inRange(m['perDay'], 1, 200)) 'perDay',
    if (m == null || !inRange(m['perPack'], 1, 100)) 'perPack',
    if (m == null || !inRange(m['packPrice'], 0, 1e6)) 'packPrice',
    if (m == null || m['currency'] is! String || !RegExp(r'^[A-Z]{3}$').hasMatch(m['currency'] as String)) 'currency',
  ];
}

/// Keeps only the known, well-formed fields of a profile that validateProfile accepted.
/// [now] dates a profile that has no date (default: the current time).
Profile cleanProfile(Map<String, Object?> p, {int? now}) {
  final r = p['reasons'], s = p['seen'], g = p['goal'];
  Goal? goal;
  if (g is Map) {
    final name = g['name'], price = g['price'];
    if (name is String && name.trim().isNotEmpty && isNum(price) && (price as num) > 0 && price <= 1e9) {
      goal = Goal(name: _cut(name.trim(), 60), price: price.toDouble());
    }
  }
  final lang = p['lang'];
  return Profile(
    quitAt: (p['quitAt'] as num).toInt(),
    perDay: (p['perDay'] as num).toDouble(),
    perPack: (p['perPack'] as num).toDouble(),
    packPrice: (p['packPrice'] as num).toDouble(),
    currency: p['currency'] as String,
    lang: lang is String && langs.contains(lang) ? lang : null,
    reasons: r is List ? [for (final x in r.whereType<String>().take(20)) _cut(x, 200)] : const [],
    updatedAt: isNum(p['updatedAt']) ? (p['updatedAt'] as num).toInt() : (now ?? DateTime.now().millisecondsSinceEpoch),
    seen: s is List ? s.whereType<String>().where((x) => x.length <= 8).take(100).toList() : const [],
    goal: goal,
  );
}

/// A well-formed event, or null.
Event? cleanEvent(Object? e) {
  if (e is! Map || e['id'] is! String || !eventTypes.contains(e['type']) || !_timeOk(e['at'])) return null;
  final type = e['type'] as String;
  int? count;
  String? trigger, kind;
  if (type == 'slip') {
    final c = e['count'];
    count = isNum(c) && (c as num) >= 1 && c <= 200 ? c.round() : 1;
  }
  if ((type == 'slip' || type == 'craving') && triggers.contains(e['trigger'])) trigger = e['trigger'] as String;
  if (type == 'move') {
    if (!routines.containsKey(e['kind'])) return null;
    kind = e['kind'] as String;
  }
  return Event(id: _cut(e['id'] as String, 40), type: type, at: (e['at'] as num).toInt(), count: count, trigger: trigger, kind: kind);
}

class ImportResult {
  const ImportResult.bad()
      : ok = false,
        profile = null,
        events = const [];
  const ImportResult.good(Profile this.profile, this.events) : ok = true;
  final bool ok;
  final Profile? profile;
  final List<Event> events;
  Map<String, Object?> toJson() => ok
      ? {
          'ok': true,
          'data': {'profile': profile!.toJson(), 'events': [for (final e in events) e.toJson()]}
        }
      : {'ok': false};
}

/// Reads a backup file ({profile, events} as JSON, the same as the web app's).
ImportResult parseImport(String text, {int? now}) {
  Object? d;
  try {
    d = jsonDecode(text);
  } catch (_) {
    return const ImportResult.bad();
  }
  if (d is! Map || d['profile'] is! Map || d['events'] is! List) return const ImportResult.bad();
  final p = (d['profile'] as Map).cast<String, Object?>();
  if (validateProfile(p).isNotEmpty) return const ImportResult.bad();
  return ImportResult.good(cleanProfile(p, now: now), (d['events'] as List).map(cleanEvent).whereType<Event>().toList());
}

class GoalStatus {
  const GoalStatus({required this.fraction, required this.remaining, required this.reached, required this.etaAt});
  final double fraction, remaining;
  final bool reached;

  /// When the goal will be paid by the money not spent (ms), or null.
  final double? etaAt;
  Map<String, Object?> toJson() => {'fraction': fraction, 'remaining': remaining, 'reached': reached, 'etaAt': etaAt};
}

GoalStatus goalStatus(Goal goal, Stats stats, Profile p, int now) {
  final rate = p.perDay * p.packPrice / p.perPack;
  final remaining = math.max(0.0, goal.price - stats.money);
  final etaDays = rate > 0 ? remaining / rate : null;
  return GoalStatus(
    fraction: math.min(1.0, stats.money / goal.price),
    remaining: remaining,
    reached: stats.money >= goal.price,
    etaAt: etaDays == null ? null : math.max(now, p.quitAt) + etaDays * kDay,
  );
}

class TriggerStat {
  TriggerStat(this.id);
  final String id;
  int cravings = 0, slips = 0, total = 0;
  Map<String, Object?> toJson() => {'id': id, 'cravings': cravings, 'slips': slips, 'total': total};
}

/// Cravings and slips since quitting, grouped by what set them off (most first).
List<TriggerStat> triggerStats(List<Event> events, int quitAt) {
  final by = <String, TriggerStat>{};
  for (final e in events) {
    if (!(e.at >= quitAt) || !triggers.contains(e.trigger) || (e.type != 'craving' && e.type != 'slip')) continue;
    final r = by.putIfAbsent(e.trigger!, () => TriggerStat(e.trigger!));
    if (e.type == 'craving') {
      r.cravings++;
    } else {
      r.slips++;
    }
    r.total++;
  }
  final list = by.values.toList()
    ..sort((a, b) => b.total != a.total ? b.total - a.total : triggers.indexOf(a.id) - triggers.indexOf(b.id));
  return list;
}

/// Cravings and slips since quitting by local hour of day (24 counts).
List<int> hourStats(List<Event> events, int quitAt) {
  final out = List<int>.filled(24, 0);
  for (final e in events) {
    if (!(e.at >= quitAt) || (e.type != 'craving' && e.type != 'slip')) continue;
    out[DateTime.fromMillisecondsSinceEpoch(e.at).hour]++;
  }
  return out;
}

class PledgeStreak {
  const PledgeStreak(this.today, this.streak);
  final bool today;
  final int streak;
  Map<String, Object?> toJson() => {'today': today, 'streak': streak};
}

/// Daily pledge: made today? and how many days in a row (ending today, or yesterday if not yet today).
PledgeStreak pledgeStreak(List<Event> events, int now) {
  final days = {for (final e in events) if (e.type == 'pledge' && e.at <= now) dayKey(e.at)};
  final t = DateTime.fromMillisecondsSinceEpoch(now);
  String key(int i) => dayKey(DateTime(t.year, t.month, t.day - i).millisecondsSinceEpoch);
  final today = days.contains(key(0));
  var streak = 0;
  for (var i = today ? 0 : 1; days.contains(key(i)); i++) {
    streak++;
  }
  return PledgeStreak(today, streak);
}

/// Minutes of life won back by the cigarettes not smoked.
double lifeMin(Stats stats) => math.max(0.0, stats.cigsAvoided) * lifeMinPerCig;

/// Days of life a year of smoking costs at this many cigarettes a day.
double lifeLostDays(double perDay) => perDay * 365 * lifeMinPerCig / 1440;

/// Ids of every milestone reached and badge earned (they share one namespace).
List<String> unlocked(Stats stats) => [
      for (final m in milestones(stats.elapsedMs)) if (m.done) m.id,
      for (final b in badges(stats)) if (b.earned) b.id,
    ];

var _seq = 0;
final _rnd = math.Random();

/// A new id: time, a counter and random letters (base 36).
String uid() =>
    DateTime.now().millisecondsSinceEpoch.toRadixString(36) +
    (_seq++).toRadixString(36) +
    List.generate(6, (_) => _rnd.nextInt(36).toRadixString(36)).join();
