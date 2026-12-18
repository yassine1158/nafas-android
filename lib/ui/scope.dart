/// What every page reads: the app's state, its words, money formats, face photos and the page list.
library;

import 'package:flutter/widgets.dart';

import '../core/money_format.dart';
import '../data/app_store.dart';
import '../data/photo_store.dart';
import '../i18n/i18n.dart';
import 'router.dart';

/// Rebuilds the widgets that read it whenever the app's state changes.
class NafasScope extends InheritedNotifier<AppStore> {
  const NafasScope({
    super.key,
    required AppStore store,
    required this.i18n,
    required this.money,
    required this.photos,
    required this.nav,
    required super.child,
  }) : super(notifier: store);

  AppStore get store => notifier!;
  final I18n i18n;
  final MoneyFormats money;
  final PhotoStore photos;
  final NavModel nav;

  static NafasScope of(BuildContext context) => context.dependOnInheritedWidgetOfExactType<NafasScope>()!;

  /// The scope for a callback, or for a widget that has no need to rebuild when the state changes.
  static NafasScope read(BuildContext context) => context.getInheritedWidgetOfExactType<NafasScope>()!;
}

extension NafasWords on BuildContext {
  /// The text [key] in the app's language, with [vars] filled in.
  String t(String key, [Map<String, Object?>? vars]) {
    final s = NafasScope.of(this);
    return s.i18n.t(s.store.lang, key, vars);
  }
}
