/// What every page reads: the app's state, its words, how it writes money, numbers and dates, face photos,
/// the page list and the community.
library;

import 'package:flutter/widgets.dart';

import '../community/community.dart';
import '../core/formats.dart';
import '../data/app_store.dart';
import '../data/photo_store.dart';
import '../i18n/durations.dart' as durations;
import '../i18n/i18n.dart';
import 'router.dart';

/// Rebuilds the widgets that read it whenever the app's state changes.
class NafasScope extends InheritedNotifier<AppStore> {
  const NafasScope({
    super.key,
    required AppStore store,
    required this.i18n,
    required this.formats,
    required this.photos,
    required this.nav,
    required this.community,
    required this.askNick,
    required super.child,
  }) : super(notifier: store);

  AppStore get store => notifier!;
  final I18n i18n;
  final Formats formats;
  final PhotoStore photos;
  final NavModel nav;

  /// The community (on Firebase, or off); [ComScope] redraws what reads it as it changes.
  final Community community;

  /// Bumped when someone must choose a nickname before doing what they tried: the join box, if it shows,
  /// takes the focus.
  final ValueNotifier<int> askNick;

  static NafasScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<NafasScope>()!;

  /// The scope for a callback, or for a widget that has no need to rebuild when the state changes.
  static NafasScope read(BuildContext context) => context.getInheritedWidgetOfExactType<NafasScope>()!;
}

/// Rebuilds the widgets that read it whenever the community changes.
class ComScope extends InheritedNotifier<Community> {
  const ComScope({super.key, required Community community, required super.child}) : super(notifier: community);

  static Community of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<ComScope>()!.notifier!;
}

extension NafasCommunity on BuildContext {
  /// The community; the widget redraws when it changes.
  Community get com => ComScope.of(this);
}

extension NafasWords on BuildContext {
  /// The text [key] in the app's language, with [vars] filled in.
  String t(String key, [Map<String, Object?>? vars]) {
    final s = NafasScope.of(this);
    return s.i18n.t(s.store.lang, key, vars);
  }

  /// A count, rounded down, in the app's language (base.js fmtInt).
  String fmtInt(num n) => _f((f, lang) => f.fmtInt(n, lang));

  /// A number rounded down to one decimal (base.js fmt1).
  String fmt1(num n) => _f((f, lang) => f.fmt1(n, lang));

  /// A share (0 to 1) as a whole percent (base.js pct).
  String pct(double share) => _f((f, lang) => f.pct(share, lang));

  /// [amount] in the person's currency (base.js money). Only with a profile.
  String money(double amount) {
    final s = NafasScope.of(this);
    return s.formats.money(amount, s.store.profile!.currency, s.store.lang);
  }

  /// A local date and time, as "16 Dec 2026, 10:17".
  String fmtDateTime(int ms) => _f((f, lang) => f.dateTime(ms, lang));

  /// A local date, as "16 Dec 2026".
  String fmtDate(int ms) => _f((f, lang) => f.date(ms, lang));

  /// A time to go or gone, as "10 d 18 h" (base.js fmtDur).
  String fmtDur(num ms) {
    final s = NafasScope.of(this);
    return durations.fmtDur(s.i18n, s.formats, s.store.lang, ms);
  }

  /// A time gone, as "2 days" or "3 h" (base.js fmtSpan).
  String fmtSpan(int ms) {
    final s = NafasScope.of(this);
    return durations.fmtSpan(s.i18n, s.formats, s.store.lang, ms);
  }

  /// The word "day" for [n] days in the app's language.
  String dayWord(int n) {
    final s = NafasScope.of(this);
    return s.i18n.dayWord(s.store.lang, n);
  }

  String _f(String Function(Formats f, String lang) write) {
    final s = NafasScope.of(this);
    return write(s.formats, s.store.lang);
  }
}
