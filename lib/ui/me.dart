/// Me (index.html #me, js/features/me.js): who you are and your numbers, then a row to every page under
/// Me; the settings (#prefs): the language, your habits and your data; and your reasons (#reasons).
library;

import 'dart:async';

import 'package:file_selector/file_selector.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../core/core.dart';
import '../core/model.dart';
import 'icons.dart';
import 'live.dart';
import 'onboarding.dart' show validQuit;
import 'pickers.dart';
import 'scope.dart';
import 'sub_page.dart';
import 'theme.dart';
import 'toast.dart';
import 'today.dart' show isolate;
import 'widgets.dart';

/// The most reasons a profile keeps (core cleanProfile): with as many, no more can be added.
const maxReasons = 20;

/// Reads the backup file picked for Restore, or null when none was picked or it is not text (tests put
/// their own).
@visibleForTesting
Future<String?> Function() readBackupFile = _readBackupFile;

Future<String?> _readBackupFile() async {
  // As the web app's file input: accept=".json,application/json,text/plain".
  const types = XTypeGroup(label: 'JSON', extensions: ['json', 'txt'], mimeTypes: ['application/json', 'text/plain']);
  final f = await openFile(acceptedTypeGroups: [types]);
  return f?.readAsString();
}

/// A panel's title (h2).
Widget _heading(BuildContext context, String text, String id) => Semantics(
      header: true,
      child: BalancedText(text,
          key: Key(id), textAlign: TextAlign.start, style: display(context, 19, color: NafasColors.of(context).ink)),
    );

class MePage extends StatelessWidget {
  const MePage({super.key});

  @override
  Widget build(BuildContext context) => Live(period: const Duration(seconds: 30), builder: (context) {
        final scope = NafasScope.of(context);
        final store = scope.store;
        final s = computeStats(store.profile!, store.events, store.now());
        final list = badges(s);
        final earned = list.where((b) => b.earned).length;
        final c = NafasColors.of(context);
        return NafasPage(
          id: 'me',
          hero: _MeHero(sub: context.t('c.daysFree', {'n': context.fmtSpan(s.cleanMs)})),
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 18),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
                EvenRow(key: const Key('meStats'), gap: 10, children: [
                  for (final (i, (v, l)) in [
                    (context.fmtInt(s.d), context.dayWord(s.d)),
                    (context.money(s.money), context.t('home.saved')),
                    (context.fmtInt(s.resisted), context.t('home.resisted')),
                  ].indexed)
                    _Stat(i: i, value: v, label: l),
                ]),
                ..._group(context, 'track', 'me.track', [
                  ('progress', Glyph.progress, 'prog.title', null),
                  ('badges', Glyph.badge, 'prog.badges', isolate(context, '${context.fmtInt(earned)} / '
                      '${context.fmtInt(list.length)}')),
                  ('triggers', Glyph.symptoms['irritable']!, 'prog.triggers', null),
                  ('photos', Glyph.camera, 'photo.section', null),
                  ('journal', Glyph.journal, 'prog.journal', null),
                ]),
                // The community's own pages come with the community; the moderators' row shows only to the
                // app's owner (#meMod).
                ..._group(context, 'community', 'me.community', [
                  ('user', Glyph.me, 'c.myProfile', null),
                  ('inbox', Glyph.send, 'c.messages', null),
                  ('doctors', Glyph.doctor, 'dr.ask', null),
                ]),
                ..._group(context, 'account', 'me.account', [
                  ('reasons', Glyph.reasons, 'pf.reasons', null),
                  ('prefs', Glyph.settings, 'me.settings', null),
                ]),
                Panel(key: const Key('helpPanel'), children: [
                  _heading(context, context.t('pf.help'), 'helpT'),
                  Text(context.t('pf.helpText'), style: text(context, 16, color: c.ink)),
                ]),
              ]),
            ),
          ],
        );
      });

  /// A group's title (h2.grpT, 10 px further down) and its rows (.menu): (page, icon, words, value).
  List<Widget> _group(BuildContext context, String id, String title, List<(String, String, String, String?)> rows) {
    final c = NafasColors.of(context);
    return [
      Padding(
        padding: const EdgeInsets.only(top: 10),
        child: Semantics(
          header: true,
          child: Text(context.t(title), key: Key('grp-$id'), style: display(context, 15, color: c.muted)),
        ),
      ),
      DecoratedBox(
        key: Key('menu-$id'),
        decoration: BoxDecoration(
          color: c.card,
          border: Border.all(color: c.line),
          borderRadius: const BorderRadius.all(Radius.circular(22)),
          boxShadow: cardShadow,
        ),
        child: ClipRRect(
          borderRadius: const BorderRadius.all(Radius.circular(21)),
          child: Padding(
            padding: const EdgeInsets.all(1),
            child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              for (final (i, (page, icon, words, value)) in rows.indexed)
                _MenuRow(page: page, icon: icon, label: context.t(words), value: value, first: i == 0),
            ]),
          ),
        ),
      ),
    ];
  }
}

/// The band at the top (.meHero): your picture (the face until you have one) beside "Me" and the time
/// smoke-free. The picture opens your profile.
class _MeHero extends StatelessWidget {
  const _MeHero({required this.sub});

  final String sub;

  static const _white = Color(0xFFFFFFFF);

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final nav = NafasScope.of(context).nav;
    final size = (MediaQuery.sizeOf(context).width * .06).clamp(30.0, 42.0);
    return BandBackground(
      key: const Key('meHero'),
      child: Padding(
        padding: gutters(context).copyWith(top: 14, bottom: 30),
        child: Row(spacing: 16, children: [
          Pressable(
            key: const Key('meAv'),
            onTap: () => nav.go('user'),
            radius: const BorderRadius.all(Radius.circular(38)),
            child: Semantics(
              label: context.t('c.myProfile'),
              child: Container(
                width: 76,
                height: 76,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: c.teal2,
                  boxShadow: const [BoxShadow(color: Color.fromRGBO(255, 255, 255, .75), spreadRadius: 3)],
                ),
                child: const Svg(Glyph.face, size: 76, color: _white),
              ),
            ),
          ),
          Expanded(
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisSize: MainAxisSize.min, children: [
              Semantics(
                header: true,
                child: BalancedText(context.t('nav.me'),
                    key: const Key('meName'),
                    textAlign: TextAlign.start,
                    style: display(context, size, weight: FontWeight.w700, color: _white)),
              ),
              Padding(
                padding: const EdgeInsets.only(top: 8),
                child: Text(sub, key: const Key('meSub'), style: text(context, 16, color: c.bMuted)),
              ),
            ]),
          ),
        ]),
      ),
    );
  }
}

/// One of the three numbers (.meStats div): the number on one line, made smaller to fit, over its words.
class _Stat extends StatelessWidget {
  const _Stat({required this.i, required this.value, required this.label});

  final int i;
  final String value;
  final String label;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return DecoratedBox(
      key: Key('stat-$i'),
      decoration: BoxDecoration(
        color: c.card,
        border: Border.all(color: c.line),
        borderRadius: const BorderRadius.all(Radius.circular(18)),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 13),
        child: GridRows(gap: 2, children: [
          FitText(value,
              key: Key('statV-$i'),
              textAlign: TextAlign.center,
              style: display(context, (MediaQuery.sizeOf(context).width * .05).clamp(18.0, 24.0),
                  tracking: 0, height: 1.1, rtlHeight: null, color: c.teal)),
          Text(label,
              key: Key('statL-$i'), textAlign: TextAlign.center, style: text(context, 13, color: c.muted)),
        ]),
      ),
    );
  }
}

/// A row of a group (.menu a): the icon on a soft square, the page's name, a number for some, and the
/// arrow. Rows after the first have a line at their top.
class _MenuRow extends StatelessWidget {
  const _MenuRow({required this.page, required this.icon, required this.label, this.value, required this.first});

  final String page;
  final String icon;
  final String label;
  final String? value;
  final bool first;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    return Pressable(
      key: Key('row-$page'),
      onTap: () => NafasScope.read(context).nav.go(page),
      child: Container(
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
        decoration: BoxDecoration(border: first ? null : Border(top: BorderSide(color: c.line))),
        child: Row(spacing: 14, children: [
          Container(
            key: Key('mI-$page'),
            width: 40,
            height: 40,
            alignment: Alignment.center,
            decoration: BoxDecoration(color: c.soft, borderRadius: const BorderRadius.all(Radius.circular(12))),
            child: Svg(icon, size: 22, color: c.teal),
          ),
          Expanded(
            child: Text(label,
                key: Key('mT-$page'), style: text(context, 16, weight: FontWeight.w600, color: c.ink)),
          ),
          if (value case final v?)
            Text(v,
                key: page == 'badges' ? const Key('meBadges') : null,
                style: text(context, 15, color: c.muted).copyWith(fontFeatures: tabular)),
          SizedBox(
            key: Key('mC-$page'),
            width: 20,
            height: 20,
            child: Svg(Glyph.next, size: 20, color: c.muted, mirror: true),
          ),
        ]),
      ),
    );
  }
}

/// The settings: the language, your habits (with Save and Restart), and your data (copy, restore from
/// what was copied or a file, delete everything).
class PrefsPage extends StatefulWidget {
  const PrefsPage({super.key});

  @override
  State<PrefsPage> createState() => _PrefsPageState();
}

class _PrefsPageState extends State<PrefsPage> {
  static const _fields = ['perDay', 'perPack', 'packPrice'];

  final _input = {for (final f in _fields) f: TextEditingController()};
  final _focus = {for (final f in _fields) f: FocusNode(debugLabel: 'pf-$f')};
  final _import = TextEditingController();
  final _exportBox = TextEditingController();
  final _exportFocus = FocusNode(debugLabel: 'exportText');

  /// The profile the habits were last filled in from.
  Profile? _shown;
  late int _quitAt;
  late String _currency;

  /// The numbers that failed the last Save, and whether the quit time did.
  Set<String> _bad = const {};
  bool _badQuit = false;
  String? _importErr;

  /// The data, shown to copy by hand when the clipboard failed.
  bool _exported = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // As renderPrefs: what is saved shows again after every change, unless you are typing in the habits.
    final p = NafasScope.of(context).store.profile;
    if (p != null && !identical(p, _shown) && !_focus.values.any((f) => f.hasFocus)) _fill(p);
  }

  @override
  void dispose() {
    for (final c in [..._input.values, _import, _exportBox]) {
      c.dispose();
    }
    for (final f in [..._focus.values, _exportFocus]) {
      f.dispose();
    }
    super.dispose();
  }

  void _fill(Profile p) {
    _shown = p;
    _quitAt = p.quitAt;
    _currency = p.currency;
    _input['perDay']!.text = '${jsonNum(p.perDay)}';
    _input['perPack']!.text = '${jsonNum(p.perPack)}';
    _input['packPrice']!.text = '${jsonNum(p.packPrice)}';
  }

  Future<void> _pickTime() async {
    final ms = await pickQuitTime(context, current: _quitAt, now: NafasScope.read(context).store.now());
    if (ms != null && mounted) setState(() => _quitAt = ms);
  }

  Future<void> _pickCurrency() async {
    final code = await showCurrencyPicker(context, chosen: _currency);
    if (code != null && mounted) setState(() => _currency = code);
  }

  /// Saves the habits when they are right (#pfForm submit); else says what is wrong and puts the cursor
  /// in the first wrong number.
  void _save() {
    final store = NafasScope.read(context).store;
    final h = {for (final f in _fields) f: parseNum(_input[f]!.text), 'currency': _currency};
    final bad = validateProfile({...h, 'quitAt': 0});
    final okQuit = validQuit(_quitAt, store.now());
    setState(() {
      _bad = {for (final f in _fields) if (bad.contains(f)) f};
      _badQuit = !okQuit;
    });
    for (final f in _fields) {
      if (bad.contains(f)) {
        _focus[f]!.requestFocus();
        break;
      }
    }
    if (bad.isNotEmpty || !okQuit) return;
    FocusManager.instance.primaryFocus?.unfocus();
    unawaited(store.setProfile(store.profile!.copyWith(
      quitAt: _quitAt,
      perDay: h['perDay']! as double,
      perPack: h['perPack']! as double,
      packPrice: h['packPrice']! as double,
      currency: _currency,
    )));
    _fill(store.profile!);
    showToast(context, context.t('toast.saved'));
  }

  void _restart() {
    unawaited(NafasScope.read(context).store.restart());
    showToast(context, context.t('toast.restart'));
  }

  /// Copies the backup; when the clipboard fails, shows it selected in a box to copy by hand.
  Future<void> _export() async {
    final data = NafasScope.read(context).store.backup();
    try {
      await Clipboard.setData(ClipboardData(text: data));
      if (mounted) showToast(context, context.t('toast.copied'));
    } on PlatformException {
      if (!mounted) return;
      _exportBox.value =
          TextEditingValue(text: data, selection: TextSelection(baseOffset: 0, extentOffset: data.length));
      setState(() => _exported = true);
      _exportFocus.requestFocus();
      showToast(context, context.t('toast.copyFail'));
    }
  }

  Future<void> _chooseFile() async {
    String? data;
    try {
      data = await readBackupFile();
    } on Exception {
      data = null; // not text: the box keeps what it had
    }
    if (data != null && mounted) setState(() => _import.text = data!);
  }

  /// Puts the backup in the box in place of everything, when it is one (parseImport).
  void _restore() {
    final store = NafasScope.read(context).store;
    final r = parseImport(_import.text, now: store.now());
    if (!r.ok) {
      setState(() => _importErr = 'err.import');
      return;
    }
    setState(() => _importErr = null);
    unawaited(store.restore(r.profile!, r.events));
    _import.clear();
    showToast(context, context.t('toast.imported'));
  }

  /// Asks first; then deletes the profile, the events and the face photos and goes back to the intro.
  Future<void> _reset() async {
    final yes = await showNDialog<bool>(
      context,
      (context) => NDialog(title: context.t('pf.resetConfirm'), children: [
        Row(spacing: 10, children: [
          Expanded(
            child: NButton(
              key: const Key('confirmNo'),
              label: context.t('pf.cancel'),
              kind: ButtonKind.ghost,
              onPressed: () => Navigator.pop(context, false),
            ),
          ),
          Expanded(
            child: NButton(
              key: const Key('confirmYes'),
              label: context.t('pf.resetYes'),
              kind: ButtonKind.coral,
              onPressed: () => Navigator.pop(context, true),
            ),
          ),
        ]),
      ]),
    );
    if (yes != true || !mounted) return;
    final scope = NafasScope.read(context);
    showToast(context, context.t('toast.reset'));
    unawaited(scope.photos.clear());
    unawaited(scope.store.reset());
  }

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    final store = NafasScope.of(context).store;
    if (store.profile == null) return const SizedBox.shrink(); // deleted: the intro takes over
    Widget number(String f, {bool decimal = false}) => NField(
          key: Key('f-pf${f[0].toUpperCase()}${f.substring(1)}'),
          label: context.t('f.$f'),
          focus: _focus[f],
          error: _bad.contains(f) ? context.t('err.$f') : null,
          child: TextField(
            key: Key('pf${f[0].toUpperCase()}${f.substring(1)}'),
            controller: _input[f],
            focusNode: _focus[f],
            keyboardType: TextInputType.numberWithOptions(decimal: decimal),
            autocorrect: false,
            enableSuggestions: false,
            decoration: nInput(context),
            style: nInputText(context),
          ),
        );
    // .fgrid: two equal columns 12 apart, each pair at the bottom of its row.
    Widget pair(Widget a, Widget b) => Row(
        crossAxisAlignment: CrossAxisAlignment.end, spacing: 12, children: [Expanded(child: a), Expanded(child: b)]);
    return NafasPage(id: 'prefs', children: [
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 14, children: [
          Panel(key: const Key('langPanel'), children: [
            _heading(context, context.t('pf.lang'), 'langT'),
            LangGrid(onPick: (code) => unawaited(store.pickLang(code))),
          ]),
          Panel(key: const Key('pfForm'), children: [
            _heading(context, context.t('pf.habits'), 'habitsT'),
            NField(
              key: const Key('f-pfQuitAt'),
              label: context.t('f.quitAt'),
              error: _badQuit ? context.t('err.quitAt') : null,
              child: TimeButton(key: const Key('pfQuitAt'), ms: _quitAt, onTap: _pickTime),
            ),
            Column(crossAxisAlignment: CrossAxisAlignment.stretch, spacing: 12, children: [
              pair(number('perDay'), number('perPack')),
              pair(
                number('packPrice', decimal: true),
                NField(
                  key: const Key('f-pfCurrency'),
                  label: context.t('f.currency'),
                  child: CurrencyButton(key: const Key('pfCurrency'), code: _currency, onTap: _pickCurrency),
                ),
              ),
            ]),
            Wrap(spacing: 10, runSpacing: 10, children: [
              NButton(key: const Key('pfSave'), label: context.t('pf.save'), onPressed: _save),
              NButton(
                key: const Key('restartBtn'),
                label: context.t('pf.restart'),
                kind: ButtonKind.ghost,
                onPressed: _restart,
              ),
            ]),
          ]),
          Panel(key: const Key('dataPanel'), children: [
            _heading(context, context.t('pf.data'), 'dataT'),
            Text(context.t('pf.local'), key: const Key('syncNote'), style: text(context, 16, color: c.muted)),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: NButton(
                key: const Key('exportBtn'),
                label: context.t('pf.export'),
                kind: ButtonKind.ghost,
                onPressed: _export,
              ),
            ),
            if (_exported) _TextBox(id: 'exportText', controller: _exportBox, focus: _exportFocus),
            NField(
              key: const Key('f-import'),
              label: context.t('pf.import'),
              note: context.t('pf.importHint'),
              error: _importErr == null ? null : context.t(_importErr!),
              child: _TextBox(id: 'importText', controller: _import),
            ),
            Wrap(spacing: 10, runSpacing: 10, children: [
              _FileButton(key: const Key('importFile'), label: context.t('pf.file'), onTap: _chooseFile),
              NButton(key: const Key('importBtn'), label: context.t('pf.importBtn'), onPressed: _restore),
            ]),
            Align(
              alignment: AlignmentDirectional.centerStart,
              child: NButton(
                key: const Key('resetBtn'),
                label: context.t('pf.reset'),
                kind: ButtonKind.danger,
                onPressed: _reset,
              ),
            ),
          ]),
        ]),
      ),
    ]);
  }
}

/// A box for pasted or copied data (textarea): 96 high, in a monospace font, the words breaking anywhere.
/// With no [focus] of its own it can be written in; with one it is read-only (the copy to take by hand).
/// [id] keys the text field.
class _TextBox extends StatelessWidget {
  const _TextBox({required this.id, required this.controller, this.focus});

  final String id;
  final TextEditingController controller;
  final FocusNode? focus;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 96,
        child: TextField(
          key: Key(id),
          controller: controller,
          focusNode: focus,
          readOnly: focus != null,
          expands: true,
          maxLines: null,
          textAlignVertical: TextAlignVertical.top,
          autocorrect: false,
          enableSuggestions: false,
          keyboardType: TextInputType.multiline,
          decoration: nInput(context),
          style: nInputText(context).copyWith(fontFamily: 'monospace', height: 1.2),
        ),
      );
}

/// Choose a file (label.filel): a dashed outline round teal words, at least 48 high.
class _FileButton extends StatelessWidget {
  const _FileButton({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = NafasColors.of(context);
    const radius = BorderRadius.all(Radius.circular(14));
    return Pressable(
      onTap: onTap,
      radius: radius,
      child: CustomPaint(
        painter: _DashedOutline(color: c.line),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 48),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 17),
            child: Center(
              widthFactor: 1,
              child: Text(label, style: text(context, 16, weight: FontWeight.w600, color: c.teal)),
            ),
          ),
        ),
      ),
    );
  }
}

/// A 1 px dashed line round a box with 14 px corners (border: 1px dashed), 3 px on and 3 off.
class _DashedOutline extends CustomPainter {
  const _DashedOutline({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final outline = Path()
      ..addRRect(RRect.fromRectAndRadius((Offset.zero & size).deflate(.5), const Radius.circular(13.5)));
    final dashes = Path();
    for (final m in outline.computeMetrics()) {
      for (var d = 0.0; d < m.length; d += 6) {
        dashes.addPath(m.extractPath(d, d + 3), Offset.zero);
      }
    }
    canvas.drawPath(
        dashes,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1);
  }

  @override
  bool shouldRepaint(_DashedOutline old) => old.color != color;
}

/// Your reasons: the ones offered, yours pressed, then your own words with a × to drop them, and a box
/// to add more. Every change is saved at once.
class ReasonsPage extends StatefulWidget {
  const ReasonsPage({super.key});

  @override
  State<ReasonsPage> createState() => _ReasonsPageState();
}

class _ReasonsPageState extends State<ReasonsPage> {
  final _own = TextEditingController();
  final _ownFocus = FocusNode(debugLabel: 'pfOwn');

  @override
  void dispose() {
    _own.dispose();
    _ownFocus.dispose();
    super.dispose();
  }

  void _save(List<String> reasons) {
    final store = NafasScope.read(context).store;
    unawaited(store.setProfile(store.profile!.copyWith(reasons: reasons)));
  }

  /// Drops [r], or picks it while there is room (chipClick).
  void _toggle(String r) {
    final list = [...NafasScope.read(context).store.profile!.reasons];
    if (!list.remove(r)) {
      if (list.length >= maxReasons) return;
      list.add(r);
    }
    _save(list);
  }

  /// Adds the words typed (trimmed), once (addOwn); with no room they stay in the box.
  void _addOwn() {
    final list = NafasScope.read(context).store.profile!.reasons;
    if (list.length >= maxReasons) return;
    final v = cutUnits(_own.text.trim(), 200);
    _own.clear();
    if (v.isEmpty || list.contains(v)) return;
    _save([...list, v]);
  }

  @override
  Widget build(BuildContext context) {
    final list = NafasScope.of(context).store.profile?.reasons;
    if (list == null) return const SizedBox.shrink();
    final full = list.length >= maxReasons;
    // With no room, what cannot be picked is faded.
    Widget room(Widget child) => full ? Opacity(opacity: .5, child: child) : child;
    return NafasPage(id: 'reasons', children: [
      Padding(
        padding: const EdgeInsets.only(top: 20),
        child: Panel(key: const Key('reasonsPanel'), children: [
          Wrap(spacing: 8, runSpacing: 8, children: [
            for (final k in reasonPresets)
              list.contains('@$k')
                  ? NChip(
                      key: Key('reason-$k'),
                      label: context.t('reason.$k'),
                      selected: true,
                      onTap: () => _toggle('@$k'),
                    )
                  : room(NChip(
                      key: Key('reason-$k'),
                      label: context.t('reason.$k'),
                      onTap: full ? null : () => _toggle('@$k'),
                    )),
            for (final r in list.where((r) => !r.startsWith('@')))
              NChip(
                key: ValueKey('own-$r'),
                label: r,
                selected: false,
                onRemove: () => _toggle(r),
                removeLabel: context.t('common.remove'),
              ),
          ]),
          room(Row(spacing: 8, children: [
            Expanded(
              child: FocusRing(
                focus: _ownFocus,
                child: TextField(
                  key: const Key('pfOwn'),
                  controller: _own,
                  focusNode: _ownFocus,
                  enabled: !full,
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
              key: const Key('pfOwnAdd'),
              label: context.t('ob.why.add'),
              kind: ButtonKind.ghost,
              onPressed: full ? null : _addOwn,
            ),
          ])),
        ]),
      ),
    ]);
  }
}
