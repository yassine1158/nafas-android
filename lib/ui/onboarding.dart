/// The four onboarding steps (index.html #ob, js/features/onboarding.js): when you quit, what you
/// smoked and what it cost, your reasons, and the promise you hold to make the profile. Back goes to
/// the step before, and from the first step to the intro's last slide.
library;

import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/model.dart';
import 'icons.dart';
import 'pickers.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'widgets.dart';

/// A quit time the app takes: from 1950 to a year and a day after [now] (onboarding.js validQuit).
bool validQuit(int ms, int now) => ms <= now + 366 * kDay && ms >= DateTime.utc(1950).millisecondsSinceEpoch;

/// What has been filled in so far. It outlives the onboarding screen, so going back to the intro and
/// on again keeps it, as the web app kept its inputs.
class ObDraft {
  ObDraft({required this.currency});

  /// True when a date and time are picked rather than "just now".
  bool pick = false;

  /// The picked time (ms), once there is one.
  int? quitAt;

  final perDay = TextEditingController();
  final perPack = TextEditingController(text: '20');
  final packPrice = TextEditingController();
  String currency;

  /// '@health' for a reason from the list, the words themselves for your own.
  final reasons = <String>[];

  void dispose() {
    perDay.dispose();
    perPack.dispose();
    packPrice.dispose();
  }
}

class Onboarding extends StatefulWidget {
  const Onboarding({super.key, required this.draft, required this.onBack});

  final ObDraft draft;

  /// Back from the first step: to the intro's last slide.
  final VoidCallback onBack;

  static const steps = 4;

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  static const _fields = ['perDay', 'perPack', 'packPrice'];

  int _step = 0;
  final _scroll = ScrollController();
  final _own = TextEditingController();
  final _ownFocus = FocusNode(debugLabel: 'ownReason');
  final _focus = {for (final f in _fields) f: FocusNode(debugLabel: f)};

  /// The numbers that failed the last check, and whether the picked time did.
  Set<String> _bad = const {};
  bool _badQuit = false;

  ObDraft get _d => widget.draft;

  TextEditingController _input(String f) => switch (f) {
        'perDay' => _d.perDay,
        'perPack' => _d.perPack,
        _ => _d.packPrice,
      };

  @override
  void dispose() {
    _scroll.dispose();
    _own.dispose();
    _ownFocus.dispose();
    for (final f in _focus.values) {
      f.dispose();
    }
    super.dispose();
  }

  Map<String, Object?> get _habits => {
        'perDay': parseNum(_d.perDay.text),
        'perPack': parseNum(_d.perPack.text),
        'packPrice': parseNum(_d.packPrice.text),
        'currency': _d.currency,
      };

  bool get _habitsOk => validateProfile({..._habits, 'quitAt': 0}).isEmpty;

  /// Marks the numbers out of range and puts the cursor in the first; true when all are good.
  bool _checkHabits() {
    final bad = validateProfile({..._habits, 'quitAt': 0});
    setState(() => _bad = {for (final f in _fields) if (bad.contains(f)) f});
    for (final f in _fields) {
      if (bad.contains(f)) {
        _focus[f]!.requestFocus();
        break;
      }
    }
    return bad.isEmpty;
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _next() {
    if (_step == 0 && _d.pick) {
      final ms = _d.quitAt;
      final ok = ms != null && validQuit(ms, NafasScope.read(context).store.now());
      setState(() => _badQuit = !ok);
      if (!ok) return;
    }
    if (_step == 1 && !_checkHabits()) return;
    setState(() => _step = math.min(Onboarding.steps - 1, _step + 1));
    _toTop();
  }

  void _back() {
    if (_step == 0) return widget.onBack();
    setState(() => _step--);
    _toTop();
  }

  /// Makes the profile once the promise is held (obFinish). False sends you back to step 2 when the
  /// numbers are not right.
  bool _finish() {
    if (!_checkHabits()) {
      setState(() => _step = 1);
      return false;
    }
    final scope = NafasScope.read(context);
    final store = scope.store;
    final now = store.now();
    final h = _habits;
    final picked = _d.pick ? _d.quitAt : null;
    final p = Profile(
      quitAt: picked != null && validQuit(picked, now) ? picked : now,
      perDay: h['perDay']! as double,
      perPack: h['perPack']! as double,
      packPrice: h['packPrice']! as double,
      currency: _d.currency,
      lang: store.lang,
      reasons: List.of(_d.reasons),
      updatedAt: now,
    );
    scope.nav.reset();
    store.setProfile(p.copyWith(seen: unlocked(computeStats(p, store.events, now))));
    return true;
  }

  void _pickMode() {
    setState(() {
      _d.pick = true;
      if (_d.quitAt == null) {
        final n = DateTime.fromMillisecondsSinceEpoch(NafasScope.read(context).store.now());
        _d.quitAt = DateTime(n.year, n.month, n.day, n.hour, n.minute).millisecondsSinceEpoch;
      }
    });
  }

  /// The day, then the time (kept as it was when that one is cancelled).
  Future<void> _pickTime() async {
    final now = NafasScope.read(context).store.now();
    // 2 January, so that midnight is after 1950 began everywhere on Earth.
    final first = DateTime(1950, 1, 2), last = DateTime.fromMillisecondsSinceEpoch(now + 366 * kDay);
    var at = DateTime.fromMillisecondsSinceEpoch(_d.quitAt ?? now);
    if (at.isBefore(first)) at = first;
    if (at.isAfter(last)) at = last;
    final day = await showDatePicker(context: context, initialDate: at, firstDate: first, lastDate: last);
    if (day == null || !mounted) return;
    final time = await showTimePicker(context: context, initialTime: TimeOfDay.fromDateTime(at)) ??
        TimeOfDay.fromDateTime(at);
    if (!mounted) return;
    setState(() {
      _d.quitAt = DateTime(day.year, day.month, day.day, time.hour, time.minute).millisecondsSinceEpoch;
      _badQuit = false;
    });
  }

  Future<void> _pickCurrency() async {
    final code = await showCurrencyPicker(context, chosen: _d.currency);
    if (code != null && mounted) setState(() => _d.currency = code);
  }

  void _toggle(String reason) => setState(() {
        if (!_d.reasons.remove(reason)) _d.reasons.add(reason);
      });

  /// Adds the reason typed (trimmed), once.
  void _addOwn() {
    final v = _own.text.trim();
    _own.clear();
    if (v.isEmpty || _d.reasons.contains(v)) return;
    setState(() => _d.reasons.add(v));
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final dark = Theme.of(context).brightness == Brightness.dark;
    final media = MediaQuery.of(context);
    final g = math.max(16.0, media.size.width * .05);
    final sides = EdgeInsets.only(left: math.max(g, media.padding.left), right: math.max(g, media.padding.right));
    Widget column(Widget child) =>
        Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 540), child: child));
    return AnnotatedRegion(
      value: pageBars(dark),
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop) _back();
        },
        child: Scaffold(
          key: const Key('ob'),
          backgroundColor: c.bg,
          body: CustomScrollView(
            controller: _scroll,
            slivers: [
              SliverToBoxAdapter(
                child: column(Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                  AnnotatedRegion(value: bandBars, child: _Top(step: _step, sides: sides)),
                  const SizedBox(height: 20),
                  Padding(
                    padding: sides,
                    child: _step == 1
                        ? ListenableBuilder(
                            listenable: Listenable.merge([_d.perDay, _d.perPack, _d.packPrice]),
                            builder: (context, _) => _body(context),
                          )
                        : _body(context),
                  ),
                ])),
              ),
              // The buttons stay at the bottom of the screen while the step is short.
              SliverFillRemaining(
                hasScrollBody: false,
                child: column(Padding(
                  padding: sides.copyWith(top: 20, bottom: 20 + media.padding.bottom),
                  child: Align(
                    alignment: Alignment.bottomCenter,
                    child: Row(spacing: 10, children: [
                      NButton(
                        key: const Key('obBack'),
                        label: context.t('ob.back'),
                        kind: ButtonKind.ghost,
                        onPressed: _back,
                      ),
                      if (_step < Onboarding.steps - 1)
                        Expanded(
                          child: NButton(key: const Key('obNext'), label: context.t('ob.next'), onPressed: _next),
                        ),
                    ]),
                  ),
                )),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The step on screen (.obStep): its pieces 18 apart.
  Widget _body(BuildContext context) {
    final c = NafasColors.of(context);
    final List<Widget> children = switch (_step) {
      0 => [
          _Title(context.t('ob.quit.title')),
          _Sub(context.t('ob.quit.sub')),
          Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 10, children: [
            _Option(
              key: const Key('quitNow'),
              label: context.t('ob.quit.now'),
              on: !_d.pick,
              onTap: () => setState(() => _d.pick = false),
            ),
            _Option(key: const Key('quitPick'), label: context.t('ob.quit.pick'), on: _d.pick, onTap: _pickMode),
          ]),
          if (_d.pick)
            NField(
              label: context.t('f.quitAt'),
              error: _badQuit ? context.t('err.quitAt') : null,
              child: _TimeButton(key: const Key('quitAt'), ms: _d.quitAt!, onTap: _pickTime),
            ),
        ],
      1 => [
          _Title(context.t('ob.habit.title')),
          _number('perDay', hint: '15'),
          _number('perPack'),
          Row(crossAxisAlignment: CrossAxisAlignment.end, spacing: 12, children: [
            Expanded(child: _number('packPrice', decimal: true)),
            Expanded(
              child: NField(
                label: context.t('f.currency'),
                child: _CurrencyButton(key: const Key('currency'), code: _d.currency, onTap: _pickCurrency),
              ),
            ),
          ]),
          if (_habitsOk) _Preview(_preview(context)),
        ],
      2 => [
          _Title(context.t('ob.why.title')),
          _Sub(context.t('ob.why.sub')),
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in reasonPresets)
              NChip(
                key: Key('reason-$k'),
                label: context.t('reason.$k'),
                selected: _d.reasons.contains('@$k'),
                onTap: () => _toggle('@$k'),
              ),
            for (final r in _d.reasons.where((r) => !r.startsWith('@')))
              NChip(
                key: ValueKey('own-$r'),
                label: r,
                onRemove: () => _toggle(r),
                removeLabel: context.t('common.remove'),
              ),
          ]),
          Row(spacing: 8, children: [
            Expanded(
              child: FocusRing(
                focus: _ownFocus,
                child: TextField(
                  key: const Key('ownReason'),
                  controller: _own,
                  focusNode: _ownFocus,
                  inputFormatters: const [Utf16Limit(200)],
                  textInputAction: TextInputAction.done,
                  onSubmitted: (_) => _addOwn(),
                  onEditingComplete: () {}, // Enter adds and leaves the cursor there for the next one
                  decoration: nInput(context, hint: context.t('ob.why.own')),
                  style: nInputText(context),
                ),
              ),
            ),
            NButton(
              key: const Key('ownAdd'),
              label: context.t('ob.why.add'),
              kind: ButtonKind.ghost,
              onPressed: _addOwn,
            ),
          ]),
          Text(context.t('ob.privacy'), style: text(context, 14, color: c.muted)),
        ],
      // The selfie comes with the face photos.
      _ => [
          _Title(context.t('ob.promise.title')),
          _Sub(context.t('ob.promise.sub')),
          Center(child: _Promise(key: const Key('promise'), label: context.t('ob.promise.btn'), onDone: _finish)),
        ],
    };
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 18, children: children);
  }

  /// A number input of step 2, with its label and its error.
  Widget _number(String f, {String? hint, bool decimal = false}) => NField(
        label: context.t('f.$f'),
        focus: _focus[f],
        error: _bad.contains(f) ? context.t('err.$f') : null,
        child: TextField(
          key: Key(f),
          controller: _input(f),
          focusNode: _focus[f],
          keyboardType: TextInputType.numberWithOptions(decimal: decimal),
          autocorrect: false,
          enableSuggestions: false,
          decoration: nInput(context, hint: hint),
          style: nInputText(context),
        ),
      );

  /// What smoking costs in a year at this pace.
  String _preview(BuildContext context) {
    final scope = NafasScope.of(context);
    final lang = scope.store.lang;
    final h = _habits;
    final year = (h['perDay']! as double) * 365 * (h['packPrice']! as double) / (h['perPack']! as double);
    return scope.i18n.t(lang, 'ob.preview', {'money': scope.money.money(year, _d.currency, lang)});
  }
}

/// The band at the top (.obTop): four dots and "Step n of 4".
class _Top extends StatelessWidget {
  const _Top({required this.step, required this.sides});

  final int step;
  final EdgeInsets sides;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: c.band, borderRadius: const BorderRadius.vertical(bottom: Radius.circular(28))),
      child: Padding(
        padding: sides.copyWith(top: 16 + MediaQuery.paddingOf(context).top, bottom: 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            StepDots(count: Onboarding.steps, on: (i) => i <= step),
            Text(context.t('ob.step', {'n': step + 1, 'total': Onboarding.steps}),
                style: text(context, 14, color: c.bMuted)),
          ],
        ),
      ),
    );
  }
}

/// A step's title (h1).
class _Title extends StatelessWidget {
  const _Title(this.data);

  final String data;

  @override
  Widget build(BuildContext context) {
    final size = (MediaQuery.sizeOf(context).width * .06).clamp(30.0, 42.0);
    return Semantics(
      header: true,
      child: BalancedText(
        data,
        textAlign: TextAlign.start,
        style: display(context, size, weight: FontWeight.w700, color: NafasColors.of(context).ink),
      ),
    );
  }
}

/// The words under a title (p.muted).
class _Sub extends StatelessWidget {
  const _Sub(this.data);

  final String data;

  @override
  Widget build(BuildContext context) => Text(data, style: text(context, 16, color: NafasColors.of(context).muted));
}

/// One of two choices (.opt): a big rounded button with a round tick, teal when chosen.
class _Option extends StatelessWidget {
  const _Option({super.key, required this.label, required this.on, required this.onTap});

  final String label;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const radius = BorderRadius.all(Radius.circular(16));
    return Pressable(
      onTap: onTap,
      toggled: on,
      radius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        decoration: BoxDecoration(
          color: on ? c.soft : c.bg,
          border: Border.all(color: on ? c.teal : c.line, width: 1.5),
          borderRadius: radius,
        ),
        child: Row(spacing: 12, children: [
          Expanded(
            child: Text(label, style: display(context, 18, color: on ? c.teal : c.ink, tracking: 0, height: 1.26)),
          ),
          ExcludeSemantics(
            child: Container(
              width: 24,
              height: 24,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: on ? c.teal : null,
                border: Border.all(color: on ? c.teal : c.line, width: 2),
              ),
              child: on ? Text('✓', style: text(context, 14, color: c.onTeal, height: 1)) : null,
            ),
          ),
        ]),
      ),
    );
  }
}

/// The picked date and time, looking like an input; tapping it opens the pickers.
class _TimeButton extends StatelessWidget {
  const _TimeButton({super.key, required this.ms, required this.onTap});

  final int ms;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final l = MaterialLocalizations.of(context);
    final at = DateTime.fromMillisecondsSinceEpoch(ms);
    final time = l.formatTimeOfDay(TimeOfDay.fromDateTime(at),
        alwaysUse24HourFormat: MediaQuery.alwaysUse24HourFormatOf(context));
    const radius = BorderRadius.all(Radius.circular(12));
    return Pressable(
      onTap: onTap,
      radius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        alignment: AlignmentDirectional.centerStart,
        decoration: BoxDecoration(color: c.bg, border: Border.all(color: c.line), borderRadius: radius),
        child: Text('${l.formatCompactDate(at)} $time', style: nInputText(context)),
      ),
    );
  }
}

/// The currency button (.curBtn): the code, its name, and an arrow; it opens the currency picker.
class _CurrencyButton extends StatelessWidget {
  const _CurrencyButton({super.key, required this.code, required this.onTap});

  final String code;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final scope = NafasScope.of(context);
    const radius = BorderRadius.all(Radius.circular(12));
    return Pressable(
      onTap: onTap,
      radius: radius,
      child: Container(
        constraints: const BoxConstraints(minHeight: 48),
        padding: const EdgeInsets.fromLTRB(12, 6, 10, 6),
        decoration: BoxDecoration(color: c.bg, border: Border.all(color: c.line), borderRadius: radius),
        child: Row(spacing: 8, children: [
          Text(code, style: display(context, 16, color: c.ink, tracking: 0).copyWith(height: 1.26)),
          Expanded(
            child: Text(
              scope.money.names.name(code, scope.store.lang),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: text(context, 14, color: c.muted),
            ),
          ),
          Svg(Glyph.chevronDown, size: 18, color: c.muted),
        ]),
      ),
    );
  }
}

/// What it costs a year (.preview), read out when it changes.
class _Preview extends StatelessWidget {
  const _Preview(this.data);

  final String data;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(16))),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        child: Semantics(
          liveRegion: true,
          child: Text(data,
              key: const Key('obPreview'), style: display(context, 17, color: c.teal, tracking: 0, height: 1.35)),
        ),
      ),
    );
  }
}

/// The promise (.promise): hold the circle for 1.6 s while its ring fills. Let go too soon and it
/// empties. A screen reader's tap, or Space or Enter held, does it too.
class _Promise extends StatefulWidget {
  const _Promise({super.key, required this.label, required this.onDone});

  final String label;

  /// Called half a second after the ring is full; false empties it again.
  final bool Function() onDone;

  @override
  State<_Promise> createState() => _PromiseState();
}

class _PromiseState extends State<_Promise> with SingleTickerProviderStateMixin {
  // Done on the frame the ring is full, as the web app's holdable() was.
  late final AnimationController _hold =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))
    ..addListener(() {
      if (!_done && _hold.value >= 1) _complete();
    });
  final _focus = FocusNode(debugLabel: 'promise');
  bool _done = false, _down = false;
  Timer? _finish;

  @override
  void dispose() {
    _finish?.cancel();
    _hold.dispose();
    _focus.dispose();
    super.dispose();
  }

  void _begin() {
    if (_done || _hold.isAnimating) return;
    HapticFeedback.lightImpact();
    _hold.forward(from: 0);
  }

  void _end() {
    if (_hold.isAnimating) _hold.value = 0;
  }

  void _complete() {
    _hold.stop();
    setState(() => _done = true);
    HapticFeedback.heavyImpact();
    _finish = Timer(MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 500), () {
      if (!mounted || widget.onDone()) return;
      setState(() => _done = false);
      _hold.value = 0;
    });
  }

  /// A screen reader's tap: done at once.
  void _tap() {
    if (!_done && !_hold.isAnimating) _hold.value = 1;
  }

  void _press(bool down) {
    if (_down != down) setState(() => _down = down);
  }

  KeyEventResult _key(FocusNode node, KeyEvent e) {
    final k = e.logicalKey;
    if (k != LogicalKeyboardKey.space && k != LogicalKeyboardKey.enter && k != LogicalKeyboardKey.numpadEnter) {
      return KeyEventResult.ignored;
    }
    if (e is KeyDownEvent) _begin();
    if (e is KeyUpEvent) _end();
    return KeyEventResult.handled;
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final size = math.min(MediaQuery.sizeOf(context).width * .58, 230.0);
    final fg = _done ? c.onTeal : c.teal;
    final ring = _focus.hasFocus && FocusManager.instance.highlightMode == FocusHighlightMode.traditional;
    return Semantics(
      container: true,
      button: true,
      onTap: _tap,
      child: Focus(
        focusNode: _focus,
        onKeyEvent: _key,
        onFocusChange: (_) => setState(() {}),
        // The circle keeps the finger: the page does not scroll from it (touch-action: none).
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          gestures: {
            EagerGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<EagerGestureRecognizer>(EagerGestureRecognizer.new, (_) {}),
          },
          child: Listener(
            onPointerDown: (e) {
              if (e.buttons & kPrimaryButton == 0) return;
              _press(true);
              _begin();
            },
            onPointerUp: (_) {
              _press(false);
              _end();
            },
            onPointerCancel: (_) {
              _press(false);
              _end();
            },
            child: AnimatedScale(
              scale: _down ? .96 : 1,
              duration: MediaQuery.disableAnimationsOf(context) ? Duration.zero : const Duration(milliseconds: 160),
              curve: Curves.ease,
              child: SizedBox.square(
                dimension: size,
                child: AnimatedBuilder(
                  animation: _hold,
                  builder: (context, child) => CustomPaint(
                    painter: _PromisePainter(f: _hold.value, done: _done, ring: ring, colors: c),
                    child: child,
                  ),
                  child: Center(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 18),
                      child: Column(key: const Key('promiseIn'), mainAxisSize: MainAxisSize.min, spacing: 6, children: [
                        Svg(Glyph.heart, size: 40, color: fg),
                        Text(widget.label,
                            textAlign: TextAlign.center,
                            style: display(context, 22, weight: FontWeight.w700, color: fg, tracking: 0, height: 1.2)),
                      ]),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The circle: soft, its ring filling from the top as [f] goes to 1 with a teal glow growing inside;
/// all teal once done.
class _PromisePainter extends CustomPainter {
  _PromisePainter({required this.f, required this.done, required this.ring, required this.colors});

  final double f;
  final bool done, ring;
  final NafasColors colors;

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 100;
    final o = size.center(Offset.zero);
    canvas.drawCircle(o, 50 * s, Paint()..color = done ? colors.teal : colors.soft);
    if (!done && f > 0) canvas.drawCircle(o, 41 * s * f, Paint()..color = colors.teal.withValues(alpha: .16));
    final stroke = Paint()..style = PaintingStyle.stroke;
    canvas.drawCircle(o, 46 * s, stroke..strokeWidth = 4 * s..color = colors.line);
    if (f > 0) {
      canvas.drawArc(Rect.fromCircle(center: o, radius: 46 * s), -math.pi / 2, 2 * math.pi * f, false,
          stroke..strokeWidth = 4.5 * s..strokeCap = StrokeCap.round..color = colors.teal);
    }
    // The keyboard focus ring, 2 px out.
    if (ring) {
      canvas.drawCircle(o, 50 * s + 3.5, Paint()..style = PaintingStyle.stroke..strokeWidth = 3..color = colors.teal2);
    }
  }

  @override
  bool shouldRepaint(_PromisePainter old) =>
      old.f != f || old.done != done || old.ring != ring || old.colors != colors;
}
