/// The Nafas app: its colours by day and night, its language's direction, and its pages. On the first
/// start of a phone that had the old app, the old app's data moves before anything shows.
library;

import 'package:material_ui/material_ui.dart';

import 'core/formats.dart';
import 'data/app_store.dart';
import 'data/local_store.dart';
import 'data/migration.dart';
import 'data/photo_store.dart';
import 'i18n/i18n.dart';
import 'ui/celebrate.dart';
import 'ui/router.dart';
import 'ui/scope.dart';
import 'ui/shell.dart';
import 'ui/sub_page.dart';
import 'ui/theme.dart';
import 'ui/toast.dart';
import 'ui/welcome.dart';

class NafasApp extends StatefulWidget {
  const NafasApp({
    super.key,
    required this.store,
    required this.photos,
    required this.i18n,
    required this.formats,
    this.legacy,
    this.clock,
    this.pageBuilder = buildPage,
  });

  final LocalStore store;
  final PhotoStore photos;
  final I18n i18n;
  final Formats formats;

  /// The old app's data to move before anything shows (first start on Android), or null.
  final LegacySource? legacy;

  /// The time in ms (tests).
  final int Function()? clock;

  /// Builds each page (tests give their own).
  final Widget Function(String id) pageBuilder;

  @override
  State<NafasApp> createState() => _NafasAppState();
}

class _NafasAppState extends State<NafasApp> {
  late bool _moving = widget.legacy != null;
  final _nav = NavModel();

  /// Made once the old data has moved, from what is saved then.
  AppStore? _app;

  /// The app's language, which the system's own words follow.
  String? _lang;

  void _langChanged() {
    final l = _app!.lang;
    if (l != _lang) setState(() => _lang = l);
  }

  @override
  void initState() {
    super.initState();
    I18n.useLatinDigits();
    final legacy = widget.legacy;
    if (legacy == null) return;
    migrateOnce(widget.store, widget.photos, read: legacy.read).then((s) {
      debugPrint('Nafas data move: ${s.name}');
      if (mounted) setState(() => _moving = false);
    });
  }

  @override
  void dispose() {
    _app?.dispose();
    _nav.dispose();
    super.dispose();
  }

  /// The app's state, made once the old data has moved.
  AppStore? _state() {
    if (_moving) return null;
    return _app ??= AppStore(
      widget.store,
      deviceLangs: [for (final l in WidgetsBinding.instance.platformDispatcher.locales) l.toLanguageTag()],
      clock: widget.clock,
    )..addListener(_langChanged);
  }

  @override
  Widget build(BuildContext context) {
    final app = _state();
    _lang = app?.lang;
    return MaterialApp(
      title: 'Nafas',
      debugShowCheckedModeBanner: false,
      theme: nafasTheme(Brightness.light),
      darkTheme: nafasTheme(Brightness.dark),
      locale: _lang == null ? null : I18n.uiLocale(_lang!),
      supportedLocales: I18n.uiLocales,
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      builder: (context, child) => app == null
          ? child!
          : NafasScope(
              store: app,
              i18n: widget.i18n,
              formats: widget.formats,
              photos: widget.photos,
              nav: _nav,
              child: Builder(
                builder: (context) => Directionality(
                  textDirection: I18n.dir(NafasScope.of(context).store.lang),
                  child: ToastHost(child: child!),
                ),
              ),
            ),
      home: app == null ? _Moving(view: widget.legacy!.view()) : _Start(pageBuilder: widget.pageBuilder),
    );
  }
}

/// The pages once onboarding is done, else the intro.
class _Start extends StatelessWidget {
  const _Start({required this.pageBuilder});

  final Widget Function(String id) pageBuilder;

  @override
  Widget build(BuildContext context) => NafasScope.of(context).store.profile != null
      ? Celebrations(child: Shell(pageBuilder: pageBuilder))
      : const Welcome();
}

/// While the old data moves: the launch screen's colour, over the WebView that reads it.
class _Moving extends StatelessWidget {
  const _Moving({required this.view});

  final Widget view;

  @override
  Widget build(BuildContext context) {
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return AnnotatedRegion(
      value: bandBars,
      child: Stack(children: [
        Positioned(left: 0, top: 0, child: view),
        Positioned.fill(child: ColoredBox(color: dark ? const Color(0xFF0F2A7A) : const Color(0xFF1846D1))),
      ]),
    );
  }
}
