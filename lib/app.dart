/// The Nafas app: its colours by day and night, its language's direction, and its pages. On the first
/// start of a phone that had the old app, the old app's data moves before anything shows; then the
/// community starts.
library;

import 'dart:async';
import 'dart:io';

import 'package:material_ui/material_ui.dart';

import 'community/community.dart';
import 'core/core.dart' show detectLang;
import 'core/formats.dart';
import 'data/app_store.dart';
import 'data/local_store.dart';
import 'data/migration.dart';
import 'data/outside.dart';
import 'data/phone.dart';
import 'data/photo_store.dart';
import 'i18n/i18n.dart';
import 'ui/celebrate.dart';
import 'ui/opener.dart';
import 'ui/router.dart';
import 'ui/scope.dart';
import 'ui/shell.dart';
import 'ui/sub_page.dart';
import 'ui/theme.dart';
import 'ui/toast.dart';
import 'ui/welcome.dart';
import 'ui/widgets.dart' show ButtonKind, NButton;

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
    this.community,
    this.phone,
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

  /// The community, on Firebase; without one it is off (com.offApp).
  final Community? community;

  /// The phone's notifications, home screen widget and icon shortcuts; without one there are none.
  final Phone? phone;

  @override
  State<NafasApp> createState() => _NafasAppState();
}

/// Where the old data's move is: reading, failed (the person chooses what next) or over.
enum _Move { reading, failed, over }

class _NafasAppState extends State<NafasApp> {
  late _Move _move = widget.legacy == null ? _Move.over : _Move.reading;

  /// The person pressed Try again: they wait for this read.
  var _retried = false;
  final _nav = NavModel();

  /// Bumped when someone must choose a nickname first: the join box takes the focus.
  final _askNick = ValueNotifier(0);

  late final Community _com = widget.community ??
      Community(connect: () async => null, store: widget.store, clock: widget.clock ?? _ms);

  static int _ms() => DateTime.now().millisecondsSinceEpoch;

  /// Made once the old data has moved, from what is saved then.
  AppStore? _app;

  /// Keeps the reminders, the widget and the shortcuts in step, with a phone.
  OutsideSync? _outside;

  /// The app's language, which the system's own words follow.
  String? _lang;

  void _langChanged() {
    final l = _app!.lang;
    if (l != _lang) setState(() => _lang = l);
  }

  List<String> get _deviceLangs =>
      [for (final l in WidgetsBinding.instance.platformDispatcher.locales) l.toLanguageTag()];

  @override
  void initState() {
    super.initState();
    I18n.useLatinDigits();
    if (widget.legacy != null) _read();
  }

  void _read() {
    migrateOnce(widget.store, widget.photos, read: widget.legacy!.read, clock: widget.clock).then((s) {
      debugPrint('Nafas data move: ${s.name}');
      if (mounted) setState(() => _move = s == MigrationStatus.failed ? _Move.failed : _Move.over);
    });
  }

  void _retry() {
    setState(() {
      _move = _Move.reading;
      _retried = true;
    });
    _read();
  }

  Future<void> _startWithout() async {
    try {
      await skipMigration(widget.store, clock: widget.clock);
    } on FileSystemException catch (e) {
      // Not saved: the next start asks again.
      debugPrint('Nafas could not save: $e');
    }
    if (mounted) setState(() => _move = _Move.over);
  }

  @override
  void dispose() {
    _outside?.dispose();
    _app?.dispose();
    _nav.dispose();
    _askNick.dispose();
    if (widget.community == null) _com.dispose();
    super.dispose();
  }

  /// The app's state, made once the old data has moved; the community starts after its first frame.
  AppStore? _state() {
    if (_move != _Move.over) return null;
    if (_app case final app?) return app;
    final app = _app = AppStore(widget.store, deviceLangs: _deviceLangs, clock: widget.clock)
      ..addListener(_langChanged);
    _com
      ..attach(profile: () => app.profile, lang: () => app.lang)
      ..onJoinFirst = () {
        _nav.go('community');
        // As the web app: a moment after the page changed, if the box shows.
        Timer(const Duration(milliseconds: 80), () {
          if (mounted) _askNick.value++;
        });
      };
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(_com.start());
      if (widget.phone case final phone?) {
        _outside = OutsideSync(store: app, phone: phone, i18n: widget.i18n, formats: widget.formats)..start();
      }
    });
    return app;
  }

  Widget _beforeStart() {
    final view = widget.legacy!.view();
    if (_move == _Move.reading) {
      return _Moving(
        view: view,
        child: _retried
            ? const Center(key: Key('updBusy'), child: CircularProgressIndicator(color: Color(0xFFF2F6FF)))
            : null,
      );
    }
    final lang = detectLang(_deviceLangs);
    return _Moving(
      view: view,
      child: Directionality(
        textDirection: I18n.dir(lang),
        child: _MoveFailed(t: (k) => widget.i18n.t(lang, k), onRetry: _retry, onStartWithout: _startWithout),
      ),
    );
  }

  /// [child] with the phone, for the pages that ask it something.
  Widget _withPhone(Widget child) => switch (widget.phone) {
        final phone? => PhoneScope(phone: phone, child: child),
        null => child,
      };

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
              community: _com,
              askNick: _askNick,
              child: _withPhone(ComScope(
                community: _com,
                child: Builder(
                  builder: (context) => Directionality(
                    textDirection: I18n.dir(NafasScope.of(context).store.lang),
                    child: ToastHost(child: _ComWords(child: child!)),
                  ),
                ),
              )),
            ),
      home: app == null ? _beforeStart() : _Start(pageBuilder: widget.pageBuilder),
    );
  }
}

/// Lets the community speak: what it says shows as a toast, in the app's language.
class _ComWords extends StatefulWidget {
  const _ComWords({required this.child});

  final Widget child;

  @override
  State<_ComWords> createState() => _ComWordsState();
}

class _ComWordsState extends State<_ComWords> {
  late final Community _com = NafasScope.read(context).community;

  @override
  void initState() {
    super.initState();
    _com.say = (key, [vars]) {
      if (!mounted) return;
      final s = NafasScope.read(context);
      showToast(context, s.i18n.t(s.store.lang, key, vars));
    };
  }

  @override
  void dispose() {
    _com.say = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// The pages once onboarding is done, else the intro.
class _Start extends StatelessWidget {
  const _Start({required this.pageBuilder});

  final Widget Function(String id) pageBuilder;

  @override
  Widget build(BuildContext context) => NafasScope.of(context).store.profile != null
      ? Celebrations(child: Opener(child: Shell(pageBuilder: pageBuilder)))
      : const Welcome();
}

/// While the old data moves: the launch screen's colour, over the WebView that reads it, and [child] over
/// that.
class _Moving extends StatelessWidget {
  const _Moving({required this.view, this.child});

  final Widget view;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final dark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    return AnnotatedRegion(
      value: bandBars,
      child: Stack(children: [
        Positioned(left: 0, top: 0, child: view),
        Positioned.fill(child: ColoredBox(color: dark ? const Color(0xFF0F2A7A) : const Color(0xFF1846D1))),
        if (child case final child?) Positioned.fill(child: child),
      ]),
    );
  }
}

/// After a failed move: the person's progress is still on the phone, and nothing has been saved yet
/// that it would have to fit with. They try again, or start without it (it stays on the phone).
class _MoveFailed extends StatelessWidget {
  const _MoveFailed({required this.t, required this.onRetry, required this.onStartWithout});

  final String Function(String key) t;
  final VoidCallback onRetry, onStartWithout;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final pad = MediaQuery.paddingOf(context);
    // Material gives the words their text style.
    return Material(
      type: MaterialType.transparency,
      child: SingleChildScrollView(
        padding: EdgeInsets.fromLTRB(24, pad.top + 24, 24, pad.bottom + 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: MediaQuery.sizeOf(context).height - pad.vertical - 48),
          child: Column(
            key: const Key('moveFailed'),
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Semantics(
                header: true,
                child: Text(t('upd.title'), key: const Key('updTitle'), style: display(context, 26, color: c.bInk)),
              ),
              const SizedBox(height: 12),
              Text(t('upd.text'), key: const Key('updText'), style: text(context, 17, color: c.bMuted)),
              const SizedBox(height: 28),
              NButton(key: const Key('updRetry'), label: t('upd.retry'), kind: ButtonKind.mint, onPressed: onRetry),
              const SizedBox(height: 12),
              NButton(
                key: const Key('updSkip'),
                label: t('upd.skip'),
                kind: ButtonKind.onBand,
                onPressed: onStartWithout,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
